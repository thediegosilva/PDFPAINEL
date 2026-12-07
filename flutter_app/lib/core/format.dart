/// Formatação de tamanhos, plurais e nomes de arquivo (pt-BR).
library;

String _decimal(double v, int digits) {
  var s = v.toStringAsFixed(digits);
  if (s.contains('.')) s = s.replaceFirst(RegExp(r'\.?0+$'), '');
  return s.replaceAll('.', ',');
}

/// Agrupa milhares com ponto: 12345 → "12.345".
String formatInt(int n) {
  final s = n.abs().toString();
  final buf = StringBuffer(n < 0 ? '-' : '');
  for (var i = 0; i < s.length; i++) {
    if (i > 0 && (s.length - i) % 3 == 0) buf.write('.');
    buf.write(s[i]);
  }
  return buf.toString();
}

String formatBytes(num bytes) {
  if (bytes.isNaN || bytes < 0) return '—';
  if (bytes < 1024) return '$bytes B';
  const units = ['KB', 'MB', 'GB'];
  var v = bytes / 1024;
  var i = 0;
  while (v >= 1024 && i < units.length - 1) {
    v /= 1024;
    i++;
  }
  return '${_decimal(v, v < 10 ? 1 : 0)} ${units[i]}';
}

String plural(int n, String one, String many) => '${formatInt(n)} ${n == 1 ? one : many}';

final _ext = RegExp(r'\.[^./\\]+$');
final _unsafe = RegExp(r'[\\/:*?"<>|\x00-\x1f]+');

/// Nome base seguro para downloads, sem extensão.
String baseName(String filename) {
  final noExt = filename.replaceFirst(_ext, '');
  var clean = noExt.replaceAll(_unsafe, '_').replaceAll(RegExp(r'\s+'), ' ').trim();
  if (clean.length > 80) clean = clean.substring(0, 80);
  return clean.isEmpty ? 'documento' : clean;
}

/// Nome sequencial com zeros à esquerda: 0000, 0001, 0002…
/// Usa no mínimo 4 dígitos (mais, se houver 10.000 ou mais arquivos), garantindo
/// que a ordem alfabética seja igual à ordem das páginas.
String sequenceName(int index, int total, String ext) {
  final digits = [4, '${total - 1 < 0 ? 0 : total - 1}'.length].reduce((a, b) => a > b ? a : b);
  return '${'$index'.padLeft(digits, '0')}.$ext';
}

/// Data no formato "DD MM AA" (ex.: 01 05 26), no fuso horário de quem está usando.
String dateStamp([DateTime? date]) {
  final d = date ?? DateTime.now();
  String two(int v) => '$v'.padLeft(2, '0');
  return '${two(d.day)} ${two(d.month)} ${two(d.year % 100)}';
}

/// Normaliza texto para busca: sem acentos e sem diferenciar maiúsculas.
String normalizeSearch(String s) {
  const from = 'àáâãäåçèéêëìíîïñòóôõöùúûüýÿ';
  const to = 'aaaaaaceeeeiiiinooooouuuuyy';
  final lower = s.toLowerCase().trim();
  final buf = StringBuffer();
  for (final ch in lower.split('')) {
    final i = from.indexOf(ch);
    buf.write(i >= 0 ? to[i] : ch);
  }
  return buf.toString();
}
