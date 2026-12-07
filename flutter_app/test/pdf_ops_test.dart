import 'dart:typed_data';
import 'dart:ui' show Size;

import 'package:flutter_test/flutter_test.dart';
import 'package:image/image.dart' as img;
import 'package:pdfpainel/core/errors.dart';
import 'package:pdfpainel/core/files.dart';
import 'package:pdfpainel/core/ranges.dart';
import 'package:pdfpainel/pdf/images.dart';
import 'package:pdfpainel/pdf/pdf_ops.dart';
import 'package:pdfrx_engine/pdfrx_engine.dart';

import 'helpers/pdf_helpers.dart';

Matcher pdfError(PdfErrorCode code) => throwsA(isA<PdfError>().having((e) => e.code, 'code', code));

void main() {
  setUpAll(initPdfium);

  group('validação de entrada', () {
    test('rejeita arquivos que não são PDF', () async {
      await expectLater(getPageCount(Uint8List.fromList('olá'.codeUnits)), pdfError(PdfErrorCode.invalidPdf));
    });
    test('rejeita PDF truncado com mensagem amigável', () async {
      final pdf = makePdf(2);
      await expectLater(getPageCount(Uint8List.sublistView(pdf, 0, 200)), pdfError(PdfErrorCode.invalidPdf));
    });
  });

  group('organizar', () {
    test('junta PDFs preservando a ordem', () async {
      final out = await mergePdfs([makePdf(2), makePdf(1)]);
      expect(await pageTexts(out), ['Pagina 1', 'Pagina 2', 'Pagina 1']);
      expect(String.fromCharCodes(out.take(5)), '%PDF-');
    });
    test('exige ao menos dois arquivos', () async {
      expect(() => mergePdfs([makePdf(1)]), pdfError(PdfErrorCode.emptySelection));
    });
    test('divide por grupos e a cada N páginas', () async {
      final outs = await splitByGroups(makePdf(5), parseRangeGroups('1-2, 5', 5));
      expect(outs.length, 2);
      expect(await pageTexts(outs[0]), ['Pagina 1', 'Pagina 2']);
      expect(await pageTexts(outs[1]), ['Pagina 5']);
      expect((await splitByGroups(makePdf(5), groupsEvery(5, 2))).length, 3);
    });
    test('extrai e remove páginas', () async {
      final pdf = makePdf(4);
      expect(await pageTexts(await extractPages(pdf, [3, 0])), ['Pagina 4', 'Pagina 1']);
      expect(await pageTexts(await removePages(pdf, [1, 2])), ['Pagina 1', 'Pagina 4']);
      expect(() => removePages(pdf, [0, 1, 2, 3]), pdfError(PdfErrorCode.noPagesLeft));
      expect(() => extractPages(pdf, [9]), pdfError(PdfErrorCode.invalidRange));
    });
    test('reordena e gira páginas', () async {
      final out = await organizePages(makePdf(3), const [PagePlan(2, 90), PagePlan(0)]);
      expect(await pageTexts(out), ['Pagina 3', 'Pagina 1']);
      expect(await rotations(out), [PdfPageRotation.clockwise90, PdfPageRotation.none]);
    });
    test('gira só as páginas indicadas, somando à rotação existente', () async {
      final once = await rotatePages(makePdf(3), 90, [0, 2]);
      final twice = await rotatePages(once, 270, [0, 1]);
      expect(await rotations(twice), [PdfPageRotation.none, PdfPageRotation.clockwise270, PdfPageRotation.clockwise90]);
      expect(await pageTexts(twice), ['Pagina 1', 'Pagina 2', 'Pagina 3']);
    });
  });

  group('editar', () {
    test('numera na posição visual correta, inclusive em páginas giradas', () async {
      for (final angle in [0, 90, 180, 270]) {
        final src = await rotatePages(makePdf(1, label: false), angle);
        final out = await addPageNumbers(
          src,
          const PageNumberOptions(position: NumberPosition.bottomRight, fontSize: 30, margin: 10, color: '#000000'),
        );
        expect(await regionHasInk(out, 0, 0.8, 0.85, 0.99, 0.99), isTrue, reason: 'canto inferior direito, $angle°');
        expect(await regionHasInk(out, 0, 0.0, 0.85, 0.3, 0.99), isFalse, reason: 'canto inferior esquerdo, $angle°');
        expect((await pageTexts(out)).single, contains('1'));
      }
    });
    test('numera só o intervalo escolhido, com número inicial', () async {
      final out = await addPageNumbers(
        makePdf(3),
        const PageNumberOptions(format: NumberFormat.paginaNDeTotal, startAt: 5, pages: [1, 2]),
      );
      final texts = await pageTexts(out);
      expect(texts[0], isNot(contains('de')));
      expect(texts[1], contains('Página 5 de 6'));
      expect(texts[2], contains('Página 6 de 6'));
    });
    test("aplica marca d'água centralizada e em mosaico", () async {
      final center = await addWatermark(makePdf(1), const WatermarkOptions(text: 'CONFIDENCIAL', opacity: 1, angle: 0));
      expect((await pageTexts(center)).single, contains('CONFIDENCIAL'));
      expect(await regionHasInk(center, 0, 0.45, 0.48, 0.55, 0.52), isTrue);
      final mosaic = await addWatermark(
        makePdf(1),
        const WatermarkOptions(text: 'X', layout: WatermarkLayout.mosaic, fontSize: 20, opacity: 1),
      );
      expect('X'.allMatches((await pageTexts(mosaic)).single).length, greaterThan(10));
    });
    test('rejeita caracteres que a fonte padrão não suporta', () async {
      expect(() => addWatermark(makePdf(1), const WatermarkOptions(text: 'Olá 🚀')), pdfError(PdfErrorCode.unsupportedChars));
      expect(isStandardFontText('Ação – “Revisão” €'), isTrue);
    });
    test('lê e grava metadados', () async {
      final out = await writeMetadata(
        makePdf(2),
        const PdfMetadata(title: ' Relatório ', author: 'Ana', keywords: 'a; b ,c', creator: 'Teste'),
      );
      final meta = await readMetadata(out);
      expect(meta.title, 'Relatório');
      expect(meta.author, 'Ana');
      expect(meta.keywords, 'a, b, c');
      expect(meta.creator, 'Teste');
      expect(meta.producer, producer);
      expect(meta.pageCount, 2);
    });
  });

  group('converter e assinar', () {
    Uint8List png(int w, int h) => img.encodePng(img.Image(width: w, height: h)..clear(img.ColorRgb8(255, 0, 0)));

    test('converte imagens em PDF com tamanhos de página diferentes', () async {
      final wide = await prepareImage(png(400, 200), SniffedKind.png);
      final jpg = await prepareImage(img.encodeJpg(img.Image(width: 100, height: 300)), SniffedKind.jpg);
      final out = await imagesToPdf([wide, jpg], const ImagesToPdfOptions(pageSize: PageSizeOption.a4));
      final doc = await PdfDocument.openData(out);
      expect(doc.pages.length, 2);
      expect(doc.pages[0].width, greaterThan(doc.pages[0].height)); // paisagem automática
      expect(doc.pages[1].height, greaterThan(doc.pages[1].width));
      await doc.dispose();
      final fit = await imagesToPdf([wide], const ImagesToPdfOptions(pageSize: PageSizeOption.fit, margin: 0));
      final d2 = await PdfDocument.openData(fit);
      expect(d2.pages[0].width, closeTo(300, 1));
      expect(d2.pages[0].height, closeTo(150, 1));
      await d2.dispose();
      expect(await regionHasInk(fit, 0, 0.5, 0.5, 0.5, 0.5), isTrue);
    });
    test('recusa imagem corrompida', () async {
      expect(() => prepareImage(Uint8List.fromList([0x42, 0x4d, 1, 2, 3]), SniffedKind.bmp), pdfError(PdfErrorCode.invalidImage));
    });
    test('insere a assinatura na posição visual, inclusive em páginas giradas', () async {
      final sig = png(100, 50);
      for (final angle in [0, 90, 180, 270]) {
        final src = await rotatePages(makePdf(2, label: false), angle);
        final out = await stampImage(src, sig, const [SignaturePlacement(pageIndex: 1, nx: 0.05, ny: 0.05, nw: 0.3)]);
        expect(await regionHasInk(out, 1, 0.1, 0.07, 0.15, 0.09), isTrue, reason: 'assinatura no topo esquerdo, $angle°');
        expect(await regionHasInk(out, 1, 0.6, 0.85, 0.95, 0.95), isFalse, reason: '$angle°');
        expect(await regionHasInk(out, 0, 0.0, 0.0, 1.0, 1.0), isFalse, reason: 'página 1 intacta');
      }
    });
  });

  group('segurança e texto', () {
    test('protege com AES-256 e desbloqueia com a senha', () async {
      final locked = await protectPdf(makePdf(2), 'segredo123');
      expect(await needsPassword(locked), isTrue);
      expect(() => getPageCount(locked), pdfError(PdfErrorCode.encrypted));
      expect(() => unlockPdf(locked, 'errada'), pdfError(PdfErrorCode.wrongPassword));
      final open = await unlockPdf(locked, 'segredo123');
      expect(await needsPassword(open), isFalse);
      expect(await pageTexts(open), ['Pagina 1', 'Pagina 2']);
    });
    test('extrai texto por página', () async {
      final t = await extractText(makePdf(3));
      expect(t.pages, ['Pagina 1', 'Pagina 2', 'Pagina 3']);
      expect(t.chars, 21);
    });
    test('renderiza páginas em JPG e PNG no DPI pedido', () async {
      final files = await pdfToImages(makePdf(2, size: const Size(144, 72)), [1], dpi: 144, format: ImageFormat.png);
      final decoded = img.decodePng(files.single.bytes)!;
      expect(files.single.pageIndex, 1);
      expect([decoded.width, decoded.height], [288, 144]);
      final jpgs = await pdfToImages(makePdf(1), [0], dpi: 72);
      expect(jpgs.single.bytes.take(3), [0xff, 0xd8, 0xff]);
    });
  });
}
