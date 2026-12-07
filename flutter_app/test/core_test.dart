import 'package:flutter_test/flutter_test.dart';
import 'package:pdfpainel/core/errors.dart';
import 'package:pdfpainel/core/format.dart';
import 'package:pdfpainel/core/pix.dart';
import 'package:pdfpainel/core/ranges.dart';
import 'package:pdfpainel/core/tools.dart';

Matcher throwsMsg(Pattern p) =>
    throwsA(isA<PdfError>().having((e) => e.message, 'message', contains(p)));

void main() {
  group('parseRangeGroups', () {
    test('interpreta páginas e intervalos', () {
      expect(parseRangeGroups('1-3, 5, 8-10', 10), [
        [0, 1, 2],
        [4],
        [7, 8, 9],
      ]);
    });
    test('aceita intervalo aberto e decrescente', () {
      expect(parseRangeGroups('8-', 10), [
        [7, 8, 9],
      ]);
      expect(parseRangeGroups('3-1', 5), [
        [2, 1, 0],
      ]);
      expect(parseRangeGroups('2–3', 5), [
        [1, 2],
      ]);
    });
    test('rejeita páginas inexistentes e sintaxe inválida', () {
      expect(() => parseRangeGroups('0', 5), throwsMsg('não existe'));
      expect(() => parseRangeGroups('6', 5), throwsMsg('não existe'));
      expect(() => parseRangeGroups('abc', 5), throwsMsg('inválido'));
      expect(() => parseRangeGroups('  ', 5), throwsMsg('Informe'));
    });
  });

  group('parseRangeSet / formatRange / groupsEvery', () {
    test('remove duplicatas preservando ordem', () => expect(parseRangeSet('3, 1-3', 5), [2, 0, 1]));
    test('compacta índices', () {
      expect(formatRange([0, 1, 2, 4, 7, 8]), '1-3, 5, 8-9');
      expect(formatRange([]), '');
    });
    test('agrupa a cada N', () {
      expect(groupsEvery(5, 2), [
        [0, 1],
        [2, 3],
        [4],
      ]);
      expect(() => groupsEvery(5, 0), throwsA(isA<PdfError>()));
    });
  });

  group('formatação', () {
    test('sequenceName com 4 dígitos e ordem alfabética', () {
      expect([0, 1, 2, 3].map((i) => sequenceName(i, 4, 'jpg')), ['0000.jpg', '0001.jpg', '0002.jpg', '0003.jpg']);
      expect(sequenceName(9999, 10000, 'png'), '9999.png');
      expect(sequenceName(5, 10001, 'jpg'), '00005.jpg');
    });
    test('dateStamp DD MM AA', () {
      expect(dateStamp(DateTime(2026, 5, 1)), '01 05 26');
      expect(dateStamp(DateTime(2030, 1, 9)), '09 01 30');
    });
    test('formatBytes e plural em pt-BR', () {
      expect(formatBytes(512), '512 B');
      expect(formatBytes(1536), '1,5 KB');
      expect(formatBytes(25 * 1024 * 1024), '25 MB');
      expect(plural(1, 'página', 'páginas'), '1 página');
      expect(plural(12345, 'página', 'páginas'), '12.345 páginas');
    });
    test('baseName remove extensão e caracteres proibidos', () {
      expect(baseName('Relatório: final?.pdf'), 'Relatório_ final_');
      expect(baseName('.pdf'), 'documento');
    });
    test('formatPageNumber', () {
      expect(formatPageNumber(NumberFormat.paginaNDeTotal, 2, 9), 'Página 2 de 9');
      expect(formatPageNumber(NumberFormat.nTotal, 2, 9), '2 / 9');
    });
  });

  group('registro de ferramentas', () {
    test('slugs únicos e em formato URL', () {
      final slugs = tools.map((t) => t.slug).toList();
      expect(slugs.toSet().length, slugs.length);
      for (final s in slugs) {
        expect(RegExp(r'^[a-z0-9]+(-[a-z0-9]+)*$').hasMatch(s), isTrue, reason: s);
      }
      expect(tools.length, 19); // 17 do site + Ler PDF e Ler QR Code (só no app)
    });
    test('toda categoria possui ferramentas', () {
      for (final c in categories) {
        expect(tools.any((t) => t.category == c.id), isTrue, reason: c.name);
      }
    });
    test('ferramentas de servidor declaram a capacidade', () {
      for (final t in tools.where((t) => !t.isLocal)) {
        expect(t.capability, isNotNull, reason: t.slug);
      }
    });
    test('busca ignora acentos e filtra por categoria', () {
      expect(searchTools('pagina').map((t) => t.slug), contains('numeros-de-pagina'));
      expect(searchTools('SÊNHA').map((t) => t.slug), ['proteger-pdf', 'desbloquear-pdf']);
      expect(searchTools('', CategoryId.otimizar).map((t) => t.slug), ['comprimir-pdf']);
      expect(searchTools('xyz-inexistente'), isEmpty);
    });
    test('populares primeiro, sem perder nenhuma', () {
      final ordered = popularFirst(tools);
      expect(ordered.take(2).map((t) => t.slug), popularSlugs);
      expect(ordered.length, tools.length);
    });
  });

  group('Pix', () {
    test('CRC16/CCITT-FALSE confere com o vetor padrão', () => expect(crc16('123456789'), '29B1'));
    test('payload estático com CRC correto', () {
      final p = Pix.payload;
      expect(p, startsWith('000201010211'));
      expect(p, contains('br.gov.bcb.pix'));
      expect(p, contains(Pix.key));
      expect(p, contains('5303986'));
      expect(p.substring(p.length - 4), crc16(p.substring(0, p.length - 4)));
    });
    test('remove acentos e respeita limites', () {
      final p = buildPixPayload(key: 'k', name: 'José da Conceição Ferreira Júnior', city: 'São José dos Campos');
      expect(p, contains('5925Jose da Conceicao Ferrei'));
      expect(p, contains('6015Sao Jose dos Ca'));
    });
  });
}
