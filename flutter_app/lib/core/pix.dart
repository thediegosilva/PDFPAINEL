/// Geração do "BR Code" Pix estático (padrão EMV® QRCPS do Banco Central).
/// Sem valor definido: o aplicativo do banco pergunta quanto a pessoa quer enviar.
library;

String _field(String id, String value) {
  if (value.length > 99) throw ArgumentError('Campo $id excede 99 caracteres');
  return '$id${value.length.toString().padLeft(2, '0')}$value';
}

/// CRC16/CCITT-FALSE (polinômio 0x1021, valor inicial 0xFFFF), exigido pelo padrão.
String crc16(String payload) {
  var crc = 0xffff;
  for (final unit in payload.codeUnits) {
    crc ^= unit << 8;
    for (var b = 0; b < 8; b++) {
      crc = (crc & 0x8000) != 0 ? ((crc << 1) ^ 0x1021) & 0xffff : (crc << 1) & 0xffff;
    }
  }
  return crc.toRadixString(16).toUpperCase().padLeft(4, '0');
}

String _sanitize(String s, int max) {
  const from = 'ÀÁÂÃÄÇÈÉÊËÌÍÎÏÑÒÓÔÕÖÙÚÛÜÝàáâãäçèéêëìíîïñòóôõöùúûüýÿ';
  const to = 'AAAAACEEEEIIIINOOOOOUUUUYaaaaaceeeeiiiinooooouuuuyy';
  final buf = StringBuffer();
  for (final ch in s.split('')) {
    final i = from.indexOf(ch);
    buf.write(i >= 0 ? to[i] : ch);
  }
  final clean = buf.toString().replaceAll(RegExp(r'[^A-Za-z0-9 .-]'), '').trim();
  return clean.length > max ? clean.substring(0, max) : clean;
}

String buildPixPayload({required String key, required String name, required String city, String txid = '***'}) {
  final merchantAccount = _field('00', 'br.gov.bcb.pix') + _field('01', key);
  final body = _field('00', '01') + // Payload Format Indicator
      _field('01', '11') + // Point of Initiation: estático (reutilizável)
      _field('26', merchantAccount) +
      _field('52', '0000') + // Merchant Category Code
      _field('53', '986') + // Moeda: BRL
      _field('58', 'BR') +
      _field('59', _sanitize(name, 25)) +
      _field('60', _sanitize(city, 15)) +
      _field('62', _field('05', txid)) +
      '6304';
  return body + crc16(body);
}

/// Dados de recebimento das doações via Pix (chave aleatória).
abstract final class Pix {
  static const key = 'd30c1d05-eef8-49d3-968b-5c0e6ae41d29';
  static const name = 'Diego Oliveira da Silva';
  static const city = 'Rio de Janeiro';
  static final payload = buildPixPayload(key: key, name: name, city: city);
}

/// Dados do autor exibidos no app (fonte: perfil público do GitHub).
abstract final class Author {
  static const name = 'Diego Silva';
  static const github = 'https://github.com/thediegosilva';
  static const linkedin = 'https://www.linkedin.com/in/thediegosilva';
  static const instagram = 'https://www.instagram.com/heydiegosilva';
  static const portfolio = 'https://thediegosilva.github.io';
  static const copyrightYear = 2026;
}
