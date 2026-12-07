/// Operações de PDF do PDFPAINEL. Nenhuma função aqui toca a interface ou a rede.
///
/// - Montagem de páginas (juntar, dividir, extrair, remover, organizar, girar),
///   texto e desbloqueio usam o PDFium (pdfrx), que preserva o conteúdo original.
/// - Desenho sobre páginas (números, marca d'água, assinatura), metadados,
///   imagens → PDF e proteção usam a Syncfusion (Dart puro), executada fora da
///   thread da interface com [compute] nas plataformas nativas.
library;

import 'dart:math' as math;
import 'dart:typed_data';
import 'dart:ui' show Rect, Size;

import 'package:flutter/foundation.dart';
import 'package:pdfrx_engine/pdfrx_engine.dart';
import 'package:syncfusion_flutter_pdf/pdf.dart' as sf;

import '../core/errors.dart';
import '../core/files.dart';
import '../core/ranges.dart';

const producer = 'PDFPAINEL';

// ---------------------------------------------------------------------------
// Carga / validação
// ---------------------------------------------------------------------------

int _docSeq = 0;

/// Abre um PDF com o PDFium. Lança [PdfError] amigável para arquivo inválido ou protegido.
Future<PdfDocument> openPdf(Uint8List bytes, {String? password}) async {
  if (!hasPdfHeader(bytes)) {
    throw const PdfError(PdfErrorCode.invalidPdf, 'O arquivo não é um PDF válido.');
  }
  // O PDFium chama o provedor até receber null: entregamos a senha uma única vez.
  var asked = false;
  String? provide() {
    if (asked) return null;
    asked = true;
    return password;
  }

  try {
    return await PdfDocument.openData(bytes, sourceName: 'pdfpainel-${_docSeq++}', passwordProvider: provide);
  } on PdfException catch (e) {
    if (e is! PdfPasswordException && !e.message.toLowerCase().contains('password')) {
      throw const PdfError(PdfErrorCode.invalidPdf, 'Não foi possível ler este PDF. O arquivo pode estar corrompido.');
    }
    throw password == null
        ? const PdfError(
            PdfErrorCode.encrypted,
            'Este PDF está protegido por senha. Use a ferramenta Desbloquear PDF antes de continuar.',
          )
        : const PdfError(PdfErrorCode.wrongPassword, 'Senha incorreta. Confira e tente novamente.');
  } on PdfError {
    rethrow;
  } catch (_) {
    throw const PdfError(PdfErrorCode.invalidPdf, 'Não foi possível ler este PDF. O arquivo pode estar corrompido.');
  }
}

Future<T> withPdf<T>(Uint8List bytes, Future<T> Function(PdfDocument doc) fn) async {
  final doc = await openPdf(bytes);
  try {
    return await fn(doc);
  } finally {
    await doc.dispose();
  }
}

Future<int> getPageCount(Uint8List bytes) => withPdf(bytes, (d) async => d.pages.length);

/// Indica se o PDF exige senha para ser aberto.
Future<bool> needsPassword(Uint8List bytes) async {
  try {
    await (await openPdf(bytes)).dispose();
    return false;
  } on PdfError catch (e) {
    if (e.code == PdfErrorCode.encrypted) return true;
    rethrow;
  }
}

void _assertIndices(List<int> indices, int pageCount) {
  if (indices.isEmpty) throw const PdfError(PdfErrorCode.emptySelection, 'Selecione ao menos uma página.');
  for (final i in indices) {
    if (i < 0 || i >= pageCount) {
      throw PdfError(PdfErrorCode.invalidRange, 'Página ${i + 1} fora do documento ($pageCount páginas).');
    }
  }
}

int normalizeAngle(int a) => (((a / 90).round() * 90) % 360 + 360) % 360;

PdfPageRotation _rotationOf(int angle) => PdfPageRotation.values[normalizeAngle(angle) ~/ 90];

/// Cria um novo documento com as páginas informadas (pode misturar documentos).
Future<Uint8List> _assemble(List<PdfPage> pages) async {
  final out = await PdfDocument.createNew(sourceName: 'pdfpainel-out-${_docSeq++}');
  try {
    out.pages = pages;
    return await out.encodePdf();
  } finally {
    await out.dispose();
  }
}

// ---------------------------------------------------------------------------
// Organizar (PDFium)
// ---------------------------------------------------------------------------

