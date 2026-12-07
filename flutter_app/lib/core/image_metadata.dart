/// Leitura e remoção de metadados de imagens (EXIF, GPS, XMP, IPTC,
/// comentários e textos embutidos), em Dart puro.
///
/// A remoção é feita direto nos bytes do arquivo, sem recomprimir a foto:
/// a qualidade fica idêntica. A única exceção é JPG com rotação EXIF: como a
/// rotação mora nos metadados, a foto é girada de verdade e salva de novo em
/// alta qualidade, para não aparecer deitada depois da limpeza.
library;

import 'dart:convert';
import 'dart:typed_data';

import 'package:image/image.dart' as img;

import 'files.dart';

/// Um metadado encontrado na imagem.
class MetaItem {
  const MetaItem(this.label, this.value, {this.sensitive = false});
  final String label;
  final String value;

  /// Revela algo pessoal (localização, aparelho, autor, data exata).
  final bool sensitive;

  @override
  String toString() => '$label: $value';
}

class ImageMetaReport {
  const ImageMetaReport(this.kind, this.items, this.metadataBytes);
  final SniffedKind kind;
  final List<MetaItem> items;

  /// Tamanho aproximado ocupado pelos metadados no arquivo.
  final int metadataBytes;

  bool get isClean => items.isEmpty;
  bool get hasLocation => items.any((i) => i.label == 'Localização (GPS)');
}

class CleanResult {
  const CleanResult(this.bytes, {required this.reencoded});
  final Uint8List bytes;

  /// true quando a foto precisou ser girada e salva de novo (JPG com rotação EXIF).
  final bool reencoded;
}

// ---------------------------------------------------------------------------
// Leitura
// ---------------------------------------------------------------------------

ImageMetaReport inspectImageMetadata(Uint8List bytes, SniffedKind kind) {
  final items = <MetaItem>[];
  var size = 0;
  switch (kind) {
    case SniffedKind.jpg:
      for (final seg in _jpegSegments(bytes)) {
        if (!_jpegIsMetadata(seg.marker, bytes, seg)) continue;
        size += seg.length;
        if (seg.marker == 0xE1 && _startsWith(bytes, seg.dataStart, 'Exif\x00')) {
          // lido abaixo pelo pacote image
        } else if (seg.marker == 0xE1) {
          items.add(const MetaItem('XMP', 'Dados de edição/autoria (Adobe XMP)'));
        } else if (seg.marker == 0xED) {
          items.add(const MetaItem('IPTC', 'Legenda, autor ou direitos (Photoshop/IPTC)', sensitive: true));
        } else if (seg.marker == 0xFE) {
          items.add(MetaItem('Comentário', _latin1(bytes, seg.dataStart, seg.dataEnd)));
        } else {
          items.add(MetaItem('Bloco APP${seg.marker - 0xE0}', '${seg.length} bytes de dados extras'));
        }
      }
      final exif = _safeExif(bytes);
      if (exif != null) items.insertAll(0, _describeExif(exif));
    case SniffedKind.png:
      for (final ch in _pngChunks(bytes)) {
        if (!_pngMetadataChunks.contains(ch.type)) continue;
        size += ch.length + 12;
        items.add(_describePngChunk(bytes, ch));
      }
    case SniffedKind.webp:
      for (final ch in _riffChunks(bytes)) {
        if (ch.type == 'EXIF') {
          size += ch.length + 8;
          var exifItems = <MetaItem>[];
          try {
            var data = Uint8List.sublistView(bytes, ch.dataStart, ch.dataStart + ch.length);
            if (_startsWith(data, 0, 'Exif\x00\x00')) data = Uint8List.sublistView(data, 6);
            exifItems = _describeExif(img.ExifData.fromInputBuffer(img.InputBuffer(data)));
          } catch (_) {}
          items.addAll(exifItems.isEmpty ? [const MetaItem('EXIF', 'Dados da câmera/arquivo')] : exifItems);
        } else if (ch.type == 'XMP ') {
          size += ch.length + 8;
          items.add(const MetaItem('XMP', 'Dados de edição/autoria (Adobe XMP)'));
        }
      }
    case SniffedKind.gif:
      for (final ext in _gifMetadataBlocks(bytes)) {
        size += ext.$2 - ext.$1;
        items.add(ext.$3);
      }
    default:
      break;
  }
  return ImageMetaReport(kind, items, size);
}

