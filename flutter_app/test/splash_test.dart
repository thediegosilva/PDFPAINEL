import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:pdfpainel/ui/splash.dart';

void main() {
  testWidgets('abertura roda as etapas e termina sozinha', (tester) async {
    final ran = <String>[];
    var finished = false;
    await tester.pumpWidget(MaterialApp(
      home: IntroSplash(
        steps: [
          LoadStep('Um', () async => ran.add('um')),
          LoadStep('Dois', () async => throw StateError('etapa opcional falhou')),
          LoadStep('Três', () async => ran.add('tres')),
        ],
        onFinished: () => finished = true,
      ),
    ));
    await tester.pump(const Duration(seconds: 1));
    expect(ran, ['um', 'tres']);
    expect(finished, isFalse);
    await tester.pump(const Duration(seconds: 3));
    await tester.pump(const Duration(seconds: 2));
    expect(finished, isTrue);
  });
}