Future<Uint8List> mergePdfs(List<Uint8List> files) async {
  if (files.length < 2) {
    throw const PdfError(PdfErrorCode.emptySelection, 'Adicione pelo menos dois PDFs para juntar.');
  }
  final docs = <PdfDocument>[];
  try {
    for (final f in files) {
      docs.add(await openPdf(f));
    }
    return await _assemble([for (final d in docs) ...d.pages]);
  } finally {
    for (final d in docs) {
      await d.dispose();
    }
  }
}

/// Cria um PDF por grupo de índices.
Future<List<Uint8List>> splitByGroups(
  Uint8List bytes,
  List<List<int>> groups, {
  void Function(int done, int total)? onProgress,
  bool Function()? isCancelled,
}) {
  if (groups.isEmpty) throw const PdfError(PdfErrorCode.emptySelection, 'Nenhum intervalo informado.');
  return withPdf(bytes, (src) async {
    for (final g in groups) {
      _assertIndices(g, src.pages.length);
    }
    final outs = <Uint8List>[];
    for (final g in groups) {
      if (isCancelled?.call() ?? false) throw const CancelledError();
      onProgress?.call(outs.length, groups.length);
      outs.add(await _assemble([for (final i in g) src.pages[i]]));
    }
    return outs;
  });
}

Future<Uint8List> extractPages(Uint8List bytes, List<int> indices) => withPdf(bytes, (src) {
      _assertIndices(indices, src.pages.length);
      return _assemble([for (final i in indices) src.pages[i]]);
    });

Future<Uint8List> removePages(Uint8List bytes, List<int> indices) => withPdf(bytes, (src) {
      _assertIndices(indices, src.pages.length);
      final remove = indices.toSet();
      final keep = [for (var i = 0; i < src.pages.length; i++) if (!remove.contains(i)) src.pages[i]];
      if (keep.isEmpty) {
        throw const PdfError(
          PdfErrorCode.noPagesLeft,
          'Não é possível remover todas as páginas. Mantenha pelo menos uma.',
        );
      }
      return _assemble(keep);
    });

class PagePlan {
  const PagePlan(this.index, [this.rotate = 0]);

  /// Índice 0-based da página no documento original.
  final int index;

  /// Rotação adicional em graus (múltiplo de 90, sentido horário).
  final int rotate;
}

/// Reordena, gira e descarta páginas conforme o plano (páginas ausentes são removidas).
Future<Uint8List> organizePages(Uint8List bytes, List<PagePlan> plan) {
  if (plan.isEmpty) {
    throw const PdfError(PdfErrorCode.noPagesLeft, 'O documento final precisa ter pelo menos uma página.');
  }
  return withPdf(bytes, (src) {
    _assertIndices([for (final p in plan) p.index], src.pages.length);
    return _assemble([
      for (final p in plan)
        normalizeAngle(p.rotate) == 0
            ? src.pages[p.index]
            : src.pages[p.index].rotatedBy(_rotationOf(p.rotate)),
    ]);
  });
}

Future<Uint8List> rotatePages(Uint8List bytes, int angle, [List<int>? indices]) => withPdf(bytes, (src) {
      final targets = indices ?? [for (var i = 0; i < src.pages.length; i++) i];
      _assertIndices(targets, src.pages.length);
      final set = targets.toSet();
      final delta = _rotationOf(angle);
      return _assemble([
        for (var i = 0; i < src.pages.length; i++)
          set.contains(i) && delta != PdfPageRotation.none ? src.pages[i].rotatedBy(delta) : src.pages[i],
      ]);
    });

// ---------------------------------------------------------------------------
// Converter (PDFium)
// ---------------------------------------------------------------------------

String _cleanPageText(String text) => text
    .replaceAll('\r\n', '\n')
    .replaceAll('\r', '\n')
    .replaceAll(RegExp(r'[ \t]+\n'), '\n')
    .replaceAll(RegExp(r'\n{3,}'), '\n\n')
    .trim();

class ExtractedText {
  const ExtractedText(this.pages, this.chars);
  final List<String> pages;

  /// Caracteres visíveis (sem espaços).
  final int chars;
}

/// Extrai o texto de todas as páginas, preservando quebras de linha.
Future<ExtractedText> extractText(
  Uint8List bytes, {
  void Function(int done, int total)? onProgress,
  bool Function()? isCancelled,
}) =>
    withPdf(bytes, (doc) async {
      final pages = <String>[];
      var chars = 0;
      for (final page in doc.pages) {
        if (isCancelled?.call() ?? false) throw const CancelledError();
        final text = _cleanPageText((await page.loadText())?.fullText ?? '');
        chars += text.replaceAll(RegExp(r'\s'), '').length;
        pages.add(text);
        onProgress?.call(pages.length, doc.pages.length);
      }
      return ExtractedText(pages, chars);
    });

