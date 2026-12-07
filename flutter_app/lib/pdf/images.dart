/// Renderização de páginas em imagens e preparo de imagens para PDF.
library;

import 'dart:math' as math;
import 'dart:typed_data';

import 'package:flutter/foundation.dart';
import 'package:image/image.dart' as img;
import 'package:pdfrx_engine/pdfrx_engine.dart';

import '../core/errors.dart';
import '../core/files.dart';
import 'pdf_ops.dart';

// Limites de segurança para não estourar a memória com páginas enormes.
const _maxSide = 12000;
const _maxArea = 36000000;

enum ImageFormat { jpg, png }

class _EncodeArgs {
  const _EncodeArgs(this.bgra, this.width, this.height, this.format, this.quality);
  final Uint8List bgra;
  final int width;
  final int height;
  final ImageFormat format;
  final int quality;
}

Uint8List _encode(_EncodeArgs a) {
  final image = img.Image.fromBytes(
    width: a.width,
    height: a.height,
    bytes: a.bgra.buffer,
    bytesOffset: a.bgra.offsetInBytes,
    numChannels: 4,
    order: img.ChannelOrder.bgra,
  );
  return a.format == ImageFormat.jpg
      ? img.encodeJpg(image, quality: a.quality)
      : img.encodePng(image, level: 6);
}

/// Renderiza uma página (já aberta) em JPG ou PNG com o DPI pedido.
Future<Uint8List> renderPageToImage(
  PdfPage page, {
  required int dpi,
  ImageFormat format = ImageFormat.jpg,
  int quality = 90,
}) async {
  var scale = dpi / 72;
  var w = page.width * scale;
  var h = page.height * scale;
  final shrink = [1.0, _maxSide / w, _maxSide / h, math.sqrt(_maxArea / (w * h))].reduce(math.min);
  if (shrink < 1) {
    w *= shrink;
    h *= shrink;
  }
  final rendered = await page.render(
    fullWidth: w.floorToDouble(),
    fullHeight: h.floorToDouble(),
    backgroundColor: 0xffffffff,
  );
  if (rendered == null) throw const PdfError(PdfErrorCode.invalidPdf, 'Não foi possível renderizar a página.');
  try {
    return await compute(_encode, _EncodeArgs(rendered.pixels, rendered.width, rendered.height, format, quality));
  } finally {
    rendered.dispose();
  }
}

class RenderedFile {
  const RenderedFile(this.pageIndex, this.bytes);
  final int pageIndex;
  final Uint8List bytes;
}

/// Converte as páginas selecionadas, uma a uma, reportando o progresso.
Future<List<RenderedFile>> pdfToImages(
  Uint8List bytes,
  List<int> pages, {
  required int dpi,
  ImageFormat format = ImageFormat.jpg,
  int quality = 90,
  void Function(int done, int total)? onProgress,
  bool Function()? isCancelled,
}) =>
    withPdf(bytes, (doc) async {
      final out = <RenderedFile>[];
      for (final i in pages) {
        if (isCancelled?.call() ?? false) throw const CancelledError();
        onProgress?.call(out.length, pages.length);
        out.add(RenderedFile(i, await renderPageToImage(doc.pages[i], dpi: dpi, format: format, quality: quality)));
      }
      return out;
    });

// ---------------------------------------------------------------------------
// Imagens → PDF
// ---------------------------------------------------------------------------

class _PrepareArgs {
  const _PrepareArgs(this.bytes, this.kind);
  final Uint8List bytes;
  final SniffedKind kind;
}

/// JPG sem rotação EXIF e PNG entram como estão; o resto é decodificado,
/// corrigido (orientação EXIF) e regravado em JPG ou PNG.
ImageInput _prepare(_PrepareArgs a) {
  final bytes = a.bytes;
  if (a.kind == SniffedKind.jpg && jpegOrientation(bytes) == 1) {
    final info = img.JpegDecoder().startDecode(bytes);
    if (info != null) return ImageInput(bytes, width: info.width, height: info.height);
  }
  if (a.kind == SniffedKind.png) {
    final info = img.PngDecoder().startDecode(bytes);
    if (info != null) return ImageInput(bytes, width: info.width, height: info.height);
  }
  final decoded = img.decodeImage(bytes);
  if (decoded == null) {
    throw const PdfError(PdfErrorCode.invalidImage, 'Uma das imagens não pôde ser lida.');
  }
  final upright = img.bakeOrientation(decoded);
  if (a.kind == SniffedKind.jpg) {
    return ImageInput(img.encodeJpg(upright, quality: 92), width: upright.width, height: upright.height);
  }
  return ImageInput(img.encodePng(upright, level: 6), width: upright.width, height: upright.height);
}

Future<ImageInput> prepareImage(Uint8List bytes, SniffedKind kind) async {
  try {
    return await compute(_prepare, _PrepareArgs(bytes, kind));
  } on PdfError {
    rethrow;
  } catch (_) {
    throw const PdfError(PdfErrorCode.invalidImage, 'Uma das imagens não pôde ser lida.');
  }
}