img.ExifData? _safeExif(Uint8List bytes) {
  try {
    final e = img.decodeJpgExif(bytes);
    return (e == null || e.isEmpty) ? null : e;
  } catch (_) {
    return null;
  }
}

List<MetaItem> _describeExif(img.ExifData exif) {
  final out = <MetaItem>[];
  String? str(img.IfdDirectory d, int tag) {
    final v = d[tag];
    if (v == null) return null;
    final s = v.toString().replaceAll('\x00', '').trim();
    return s.isEmpty ? null : s;
  }

  final ifd0 = exif.imageIfd;
  final sub = exif.exifIfd;
  final gps = exif.gpsIfd;

  final camera = [str(ifd0, 0x010F), str(ifd0, 0x0110)].whereType<String>().toList();
  if (camera.isNotEmpty) {
    // Muitos celulares repetem a marca no modelo ("Apple" + "Apple iPhone 15").
    final text = camera.length == 2 && camera[1].toLowerCase().startsWith(camera[0].toLowerCase())
        ? camera[1]
        : camera.join(' ');
    out.add(MetaItem('Câmera / aparelho', text, sensitive: true));
  }
  final date = str(sub, 0x9003) ?? str(ifd0, 0x0132);
  if (date != null) out.add(MetaItem('Data e hora da foto', _formatExifDate(date), sensitive: true));

  final loc = _gpsText(gps);
  if (loc != null) out.add(MetaItem('Localização (GPS)', loc, sensitive: true));

  final lens = str(sub, 0xA434);
  if (lens != null) out.add(MetaItem('Lente', lens));
  final software = str(ifd0, 0x0131);
  if (software != null) out.add(MetaItem('Software', software));
  final artist = str(ifd0, 0x013B);
  if (artist != null) out.add(MetaItem('Autor', artist, sensitive: true));
  final copyright = str(ifd0, 0x8298);
  if (copyright != null) out.add(MetaItem('Direitos autorais', copyright));
  final desc = str(ifd0, 0x010E);
  if (desc != null) out.add(MetaItem('Descrição', desc));
  final owner = str(sub, 0xA430);
  if (owner != null) out.add(MetaItem('Dono da câmera', owner, sensitive: true));
  final serial = str(sub, 0xA431);
  if (serial != null) out.add(MetaItem('Número de série', serial, sensitive: true));
  if (!exif.thumbnailIfd.isEmpty) out.add(const MetaItem('Miniatura embutida', 'Cópia pequena da foto original'));
  final o = ifd0.orientation;
  if (o != null && o > 1) out.add(const MetaItem('Rotação', 'A foto será girada de verdade antes da limpeza'));
  if (out.isEmpty) out.add(const MetaItem('EXIF', 'Dados técnicos da câmera/arquivo'));
  return out;
}

String _formatExifDate(String s) {
  final m = RegExp(r'^(\d{4}):(\d{2}):(\d{2})\s+(\d{2}):(\d{2})').firstMatch(s);
  return m == null ? s : '${m[3]}/${m[2]}/${m[1]} às ${m[4]}:${m[5]}';
}

String? _gpsText(img.IfdDirectory gps) {
  double? coord(int tag, int refTag) {
    final v = gps[tag];
    if (v == null || v.length < 3) return null;
    double r(int i) {
      final q = v.toRational(i);
      return q.denominator == 0 ? 0 : q.numerator / q.denominator;
    }

    var d = r(0) + r(1) / 60 + r(2) / 3600;
    final ref = gps[refTag]?.toString().trim().toUpperCase() ?? '';
    if (ref.startsWith('S') || ref.startsWith('W')) d = -d;
    return d;
  }

  final lat = coord(0x0002, 0x0001);
  final lon = coord(0x0004, 0x0003);
  if (lat == null || lon == null || (lat == 0 && lon == 0)) return gps.isEmpty ? null : 'Dados de GPS presentes';
  return '${lat.toStringAsFixed(5)}, ${lon.toStringAsFixed(5)}';
}