// ---------------------------------------------------------------------------
// Segurança
// ---------------------------------------------------------------------------

/// Senhas aceitas: ASCII imprimível (compatível com qualquer leitor de PDF).
final passwordPattern = RegExp(r'^[\x20-\x7E]*$');

/// Remove a senha e as restrições do PDF (PDFium).
Future<Uint8List> unlockPdf(Uint8List bytes, String password) async {
  final doc = await openPdf(bytes, password: password);
  try {
    return await doc.encodePdf(removeSecurity: true);
  } finally {
    await doc.dispose();
  }
}

/// Criptografa o PDF com AES-256 (Syncfusion).
Future<Uint8List> protectPdf(Uint8List bytes, String password) {
  if (password.length < 4 || password.length > 64 || !passwordPattern.hasMatch(password)) {
    throw const PdfError(PdfErrorCode.invalidRange, 'Senha inválida.');
  }
  return _sync(_protectSync, (bytes, password));
}

Uint8List _protectSync((Uint8List, String) args) {
  final (bytes, password) = args;
  return _editSync(bytes, (doc) {
    doc.security
      ..algorithm = sf.PdfEncryptionAlgorithm.aesx256BitRevision6
      ..userPassword = password
      ..ownerPassword = password;
  });
}

// ---------------------------------------------------------------------------
// Edição com a Syncfusion
// ---------------------------------------------------------------------------

/// Executa fora da thread da interface (no web, roda direto).
Future<R> _sync<A, R>(R Function(A) fn, A arg) async {
  try {
    return await compute(fn, arg);
  } on PdfError {
    rethrow;
  }
}

sf.PdfDocument _loadSf(Uint8List bytes) {
  if (!hasPdfHeader(bytes)) throw const PdfError(PdfErrorCode.invalidPdf, 'O arquivo não é um PDF válido.');
  try {
    return sf.PdfDocument(inputBytes: bytes);
  } catch (e) {
    if (RegExp('password|encrypt', caseSensitive: false).hasMatch('$e')) {
      throw const PdfError(
        PdfErrorCode.encrypted,
        'Este PDF está protegido por senha. Use a ferramenta Desbloquear PDF antes de continuar.',
      );
    }
    throw const PdfError(PdfErrorCode.invalidPdf, 'Não foi possível ler este PDF. O arquivo pode estar corrompido.');
  }
}

Uint8List _editSync(Uint8List bytes, void Function(sf.PdfDocument doc) edit) {
  final doc = _loadSf(bytes);
  try {
    edit(doc);
    doc.documentInformation
      ..producer = producer
      ..modificationDate = DateTime.now();
    return Uint8List.fromList(doc.saveSync());
  } finally {
    doc.dispose();
  }
}

/// Página como ela aparece na tela (considerando /Rotate), origem no canto
/// superior esquerdo e eixo Y para baixo.
class _Visual {
  _Visual(sf.PdfPage page)
      : size = page.size,
        rotation = switch (page.rotation) {
          sf.PdfPageRotateAngle.rotateAngle90 => 90,
          sf.PdfPageRotateAngle.rotateAngle180 => 180,
          sf.PdfPageRotateAngle.rotateAngle270 => 270,
          _ => 0,
        };

  final Size size;
  final int rotation;

  bool get _swap => rotation == 90 || rotation == 270;
  double get width => _swap ? size.height : size.width;
  double get height => _swap ? size.width : size.height;

  /// Aplica a transformação que torna o desenho "em pé" na página girada.
  void begin(sf.PdfGraphics g) {
    g.save();
    switch (rotation) {
      case 90:
        g.translateTransform(0, size.height);
        g.rotateTransform(-90);
      case 180:
        g.translateTransform(size.width, size.height);
        g.rotateTransform(180);
      case 270:
        g.translateTransform(size.width, 0);
        g.rotateTransform(90);
    }
  }
}

sf.PdfColor _hexColor(String hex) {
  final m = RegExp(r'^#?([0-9a-fA-F]{6})$').firstMatch(hex.trim());
  if (m == null) return sf.PdfColor(0, 0, 0);
  final n = int.parse(m.group(1)!, radix: 16);
  return sf.PdfColor((n >> 16) & 255, (n >> 8) & 255, n & 255);
}

