import 'dart:typed_data';

import 'tools.dart';

/// Limite por arquivo para ferramentas que rodam no dispositivo.
const localMaxMb = 950;

/// Acima deste tamanho (total), avisamos que o processamento pode ser lento.
const largeFileMb = 300;

enum SniffedKind { pdf, jpg, png, webp, gif, bmp, office, unknown }

final _officeExt = RegExp(r'\.(docx?|odt|rtf|xlsx?|ods|pptx?|odp)$', caseSensitive: false);

/// Identifica o tipo do arquivo pela assinatura binária (e pela extensão, no caso do Office).
SniffedKind sniffBytes(Uint8List bytes, String name) {
  final head = bytes.length > 1024 ? bytes.sublist(0, 1024) : bytes;
  bool s(int i, List<int> sig) {
    if (head.length < i + sig.length) return false;
    for (var k = 0; k < sig.length; k++) {
      if (head[i + k] != sig[k]) return false;
    }
    return true;
  }

  if (hasPdfHeader(head)) return SniffedKind.pdf;
  if (s(0, [0xff, 0xd8, 0xff])) return SniffedKind.jpg;
  if (s(0, [0x89, 0x50, 0x4e, 0x47])) return SniffedKind.png;
  if (s(0, [0x52, 0x49, 0x46, 0x46]) && s(8, [0x57, 0x45, 0x42, 0x50])) return SniffedKind.webp;
  if (s(0, [0x47, 0x49, 0x46, 0x38])) return SniffedKind.gif;
  if (s(0, [0x42, 0x4d])) return SniffedKind.bmp;
  if (_officeExt.hasMatch(name)) return SniffedKind.office;
  return SniffedKind.unknown;
}

bool kindMatches(AcceptKind accept, SniffedKind kind) => switch (accept) {
      AcceptKind.pdf => kind == SniffedKind.pdf,
      AcceptKind.image => const [SniffedKind.jpg, SniffedKind.png, SniffedKind.webp, SniffedKind.gif, SniffedKind.bmp]
          .contains(kind),
      AcceptKind.office => kind == SniffedKind.office,
    };

/// Procura "%PDF-" no primeiro KB.
bool hasPdfHeader(Uint8List bytes) {
  final n = bytes.length < 1024 ? bytes.length : 1024;
  for (var i = 0; i + 4 < n; i++) {
    if (bytes[i] == 0x25 && bytes[i + 1] == 0x50 && bytes[i + 2] == 0x44 && bytes[i + 3] == 0x46 && bytes[i + 4] == 0x2d) {
      return true;
    }
  }
  return false;
}

/// Lê a orientação EXIF de um JPEG (1 = normal). Retorna 1 se ausente/inválida.
int jpegOrientation(Uint8List bytes) {
  final view = ByteData.sublistView(bytes);
  if (view.lengthInBytes < 4 || view.getUint16(0) != 0xffd8) return 1;
  var offset = 2;
  while (offset + 4 < view.lengthInBytes) {
    final marker = view.getUint16(offset);
    final size = view.getUint16(offset + 2);
    if (marker == 0xffe1 && offset + 10 < view.lengthInBytes && view.getUint32(offset + 4) == 0x45786966) {
      final tiff = offset + 10;
      if (tiff + 8 > view.lengthInBytes) return 1;
      final endian = view.getUint16(tiff) == 0x4949 ? Endian.little : Endian.big;
      final ifd = tiff + view.getUint32(tiff + 4, endian);
      if (ifd + 2 > view.lengthInBytes) return 1;
      final entries = view.getUint16(ifd, endian);
      for (var i = 0; i < entries; i++) {
        final entry = ifd + 2 + i * 12;
        if (entry + 10 > view.lengthInBytes) return 1;
        if (view.getUint16(entry, endian) == 0x0112) {
          final v = view.getUint16(entry + 8, endian);
          return v >= 1 && v <= 8 ? v : 1;
        }
      }
      return 1;
    }
    if ((marker & 0xff00) != 0xff00 || size < 2) return 1;
    offset += 2 + size;
  }
  return 1;
}