// ---------------------------------------------------------------------------
// Remoção
// ---------------------------------------------------------------------------

/// Remove os metadados mantendo a imagem idêntica (perfil de cor preservado).
CleanResult stripImageMetadata(Uint8List bytes, SniffedKind kind) {
  switch (kind) {
    case SniffedKind.jpg:
      final o = _safeExif(bytes)?.imageIfd.orientation;
      if (o != null && o > 1) {
        final decoded = img.decodeJpg(bytes);
        if (decoded != null) {
          final upright = img.bakeOrientation(decoded)..exif = img.ExifData();
          return CleanResult(_stripJpeg(img.encodeJpg(upright, quality: 95)), reencoded: true);
        }
      }
      return CleanResult(_stripJpeg(bytes), reencoded: false);
    case SniffedKind.png:
      return CleanResult(_stripPng(bytes), reencoded: false);
    case SniffedKind.webp:
      return CleanResult(_stripWebp(bytes), reencoded: false);
    case SniffedKind.gif:
      return CleanResult(_stripGif(bytes), reencoded: false);
    default:
      return CleanResult(bytes, reencoded: false);
  }
}

// --- JPEG ---

class _Seg {
  const _Seg(this.marker, this.start, this.dataStart, this.dataEnd);
  final int marker, start, dataStart, dataEnd;
  int get length => dataEnd - start;
}

/// Segmentos antes do início da imagem comprimida (SOS).
List<_Seg> _jpegSegments(Uint8List b) {
  final out = <_Seg>[];
  if (b.length < 4 || b[0] != 0xFF || b[1] != 0xD8) return out;
  var i = 2;
  while (i + 4 <= b.length) {
    if (b[i] != 0xFF) break;
    final m = b[i + 1];
    if (m == 0xFF) {
      i++; // preenchimento
      continue;
    }
    if (m == 0xDA || m == 0xD9) break; // SOS / EOI
    final len = (b[i + 2] << 8) | b[i + 3];
    if (len < 2 || i + 2 + len > b.length) break;
    out.add(_Seg(m, i, i + 4, i + 2 + len));
    i += 2 + len;
  }
  return out;
}

/// APP0 (JFIF), APP2 (perfil de cor ICC) e APP14 (Adobe, cores) ficam;
/// os demais APPn e comentários saem.
bool _jpegIsMetadata(int m, Uint8List b, _Seg s) {
  if (m == 0xFE) return true;
  if (m < 0xE0 || m > 0xEF) return false;
  if (m == 0xE0) return !_startsWith(b, s.dataStart, 'JFIF\x00'); // APP0 "JFXX" etc.
  if (m == 0xE2) return !_startsWith(b, s.dataStart, 'ICC_PROFILE\x00');
  if (m == 0xEE) return false;
  return true;
}

Uint8List _stripJpeg(Uint8List b) {
  final segs = _jpegSegments(b);
  if (segs.isEmpty) return b;
  final out = BytesBuilder(copy: false)..add(Uint8List.sublistView(b, 0, 2));
  var pos = 2;
  for (final s in segs) {
    if (s.start > pos) out.add(Uint8List.sublistView(b, pos, s.start));
    if (!_jpegIsMetadata(s.marker, b, s)) out.add(Uint8List.sublistView(b, s.start, s.dataEnd));
    pos = s.dataEnd;
  }
  out.add(Uint8List.sublistView(b, pos));
  return out.toBytes();
}

// --- PNG ---

class _Chunk {
  const _Chunk(this.type, this.start, this.dataStart, this.length);
  final String type;
  final int start, dataStart, length;
}