/// Caracteres que as fontes padrão do PDF (WinAnsi) conseguem desenhar.
const _cp1252Extra = '€‚ƒ„…†‡ˆ‰Š‹ŒŽ‘’“”•–—˜™š›œžŸ';

bool isStandardFontText(String text) {
  for (final r in text.runes) {
    final ok = (r >= 0x20 && r <= 0x7e) || (r >= 0xa0 && r <= 0xff) || _cp1252Extra.runes.contains(r);
    if (!ok) return false;
  }
  return true;
}

void _assertEncodable(String text) {
  if (!isStandardFontText(text)) {
    throw const PdfError(
      PdfErrorCode.unsupportedChars,
      'O texto contém caracteres não suportados (por exemplo, emojis). Use letras, números e acentos comuns.',
    );
  }
}

/// Desenha [text] centralizado no ponto visual (cx, cy), girado [angle] graus no sentido anti-horário.
void _drawCenteredText(
  sf.PdfGraphics g,
  _Visual v,
  String text,
  sf.PdfFont font,
  sf.PdfBrush brush, {
  required double cx,
  required double cy,
  double angle = 0,
}) {
  final m = font.measureString(text);
  v.begin(g);
  g.translateTransform(cx, cy);
  if (angle != 0) g.rotateTransform(-angle);
  g.drawString(text, font, brush: brush, bounds: Rect.fromLTWH(-m.width / 2, -m.height / 2, m.width, m.height));
  g.restore();
}

enum NumberPosition { topLeft, topCenter, topRight, bottomLeft, bottomCenter, bottomRight }

class PageNumberOptions {
  const PageNumberOptions({
    this.position = NumberPosition.bottomCenter,
    this.format = NumberFormat.n,
    this.startAt = 1,
    this.fontSize = 11,
    this.margin = 24,
    this.color = '#1f2937',
    this.pages,
  });

  final NumberPosition position;
  final NumberFormat format;
  final int startAt;
  final double fontSize;
  final double margin;
  final String color;

  /// Índices 0-based a numerar; null = todas.
  final List<int>? pages;
}

Future<Uint8List> addPageNumbers(Uint8List bytes, PageNumberOptions opts) => _sync(_pageNumbersSync, (bytes, opts));

Uint8List _pageNumbersSync((Uint8List, PageNumberOptions) args) {
  final (bytes, opts) = args;
  return _editSync(bytes, (doc) {
    final count = doc.pages.count;
    final targets = opts.pages ?? [for (var i = 0; i < count; i++) i];
    _assertIndices(targets, count);
    final font = sf.PdfStandardFont(sf.PdfFontFamily.helvetica, opts.fontSize);
    final brush = sf.PdfSolidBrush(_hexColor(opts.color));
    final start = math.max(0, opts.startAt);
    final total = start + targets.length - 1;
    for (var k = 0; k < targets.length; k++) {
      final page = doc.pages[targets[k]];
      final v = _Visual(page);
      final text = formatPageNumber(opts.format, start + k, total);
      final m = font.measureString(text);
      final p = opts.position;
      final left = p == NumberPosition.topLeft || p == NumberPosition.bottomLeft;
      final right = p == NumberPosition.topRight || p == NumberPosition.bottomRight;
      final top = p.index <= NumberPosition.topRight.index;
      final cx = left ? opts.margin + m.width / 2 : (right ? v.width - opts.margin - m.width / 2 : v.width / 2);
      final cy = top ? opts.margin + m.height / 2 : v.height - opts.margin - m.height / 2;
      _drawCenteredText(page.graphics, v, text, font, brush, cx: cx, cy: cy);
    }
  });
}

enum WatermarkLayout { center, mosaic }

class WatermarkOptions {
  const WatermarkOptions({
    required this.text,
    this.fontSize = 48,
    this.color = '#c4352d',
    this.opacity = 0.25,
    this.angle = 45,
    this.layout = WatermarkLayout.center,
    this.bold = true,
    this.pages,
  });

  final String text;
  final double fontSize;
  final String color;

  /// 0..1
  final double opacity;

  /// Ângulo visual em graus (sentido anti-horário).
  final double angle;
  final WatermarkLayout layout;
  final bool bold;
  final List<int>? pages;
}

Future<Uint8List> addWatermark(Uint8List bytes, WatermarkOptions opts) {
  final text = opts.text.trim();
  if (text.isEmpty) throw const PdfError(PdfErrorCode.emptySelection, "Digite o texto da marca d'água.");
  _assertEncodable(text);
  return _sync(_watermarkSync, (bytes, opts));
}

