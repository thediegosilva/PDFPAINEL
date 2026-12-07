/// Interpretação do conteúdo de QR Codes e leitura a partir de imagens.
library;

import 'dart:convert';
import 'dart:math' as math;
import 'dart:typed_data';

import 'package:image/image.dart' as img;
import 'package:zxing2/qrcode.dart';
import 'package:zxing2/zxing2.dart';

enum QrKind { url, pix, wifi, email, phone, text }

class QrContent {
  const QrContent._(this.raw, this.kind, {this.uri, this.wifiSsid, this.wifiPassword});

  final String raw;
  final QrKind kind;

  /// Endereço a abrir (link, mailto:, tel:). Nulo quando só dá para copiar.
  final Uri? uri;
  final String? wifiSsid;
  final String? wifiPassword;

  String get label => switch (kind) {
        QrKind.url => 'Link',
        QrKind.pix => 'Código Pix (copia e cola)',
        QrKind.wifi => 'Rede Wi-Fi',
        QrKind.email => 'E-mail',
        QrKind.phone => 'Telefone',
        QrKind.text => 'Texto',
      };

  factory QrContent.parse(String raw) {
    final t = raw.trim();
    final lower = t.toLowerCase();

    // Links: só http(s) — outros esquemas (javascript:, intent:…) ficam como texto.
    if (RegExp(r'^https?://\S+$', caseSensitive: false).hasMatch(t) ||
        RegExp(r'^www\.\S+\.\S+$', caseSensitive: false).hasMatch(t)) {
      final uri = Uri.tryParse(lower.startsWith('www.') ? 'https://$t' : t);
      if (uri != null && uri.host.isNotEmpty) return QrContent._(raw, QrKind.url, uri: uri);
    }
    if (t.startsWith('000201') && lower.contains('br.gov.bcb.pix')) return QrContent._(raw, QrKind.pix);
    if (lower.startsWith('wifi:')) {
      String? field(String k) => RegExp('(?:^|;|:)$k:((?:\\\\.|[^;])*)', caseSensitive: false)
          .firstMatch(t.substring(5))
          ?.group(1)
          ?.replaceAllMapped(RegExp(r'\\(.)'), (m) => m[1]!);
      return QrContent._(raw, QrKind.wifi, wifiSsid: field('S'), wifiPassword: field('P'));
    }
    if (lower.startsWith('mailto:')) return QrContent._(raw, QrKind.email, uri: Uri.tryParse(t));
    if (lower.startsWith('matmsg:')) {
      final to = RegExp(r'TO:([^;]+)', caseSensitive: false).firstMatch(t)?.group(1);
      return QrContent._(raw, QrKind.email, uri: to == null ? null : Uri(scheme: 'mailto', path: to));
    }
    if (lower.startsWith('tel:')) {
      return QrContent._(raw, QrKind.phone, uri: Uri.tryParse('tel:${t.substring(4).replaceAll(RegExp(r'[^\d+]'), '')}'));
    }
    return QrContent._(raw, QrKind.text);
  }
}

/// Decodifica um QR Code de uma foto/print. Retorna nulo se não encontrar.
/// Roda em isolate (via compute) por ser pesado.
String? decodeQrImage(Uint8List bytes) {
  final decoded = img.decodeImage(bytes);
  if (decoded == null) throw const FormatException('imagem inválida');
  final upright = img.bakeOrientation(decoded);

  // Tenta em alguns tamanhos: prints grandes e fotos pequenas se comportam diferente.
  final longest = math.max(upright.width, upright.height);
  final sizes = <int>{if (longest > 1600) 1600, if (longest > 900) 900, math.min(longest, 1600)};
  final hints = DecodeHints()..put(DecodeHintType.tryHarder);
  for (final size in sizes) {
    final im = longest > size
        ? img.copyResize(upright,
            width: upright.width >= upright.height ? size : null, height: upright.height > upright.width ? size : null)
        : upright;
    final pixels = im.convert(numChannels: 4).getBytes(order: img.ChannelOrder.abgr).buffer.asInt32List();
    final source = RGBLuminanceSource(im.width, im.height, pixels);
    for (final LuminanceSource src in [source, InvertedLuminanceSource(source)]) {
      for (final bitmap in [BinaryBitmap(HybridBinarizer(src)), BinaryBitmap(GlobalHistogramBinarizer(src))]) {
        try {
          return _fixText(QRCodeReader().decode(bitmap, hints: hints));
        } on ReaderException {
          // tenta a próxima combinação
        }
      }
    }
  }
  return null;
}

/// O zxing2 decodifica o modo "byte" a partir de bytes com sinal, o que
/// corrompe acentos (vira "�"). Nesse caso refazemos a decodificação a partir
/// dos bytes brutos: UTF-8 (o padrão dos geradores atuais) ou Latin-1.
String _fixText(Result r) {
  if (!r.text.contains('\uFFFD')) return r.text;
  final segments = r.resultMetadata[ResultMetadataType.byteSegments];
  if (segments is! List || segments.isEmpty) return r.text;
  final bytes = <int>[
    for (final seg in segments)
      for (final b in seg as List<int>) b & 0xff,
  ];
  try {
    return utf8.decode(bytes);
  } on FormatException {
    return latin1.decode(bytes);
  }
}