const _pngMetadataChunks = {'tEXt', 'zTXt', 'iTXt', 'eXIf', 'tIME'};

List<_Chunk> _pngChunks(Uint8List b) {
  final out = <_Chunk>[];
  if (b.length < 8 || b[0] != 0x89 || b[1] != 0x50) return out;
  var i = 8;
  while (i + 12 <= b.length) {
    final len = ByteData.sublistView(b, i, i + 4).getUint32(0);
    if (i + 12 + len > b.length) break;
    final type = String.fromCharCodes(b.sublist(i + 4, i + 8));
    out.add(_Chunk(type, i, i + 8, len));
    i += 12 + len;
    if (type == 'IEND') break;
  }
  return out;
}

MetaItem _describePngChunk(Uint8List b, _Chunk ch) {
  switch (ch.type) {
    case 'eXIf':
      return const MetaItem('EXIF', 'Dados da câmera/arquivo', sensitive: true);
    case 'tIME':
      return const MetaItem('Data de modificação', 'Registrada no arquivo');
    default:
      final data = Uint8List.sublistView(b, ch.dataStart, ch.dataStart + ch.length);
      final nul = data.indexOf(0);
      final key = nul > 0 ? _latin1(data, 0, nul) : 'Texto';
      var value = 'Texto embutido';
      if (ch.type == 'tEXt' && nul >= 0) value = _latin1(data, nul + 1, data.length);
      if (ch.type == 'iTXt' && nul >= 0 && nul + 2 < data.length && data[nul + 1] == 0) {
        // keyword\0 flag method lang\0 translated\0 text (texto em UTF-8, sem compressão)
        var p = nul + 3;
        for (var k = 0; k < 2 && p < data.length; k++) {
          final z = data.indexOf(0, p);
          p = z < 0 ? data.length : z + 1;
        }
        value = utf8.decode(data.sublist(p), allowMalformed: true);
      }
      if (key == 'XML:com.adobe.xmp') return const MetaItem('XMP', 'Dados de edição/autoria (Adobe XMP)');
      final sensitive = const {'Author', 'Copyright', 'Comment', 'Description', 'Source'}.contains(key);
      return MetaItem(_pngKeyLabel(key), _short(value), sensitive: sensitive);
  }
}

String _pngKeyLabel(String key) => switch (key) {
  'Author' => 'Autor',
  'Software' => 'Software',
  'Comment' => 'Comentário',
  'Description' => 'Descrição',
  'Title' => 'Título',
  'Copyright' => 'Direitos autorais',
  'Creation Time' => 'Data de criação',
  'Source' => 'Origem',
  _ => key,
};

Uint8List _stripPng(Uint8List b) {
  final chunks = _pngChunks(b);
  if (chunks.isEmpty) return b;
  final out = BytesBuilder(copy: false)..add(Uint8List.sublistView(b, 0, 8));
  for (final ch in chunks) {
    if (!_pngMetadataChunks.contains(ch.type))
      out.add(Uint8List.sublistView(b, ch.start, ch.dataStart + ch.length + 4));
  }
  return out.toBytes();
}

// --- WebP (RIFF) ---

List<_Chunk> _riffChunks(Uint8List b) {
  final out = <_Chunk>[];
  if (b.length < 12 || !_startsWith(b, 0, 'RIFF') || !_startsWith(b, 8, 'WEBP')) return out;
  var i = 12;
  while (i + 8 <= b.length) {
    final type = String.fromCharCodes(b.sublist(i, i + 4));
    final len = ByteData.sublistView(b, i + 4, i + 8).getUint32(0, Endian.little);
    if (i + 8 + len > b.length) break;
    out.add(_Chunk(type, i, i + 8, len));
    i += 8 + len + (len.isOdd ? 1 : 0);
  }
  return out;
}