Uint8List _watermarkSync((Uint8List, WatermarkOptions) args) {
  final (bytes, opts) = args;
  final text = opts.text.trim();
  return _editSync(bytes, (doc) {
    final count = doc.pages.count;
    final targets = opts.pages ?? [for (var i = 0; i < count; i++) i];
    _assertIndices(targets, count);
    final font = sf.PdfStandardFont(
      sf.PdfFontFamily.helvetica,
      opts.fontSize,
      style: opts.bold ? sf.PdfFontStyle.bold : sf.PdfFontStyle.regular,
    );
    final brush = sf.PdfSolidBrush(_hexColor(opts.color));
    final opacity = opts.opacity.clamp(0.05, 1.0);
    final w = font.measureString(text).width;
    final rad = opts.angle * math.pi / 180;

    for (final i in targets) {
      final page = doc.pages[i];
      final v = _Visual(page);
      final g = page.graphics;
      g.save();
      g.setTransparency(opacity);
      if (opts.layout == WatermarkLayout.center) {
        _drawCenteredText(g, v, text, font, brush, cx: v.width / 2, cy: v.height / 2, angle: opts.angle);
      } else {
        // Percorre uma grade girada que cobre toda a página.
        final stepX = w + opts.fontSize * 3;
        final stepY = opts.fontSize * 5;
        final diag = math.sqrt(v.width * v.width + v.height * v.height);
        for (var gy = -diag; gy <= diag; gy += stepY) {
          final row = (gy / stepY).round();
          for (var gx = -diag; gx <= diag; gx += stepX) {
            final shift = row.isEven ? 0 : stepX / 2;
            // Rotação anti-horária na tela (eixo Y para baixo).
            final px = (gx + shift) * math.cos(rad) + gy * math.sin(rad);
            final py = -(gx + shift) * math.sin(rad) + gy * math.cos(rad);
            final cx = v.width / 2 + px;
            final cy = v.height / 2 + py;
            if (cx < -w || cx > v.width + w || cy < -w || cy > v.height + w) continue;
            _drawCenteredText(g, v, text, font, brush, cx: cx, cy: cy, angle: opts.angle);
          }
        }
      }
      g.restore();
    }
  });
}

class SignaturePlacement {
  const SignaturePlacement({required this.pageIndex, required this.nx, required this.ny, required this.nw, this.nh});

  final int pageIndex;

  /// Coordenadas normalizadas (0..1) relativas à página visível, origem no canto superior esquerdo.
  final double nx;
  final double ny;
  final double nw;

  /// Altura normalizada; se omitida, é derivada da proporção da imagem.
  final double? nh;
}

Future<Uint8List> stampImage(Uint8List bytes, Uint8List png, List<SignaturePlacement> placements) {
  if (placements.isEmpty) {
    throw const PdfError(PdfErrorCode.emptySelection, 'Posicione a assinatura em ao menos uma página.');
  }
  return _sync(_stampSync, (bytes, png, placements));
}

Uint8List _stampSync((Uint8List, Uint8List, List<SignaturePlacement>) args) {
  final (bytes, png, placements) = args;
  return _editSync(bytes, (doc) {
    _assertIndices([for (final p in placements) p.pageIndex], doc.pages.count);
    final img = sf.PdfBitmap(png);
    for (final p in placements) {
      final page = doc.pages[p.pageIndex];
      final v = _Visual(page);
      final w = p.nw * v.width;
      final h = p.nh != null ? p.nh! * v.height : w * img.height / img.width;
      final g = page.graphics;
      v.begin(g);
      g.drawImage(img, Rect.fromLTWH(p.nx * v.width, p.ny * v.height, w, h));
      g.restore();
    }
  });
}

class PdfMetadata {
  const PdfMetadata({
    this.title = '',
    this.author = '',
    this.subject = '',
    this.keywords = '',
    this.creator = '',
    this.producer = '',
    this.pageCount = 0,
  });

  final String title;
  final String author;
  final String subject;
  final String keywords;
  final String creator;
  final String producer;
  final int pageCount;

  PdfMetadata copyWith({String? title, String? author, String? subject, String? keywords, String? creator}) =>
      PdfMetadata(
        title: title ?? this.title,
        author: author ?? this.author,
        subject: subject ?? this.subject,
        keywords: keywords ?? this.keywords,
        creator: creator ?? this.creator,
        producer: producer,
        pageCount: pageCount,
      );
}

