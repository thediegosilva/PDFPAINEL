import 'errors.dart';

final _part = RegExp(r'^(\d+)\s*(?:[-–]\s*(\d+)?)?$');
final _dash = RegExp('[-–]');

/// Interpreta uma expressão de páginas como "1-3, 5, 8-10" (1-based).
/// Retorna grupos de índices 0-based, um grupo por item da lista.
/// Aceita "-" e "–" como separador e intervalos decrescentes ("5-3").
List<List<int>> parseRangeGroups(String input, int pageCount) {
  final text = input.trim();
  const empty = PdfError(PdfErrorCode.invalidRange, 'Informe ao menos uma página ou intervalo.');
  if (text.isEmpty) throw empty;
  final parts = text.split(RegExp('[,;]')).map((p) => p.trim()).where((p) => p.isNotEmpty).toList();
  if (parts.isEmpty) throw empty;

  return [
    for (final part in parts)
      () {
        final m = _part.firstMatch(part);
        if (m == null) {
          throw PdfError(PdfErrorCode.invalidRange, 'Intervalo inválido: "$part". Use o formato 1-3, 5, 8-10.');
        }
        final start = int.parse(m.group(1)!);
        final end = m.group(2) != null
            ? int.parse(m.group(2)!)
            : _dash.hasMatch(part)
                ? pageCount
                : start;
        for (final n in [start, end]) {
          if (n < 1 || n > pageCount) {
            throw PdfError(
              PdfErrorCode.invalidRange,
              'A página $n não existe. O documento tem $pageCount página${pageCount == 1 ? '' : 's'}.',
            );
          }
        }
        return start <= end
            ? [for (var i = start; i <= end; i++) i - 1]
            : [for (var i = start; i >= end; i--) i - 1];
      }(),
  ];
}

/// Igual a [parseRangeGroups], mas achata e remove duplicatas preservando a ordem.
List<int> parseRangeSet(String input, int pageCount) {
  final seen = <int>{};
  return [
    for (final g in parseRangeGroups(input, pageCount))
      for (final i in g)
        if (seen.add(i)) i,
  ];
}

/// Converte índices 0-based em uma expressão compacta 1-based ("1-3, 5").
String formatRange(Iterable<int> indices) {
  final sorted = indices.toSet().toList()..sort();
  final out = <String>[];
  var i = 0;
  while (i < sorted.length) {
    var j = i;
    while (j + 1 < sorted.length && sorted[j + 1] == sorted[j] + 1) {
      j++;
    }
    out.add(i == j ? '${sorted[i] + 1}' : '${sorted[i] + 1}-${sorted[j] + 1}');
    i = j + 1;
  }
  return out.join(', ');
}

/// Agrupa as páginas em blocos de N (o último pode ser menor).
List<List<int>> groupsEvery(int pageCount, int n) {
  if (n < 1) throw const PdfError(PdfErrorCode.invalidRange, 'Informe um número de páginas maior que zero.');
  return [
    for (var i = 0; i < pageCount; i += n)
      [for (var k = i; k < i + n && k < pageCount; k++) k],
  ];
}

/// Formatos de numeração de página.
enum NumberFormat { n, nTotal, paginaNDeTotal, pagN }

String formatPageNumber(NumberFormat format, int n, int total) => switch (format) {
      NumberFormat.nTotal => '$n / $total',
      NumberFormat.paginaNDeTotal => 'Página $n de $total',
      NumberFormat.pagN => 'Pág. $n',
      NumberFormat.n => '$n',
    };
