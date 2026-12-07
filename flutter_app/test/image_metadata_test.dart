import 'dart:convert';
import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:image/image.dart' as img;
import 'package:pdfpainel/core/files.dart';
import 'package:pdfpainel/core/image_metadata.dart';

Uint8List _jpegWithExif({int orientation = 1}) {
  final im = img.Image(width: 40, height: 20);
  img.fill(im, color: img.ColorRgb8(200, 30, 30));
  final exif = img.ExifData();
  exif.imageIfd[0x010F] = img.IfdValueAscii('Apple');
  exif.imageIfd[0x0110] = img.IfdValueAscii('Apple iPhone 15');
  exif.imageIfd[0x0131] = img.IfdValueAscii('Editor X');
  exif.imageIfd[0x0112] = img.IfdValueShort(orientation);
  exif.exifIfd[0x9003] = img.IfdValueAscii('2026:12:07 14:30:00');
  exif.gpsIfd[0x0001] = img.IfdValueAscii('S');
  exif.gpsIfd[0x0002] = img.IfdValueRational.list([img.Rational(23, 1), img.Rational(33, 1), img.Rational(0, 1)]);
  exif.gpsIfd[0x0003] = img.IfdValueAscii('W');
  exif.gpsIfd[0x0004] = img.IfdValueRational.list([img.Rational(46, 1), img.Rational(38, 1), img.Rational(0, 1)]);
  im.exif = exif;
  final jpg = img.encodeJpg(im, quality: 90);
  // Comentário (COM) logo após o SOI.
  final com = [0xFF, 0xFE, 0x00, 0x0A, ...latin1.encode('segredo!')];
  return Uint8List.fromList([...jpg.sublist(0, 2), ...com, ...jpg.sublist(2)]);
}

Uint8List _pngWithText() {
  final png = img.encodePng(img.Image(width: 8, height: 8));
  Uint8List chunk(String type, List<int> data) {
    final b = BytesBuilder();
    b.add((ByteData(4)..setUint32(0, data.length)).buffer.asUint8List());
    b.add(latin1.encode(type));
    b.add(data);
    b.add([0, 0, 0, 0]); // CRC não é conferido pelo removedor
    return b.toBytes();
  }

  return Uint8List.fromList([
    ...png.sublist(0, 33), // assinatura + IHDR
    ...chunk('tEXt', [...latin1.encode('Author'), 0, ...latin1.encode('Diego')]),
    ...chunk('tIME', List.filled(7, 1)),
    ...png.sublist(33),
  ]);
}

void main() {
  test('JPG: encontra câmera, data, GPS e comentário; remove tudo', () {
    final jpg = _jpegWithExif();
    final r = inspectImageMetadata(jpg, SniffedKind.jpg);
    final text = r.items.map((i) => i.toString()).join('\n');
    expect(text, contains('Câmera / aparelho: Apple iPhone 15'));
    expect(text, contains('Data e hora da foto: 07/12/2026 às 14:30'));
    expect(text, contains('Localização (GPS): -23.55000, -46.63333'));
    expect(text, contains('Software: Editor X'));
    expect(text, contains('Comentário: segredo!'));
    expect(r.hasLocation, isTrue);

    final clean = stripImageMetadata(jpg, SniffedKind.jpg);
    expect(clean.reencoded, isFalse);
    expect(inspectImageMetadata(clean.bytes, SniffedKind.jpg).isClean, isTrue);
    expect(img.decodeJpgExif(clean.bytes)?.isEmpty ?? true, isTrue);
    // Pixels intactos: a imagem comprimida é copiada byte a byte.
    final a = img.decodeJpg(jpg)!, b = img.decodeJpg(clean.bytes)!;
    expect(b.getPixel(5, 5), a.getPixel(5, 5));
    expect(clean.bytes.length, lessThan(jpg.length));
  });

  test('JPG com rotação EXIF é girado de verdade antes da limpeza', () {
    final jpg = _jpegWithExif(orientation: 6); // 90°: 40x20 deve virar 20x40
    final clean = stripImageMetadata(jpg, SniffedKind.jpg);
    expect(clean.reencoded, isTrue);
    final out = img.decodeJpg(clean.bytes)!;
    expect((out.width, out.height), (20, 40));
    expect(inspectImageMetadata(clean.bytes, SniffedKind.jpg).isClean, isTrue);
  });

  test('PNG: remove textos e data, mantém a imagem válida', () {
    final png = _pngWithText();
    final r = inspectImageMetadata(png, SniffedKind.png);
    expect(r.items.map((i) => i.toString()), containsAll(['Autor: Diego', 'Data de modificação: Registrada no arquivo']));
    final clean = stripImageMetadata(png, SniffedKind.png).bytes;
    expect(inspectImageMetadata(clean, SniffedKind.png).isClean, isTrue);
    expect(img.decodePng(clean)!.width, 8);
  });

  test('WebP: remove EXIF/XMP e corrige cabeçalho e flags', () {
    Uint8List ch(String t, List<int> d) => Uint8List.fromList([
          ...latin1.encode(t),
          ...(ByteData(4)..setUint32(0, d.length, Endian.little)).buffer.asUint8List(),
          ...d,
          if (d.length.isOdd) 0,
        ]);
    final body = [
      ...ch('VP8X', [0x0C, 0, 0, 0, 7, 0, 0, 7, 0, 0]),
      ...ch('VP8L', [1, 2, 3]),
      ...ch('EXIF', latin1.encode('MM\x00*dados')),
      ...ch('XMP ', latin1.encode('<x:xmpmeta/>')),
    ];
    final webp = Uint8List.fromList([
      ...latin1.encode('RIFF'),
      ...(ByteData(4)..setUint32(0, body.length + 4, Endian.little)).buffer.asUint8List(),
      ...latin1.encode('WEBP'),
      ...body,
    ]);
    expect(inspectImageMetadata(webp, SniffedKind.webp).items.map((i) => i.label), containsAll(['EXIF', 'XMP']));
    final clean = stripImageMetadata(webp, SniffedKind.webp).bytes;
    expect(inspectImageMetadata(clean, SniffedKind.webp).isClean, isTrue);
    expect(ByteData.sublistView(clean, 4, 8).getUint32(0, Endian.little), clean.length - 8);
    expect(clean[20] & 0x0C, 0); // flags do VP8X
    expect(latin1.decode(clean.sublist(30, 34)), 'VP8L');
  });

  test('GIF: remove comentários e mantém a animação válida', () {
    final anim = img.Image(width: 4, height: 4)..addFrame(img.Image(width: 4, height: 4));
    final gif = img.encodeGif(anim);
    // Insere um bloco de comentário antes do trailer.
    final withCom = Uint8List.fromList([...gif.sublist(0, gif.length - 1), 0x21, 0xFE, 4, ...latin1.encode('oi!!'), 0, 0x3B]);
    expect(inspectImageMetadata(withCom, SniffedKind.gif).items.single.toString(), 'Comentário: oi!!');
    final clean = stripImageMetadata(withCom, SniffedKind.gif).bytes;
    expect(clean, gif);
    expect(img.decodeGif(clean), isNotNull);
  });
}