Future<PdfMetadata> readMetadata(Uint8List bytes) => _sync(_readMetadataSync, bytes);

PdfMetadata _readMetadataSync(Uint8List bytes) {
  final doc = _loadSf(bytes);
  try {
    final info = doc.documentInformation;
    return PdfMetadata(
      title: info.title,
      author: info.author,
      subject: info.subject,
      keywords: info.keywords,
      creator: info.creator,
      producer: info.producer,
      pageCount: doc.pages.count,
    );
  } finally {
    doc.dispose();
  }
}

Future<Uint8List> writeMetadata(Uint8List bytes, PdfMetadata meta) => _sync(_writeMetadataSync, (bytes, meta));

Uint8List _writeMetadataSync((Uint8List, PdfMetadata) args) {
  final (bytes, meta) = args;
  return _editSync(bytes, (doc) {
    doc.documentInformation
      ..title = meta.title.trim()
      ..author = meta.author.trim()
      ..subject = meta.subject.trim()
      ..keywords = meta.keywords.split(RegExp('[,;]')).map((k) => k.trim()).where((k) => k.isNotEmpty).join(', ')
      ..creator = meta.creator.trim();
  });
}

// ---------------------------------------------------------------------------
// Imagens → PDF (Syncfusion)
// ---------------------------------------------------------------------------

enum PageSizeOption { fit, a4, letter }

enum OrientationOption { auto, portrait, landscape }

class ImageInput {
  const ImageInput(this.bytes, {required this.width, required this.height});

  /// JPEG ou PNG.
  final Uint8List bytes;

  /// Dimensões em pixels (já com a orientação EXIF aplicada).
  final int width;
  final int height;
}

class ImagesToPdfOptions {
  const ImagesToPdfOptions({
    this.pageSize = PageSizeOption.a4,
    this.orientation = OrientationOption.auto,
    this.margin = 20,
  });

  final PageSizeOption pageSize;
  final OrientationOption orientation;
  final double margin;
}

const _pageSizes = {
  PageSizeOption.a4: Size(595.28, 841.89),
  PageSizeOption.letter: Size(612, 792),
};

Future<Uint8List> imagesToPdf(List<ImageInput> images, ImagesToPdfOptions opts) {
  if (images.isEmpty) throw const PdfError(PdfErrorCode.emptySelection, 'Adicione ao menos uma imagem.');
  return _sync(_imagesToPdfSync, (images, opts));
}

Uint8List _imagesToPdfSync((List<ImageInput>, ImagesToPdfOptions) args) {
  final (images, opts) = args;
  final doc = sf.PdfDocument();
  try {
    final margin = math.max(0.0, opts.margin);
    for (final img in images) {
      sf.PdfBitmap bitmap;
      try {
        bitmap = sf.PdfBitmap(img.bytes);
      } catch (_) {
        throw const PdfError(
          PdfErrorCode.invalidImage,
          'Uma das imagens não pôde ser lida. Verifique se o arquivo não está corrompido.',
        );
      }
      // Pixels → pontos assumindo 96 DPI (1 px = 0,75 pt).
      final iw = img.width * 0.75;
      final ih = img.height * 0.75;
      double pw, ph;
      if (opts.pageSize == PageSizeOption.fit) {
        pw = iw + margin * 2;
        ph = ih + margin * 2;
      } else {
        final s = _pageSizes[opts.pageSize]!;
        pw = s.width;
        ph = s.height;
        final landscape =
            opts.orientation == OrientationOption.landscape || (opts.orientation == OrientationOption.auto && iw > ih);
        if (landscape) (pw, ph) = (ph, pw);
      }
      final section = doc.sections!.add();
      section.pageSettings
        ..margins.all = 0
        ..orientation = pw > ph ? sf.PdfPageOrientation.landscape : sf.PdfPageOrientation.portrait
        ..size = Size(pw, ph);
      final page = section.pages.add();
      final scale = opts.pageSize == PageSizeOption.fit
          ? 1.0
          : math.min((pw - margin * 2) / iw, (ph - margin * 2) / ih);
      final w = iw * scale;
      final h = ih * scale;
      page.graphics.drawImage(bitmap, Rect.fromLTWH((pw - w) / 2, (ph - h) / 2, w, h));
    }
    doc.documentInformation
      ..producer = producer
      ..creationDate = DateTime.now();
    return Uint8List.fromList(doc.saveSync());
  } finally {
    doc.dispose();
  }
}
