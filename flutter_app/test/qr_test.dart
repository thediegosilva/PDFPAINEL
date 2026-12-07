import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:image/image.dart' as img;
import 'package:pdfpainel/core/qr.dart';
import 'package:zxing2/qrcode.dart';

/// Gera um PNG de QR Code (com margem e escala), opcionalmente invertido.
Uint8List qrPng(String text, {int scale = 8, bool invert = false}) {
  // Como os geradores de QR comuns: UTF-8 com ECI.
  final hints = EncodeHints()..put(EncodeHintType.characterSet, CharacterSetECI.UTF8);
  final m = Encoder.encode(text, ErrorCorrectionLevel.m, hints: hints).matrix!;
  const quiet = 4;
  final size = (m.width + quiet * 2) * scale;
  final bg = invert ? img.ColorRgb8(0, 0, 0) : img.ColorRgb8(255, 255, 255);
  final fg = invert ? img.ColorRgb8(255, 255, 255) : img.ColorRgb8(0, 0, 0);
  final im = img.Image(width: size, height: size)..clear(bg);
  for (var y = 0; y < m.height; y++) {
    for (var x = 0; x < m.width; x++) {
      if (m.get(x, y) == 1) {
        img.fillRect(im,
            x1: (x + quiet) * scale, y1: (y + quiet) * scale, x2: (x + quiet + 1) * scale - 1, y2: (y + quiet + 1) * scale - 1, color: fg);
      }
    }
  }
  return img.encodePng(im);
}

void main() {
  group('interpreta o conteúdo', () {
    test('links http(s) e www', () {
      final a = QrContent.parse('https://exemplo.com.br/a?b=1');
      expect(a.kind, QrKind.url);
      expect(a.uri!.host, 'exemplo.com.br');
      final b = QrContent.parse('www.exemplo.com');
      expect(b.kind, QrKind.url);
      expect(b.uri.toString(), 'https://www.exemplo.com');
    });

    test('esquemas perigosos ficam como texto', () {
      expect(QrContent.parse('javascript:alert(1)').kind, QrKind.text);
      expect(QrContent.parse('intent://x#Intent;end').kind, QrKind.text);
      expect(QrContent.parse('https://a b.com').kind, QrKind.text);
    });

    test('Wi-Fi com caracteres escapados', () {
      final w = QrContent.parse(r'WIFI:T:WPA;S:Casa\;2G;P:se\:nha;;');
      expect(w.kind, QrKind.wifi);
      expect(w.wifiSsid, 'Casa;2G');
      expect(w.wifiPassword, 'se:nha');
    });

    test('Pix, e-mail, telefone e texto', () {
      expect(QrContent.parse('00020126580014br.gov.bcb.pix0136abc5204000053039865802BR6304ABCD').kind, QrKind.pix);
      expect(QrContent.parse('mailto:a@b.com').uri.toString(), 'mailto:a@b.com');
      expect(QrContent.parse('MATMSG:TO:a@b.com;SUB:Oi;;').uri.toString(), 'mailto:a@b.com');
      expect(QrContent.parse('tel:+55 21 99999-0000').uri.toString(), 'tel:+5521999990000');
      expect(QrContent.parse('Olá, mundo!').kind, QrKind.text);
    });
  });

  group('lê QR Code de imagem', () {
    test('texto com acentos', () {
      expect(decodeQrImage(qrPng('Olá, PDFPAINEL! ção')), 'Olá, PDFPAINEL! ção');
    });

    test('link em imagem grande (reduzida antes de ler)', () {
      expect(decodeQrImage(qrPng('https://github.com/thediegosilva', scale: 70)), 'https://github.com/thediegosilva');
    });

    test('QR invertido (claro sobre escuro)', () {
      expect(decodeQrImage(qrPng('invertido', invert: true)), 'invertido');
    });

    test('imagem sem QR retorna nulo', () {
      final blank = img.encodePng(img.Image(width: 200, height: 200)..clear(img.ColorRgb8(255, 255, 255)));
      expect(decodeQrImage(blank), isNull);
    });
  });
}
