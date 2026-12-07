import 'dart:io';
import 'dart:typed_data';
import 'dart:ui';

import 'package:pdfrx_engine/pdfrx_engine.dart';
import 'package:syncfusion_flutter_pdf/pdf.dart' as sf;

Future<void> initPdfium() =>
    pdfrxInitialize(tmpPath: '${Directory.systemTemp.path}/pdfpainel-test-pdfrx');

/// PDF com [n] páginas (400×600 pt) e o texto "Página N" em cada uma.
Uint8List makePdf(int n, {Size size = const Size(400, 600), bool label = true}) {
  final d = sf.PdfDocument();
  d.pageSettings
    ..margins.all = 0
    ..orientation = size.width > size.height ? sf.PdfPageOrientation.landscape : sf.PdfPageOrientation.portrait
    ..size = size;
  for (var i = 0; i < n; i++) {
    final page = d.pages.add();
    if (!label) continue;
    page.graphics.drawString(
          'Pagina ${i + 1}',
          sf.PdfStandardFont(sf.PdfFontFamily.helvetica, 20),
          bounds: const Rect.fromLTWH(40, 40, 300, 40),
        );
  }
  final out = Uint8List.fromList(d.saveSync());
  d.dispose();
  return out;
}

Future<List<String>> pageTexts(Uint8List bytes) async {
  final doc = await PdfDocument.openData(bytes);
  try {
    return [for (final p in doc.pages) ((await p.loadText())?.fullText ?? '').trim()];
  } finally {
    await doc.dispose();
  }
}

Future<List<PdfPageRotation>> rotations(Uint8List bytes) async {
  final doc = await PdfDocument.openData(bytes);
  try {
    return [for (final p in doc.pages) p.rotation];
  } finally {
    await doc.dispose();
  }
}

/// Renderiza a página a 72 DPI e devolve uma função que diz se o pixel visual (x, y) não é branco.
Future<bool Function(double fx, double fy)> inkAt(Uint8List bytes, int pageIndex) async {
  final doc = await PdfDocument.openData(bytes);
  final p = doc.pages[pageIndex];
  final img = (await p.render(fullWidth: p.width, fullHeight: p.height, backgroundColor: 0xffffffff))!;
  final w = img.width, h = img.height, px = Uint8List.fromList(img.pixels);
  img.dispose();
  await doc.dispose();
  return (fx, fy) {
    final x = (fx * w).clamp(0, w - 1).toInt(), y = (fy * h).clamp(0, h - 1).toInt();
    final i = (y * w + x) * 4;
    return px[i] < 200 || px[i + 1] < 200 || px[i + 2] < 200;
  };
}

/// Procura tinta em uma região normalizada (x0,y0)-(x1,y1) da página visual.
Future<bool> regionHasInk(Uint8List bytes, int page, double x0, double y0, double x1, double y1) async {
  final ink = await inkAt(bytes, page);
  for (var y = y0; y <= y1; y += 0.005) {
    for (var x = x0; x <= x1; x += 0.005) {
      if (ink(x, y)) return true;
    }
  }
  return false;
}
