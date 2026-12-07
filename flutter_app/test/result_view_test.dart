import 'dart:typed_data';

import 'package:flutter/foundation.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:pdfpainel/core/tools.dart';
import 'package:pdfpainel/services/file_io.dart';
import 'package:pdfpainel/ui/theme.dart';
import 'package:pdfpainel/ui/widgets/result_view.dart';

Widget _wrap(List<OutputFile> files) => MaterialApp(
      theme: buildTheme(Brightness.dark),
      home: Scaffold(
        body: SingleChildScrollView(
          child: ResultView(tool: getTool('pdf-para-jpg')!, files: files, onRestart: () {}),
        ),
      ),
    );

void main() {
  final jpgs = [OutputFile('0000.jpg', Uint8List(10)), OutputFile('0001.jpg', Uint8List(10))];

  testWidgets('no Android, imagens oferecem salvar na galeria', (tester) async {
    debugDefaultTargetPlatformOverride = TargetPlatform.android;
    await tester.pumpWidget(_wrap(jpgs));
    expect(find.text('Salvar 2 imagens na galeria'), findsOneWidget);
    expect(find.text('Salvar tudo (.zip)'), findsOneWidget);
    expect(find.byTooltip('Salvar 0000.jpg na galeria'), findsOneWidget);
    debugDefaultTargetPlatformOverride = null;
  });

  testWidgets('PDF no Android não mostra galeria', (tester) async {
    debugDefaultTargetPlatformOverride = TargetPlatform.android;
    await tester.pumpWidget(_wrap([OutputFile('a.pdf', Uint8List(10))]));
    expect(find.textContaining('galeria'), findsNothing);
    expect(find.text('Salvar arquivo'), findsOneWidget);
    debugDefaultTargetPlatformOverride = null;
  });

  testWidgets('no computador continua só arquivo/ZIP', (tester) async {
    debugDefaultTargetPlatformOverride = TargetPlatform.linux;
    await tester.pumpWidget(_wrap(jpgs));
    expect(find.textContaining('galeria'), findsNothing);
    debugDefaultTargetPlatformOverride = null;
  });
}