Uint8List _stripWebp(Uint8List b) {
  final chunks = _riffChunks(b);
  if (chunks.isEmpty) return b;
  final body = BytesBuilder(copy: false);
  for (final ch in chunks) {
    if (ch.type == 'EXIF' || ch.type == 'XMP ') continue;
    final end = (ch.dataStart + ch.length + (ch.length.isOdd ? 1 : 0)).clamp(0, b.length);
    final part = Uint8List.fromList(b.sublist(ch.start, end));
    if (ch.type == 'VP8X' && part.length > 8) part[8] &= ~0x0C; // apaga as flags de EXIF (0x08) e XMP (0x04)
    body.add(part);
  }
  final payload = body.toBytes();
  final header = ByteData(12)
    ..setUint8(0, 0x52)
    ..setUint8(1, 0x49)
    ..setUint8(2, 0x46)
    ..setUint8(3, 0x46)
    ..setUint32(4, payload.length + 4, Endian.little)
    ..setUint8(8, 0x57)
    ..setUint8(9, 0x45)
    ..setUint8(10, 0x42)
    ..setUint8(11, 0x50);
  return (BytesBuilder(copy: false)
        ..add(header.buffer.asUint8List())
        ..add(payload))
      .toBytes();
}

// --- GIF ---

/// Blocos de comentário e de aplicativo (XMP etc.). O bloco NETSCAPE2.0
/// (repetição da animação) é mantido.
List<(int, int, MetaItem)> _gifMetadataBlocks(Uint8List b) {
  final out = <(int, int, MetaItem)>[];
  if (b.length < 13 || !_startsWith(b, 0, 'GIF')) return out;
  var i = 13;
  if (b[10] & 0x80 != 0) i += 3 * (1 << ((b[10] & 0x07) + 1));
  int skipSubBlocks(int p) {
    while (p < b.length) {
      final n = b[p];
      p += 1 + n;
      if (n == 0) break;
    }
    return p;
  }

  while (i < b.length) {
    final t = b[i];
    if (t == 0x3B) break; // fim
    if (t == 0x21 && i + 1 < b.length) {
      final label = b[i + 1];
      final end = skipSubBlocks(i + 2);
      if (label == 0xFE) {
        out.add((i, end, MetaItem('Comentário', _short(_latin1(b, i + 3, (i + 3 + b[i + 2]).clamp(0, b.length))))));
      } else if (label == 0xFF && i + 14 <= b.length) {
        final app = _latin1(b, i + 3, i + 14);
        if (!app.startsWith('NETSCAPE') && !app.startsWith('ANIMEXTS')) {
          out.add((
            i,
            end,
            MetaItem(
              app.startsWith('XMP') ? 'XMP' : 'Dados de aplicativo',
              app.startsWith('XMP') ? 'Dados de edição/autoria (Adobe XMP)' : app.trim(),
            ),
          ));
        }
      }
      i = end;
    } else if (t == 0x2C && i + 10 <= b.length) {
      var p = i + 10;
      if (b[i + 9] & 0x80 != 0) p += 3 * (1 << ((b[i + 9] & 0x07) + 1));
      i = skipSubBlocks(p + 1);
    } else {
      break; // arquivo inesperado: para sem mexer no resto
    }
  }
  return out;
}

Uint8List _stripGif(Uint8List b) {
  final blocks = _gifMetadataBlocks(b);
  if (blocks.isEmpty) return b;
  final out = BytesBuilder(copy: false);
  var pos = 0;
  for (final (s, e, _) in blocks) {
    out.add(Uint8List.sublistView(b, pos, s));
    pos = e;
  }
  out.add(Uint8List.sublistView(b, pos));
  return out.toBytes();
}

// --- util ---

bool _startsWith(Uint8List b, int at, String s) {
  if (at + s.length > b.length) return false;
  for (var k = 0; k < s.length; k++) {
    if (b[at + k] != s.codeUnitAt(k)) return false;
  }
  return true;
}

String _latin1(Uint8List b, int start, int end) =>
    latin1.decode(b.sublist(start.clamp(0, b.length), end.clamp(0, b.length))).replaceAll('\x00', '').trim();

String _short(String s) => s.length > 120 ? '${s.substring(0, 117)}…' : s;
