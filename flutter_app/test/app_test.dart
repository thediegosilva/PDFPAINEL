import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';
import 'package:pdfpainel/app.dart';
import 'package:pdfpainel/core/tools.dart';
import 'package:pdfpainel/services/settings.dart';
import 'package:pdfpainel/ui/covers.dart';
import 'package:shared_preferences/shared_preferences.dart';

Future<AppSettings> _settings() async {
  SharedPreferences.setMockInitialValues({});
  return AppSettings.load();
}

void main() {
  testWidgets('home mostra o destaque e as fileiras; a busca filtra', (tester) async {
    for (final size in [const Size(1400, 1000), const Size(400, 860)]) {
      tester.view.physicalSize = size;
      tester.view.devicePixelRatio = 1;
      await tester.pumpWidget(const SizedBox());
      await tester.pumpWidget(PdfPainelApp(settings: await _settings()));
      await tester.pumpAndSettle();

      expect(find.text('Abrir'), findsOneWidget);
      expect(find.text('Mais usadas'), findsOneWidget);
      expect(tester.takeException(), isNull);

      GoRouter.of(tester.element(find.byType(Scaffold).first)).go('/buscar');
      await tester.pumpAndSettle();
      await tester.enterText(find.byType(TextField).first, 'senha');
      await tester.pumpAndSettle();
      final grid = find.byType(GridView);
      expect(find.descendant(of: grid, matching: find.text('Proteger PDF')), findsOneWidget);
      expect(find.descendant(of: grid, matching: find.text('Dividir PDF')), findsNothing);
      // celular: barra de navegação inferior
      expect(find.byType(NavigationBar), size.width < 840 ? findsOneWidget : findsNothing);
    }
    tester.view.reset();
  });

  testWidgets('todas as ferramentas abrem sem erro (desktop e celular)', (tester) async {
    for (final size in [const Size(1400, 1000), const Size(400, 860)]) {
      tester.view.physicalSize = size;
      tester.view.devicePixelRatio = 1;
      await tester.pumpWidget(const SizedBox());
      await tester.pumpWidget(PdfPainelApp(settings: await _settings()));
      await tester.pumpAndSettle();
      final ctx = tester.element(find.byType(Scaffold).first);
      for (final t in tools) {
        GoRouter.of(ctx).go('/${t.slug}');
        await tester.pumpAndSettle();
        expect(find.text(t.name), findsWidgets, reason: t.slug);
        if (t.slug == 'ler-qr-code') {
          expect(find.text('Abrir câmera'), findsOneWidget);
          expect(find.text('Ler de uma foto ou print'), findsOneWidget);
        } else if (t.isLocal) {
          expect(find.textContaining('Selecionar'), findsWidgets, reason: t.slug);
        } else {
          // Sem servidor configurado: explica e oferece a configuração.
          expect(find.text('Configurar servidor'), findsOneWidget, reason: t.slug);
        }
        expect(tester.takeException(), isNull, reason: t.slug);
      }
      for (final path in ['/buscar?cat=editar', '/mais', '/como-funciona', '/privacidade', '/termos', '/apoiar', '/status', '/nao-existe']) {
        GoRouter.of(ctx).go(path);
        await tester.pumpAndSettle();
        expect(tester.takeException(), isNull, reason: path);
      }
      expect(find.text('Página não encontrada'), findsOneWidget);
    }
    tester.view.reset();
  });

  testWidgets('alternar tema salva a preferência', (tester) async {
    tester.view.physicalSize = const Size(1400, 1000);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    final settings = await _settings();
    await tester.pumpWidget(PdfPainelApp(settings: settings));
    await tester.pumpAndSettle();
    expect(settings.themeMode, ThemeMode.dark);
    await tester.tap(find.byTooltip('Usar tema claro'));
    await tester.pumpAndSettle();
    expect(settings.themeMode, ThemeMode.light);
    expect((await SharedPreferences.getInstance()).getString('theme'), 'light');
  });

  testWidgets('capas aparecem no destaque e nas fileiras (celular e PC)', (tester) async {
    await Covers.load();
    // Toda ferramenta tem capa em assets/covers/<slug>.jpg.
    for (final t in tools) {
      expect(Covers.of(t), 'assets/covers/${t.slug}.jpg', reason: t.slug);
    }
    for (final size in [const Size(1400, 1000), const Size(400, 860)]) {
      tester.view.physicalSize = size;
      tester.view.devicePixelRatio = 1;
      await tester.pumpWidget(const SizedBox());
      await tester.pumpWidget(PdfPainelApp(settings: await _settings()));
      await tester.pumpAndSettle();
      final images = tester.widgetList<Image>(find.byType(Image)).map((i) => (i.image is ResizeImage ? (i.image as ResizeImage).imageProvider : i.image).toString()).join(' ');
      expect(images, contains('covers/ler-qr-code.jpg'));
      expect(tester.takeException(), isNull);
    }
    tester.view.reset();
    Covers.slugs = {};
  });

  test('normaliza o endereço do servidor', () {
    expect(normalizeServerUrl(' pdf.exemplo.com/ '), 'https://pdf.exemplo.com');
    expect(normalizeServerUrl('http://localhost:3000//'), 'http://localhost:3000');
    expect(normalizeServerUrl(''), '');
  });

  testWidgets('fim das páginas mostra direitos reservados e link do portfólio', (tester) async {
    for (final size in [const Size(1400, 1000), const Size(400, 860)]) {
      tester.view.physicalSize = size;
      tester.view.devicePixelRatio = 1;
      await tester.pumpWidget(const SizedBox());
      await tester.pumpWidget(PdfPainelApp(settings: await _settings()));
      await tester.pumpAndSettle();
      GoRouter.of(tester.element(find.byType(Scaffold).first)).go('/mais');
      await tester.pumpAndSettle();
      expect(find.textContaining('Todos os direitos reservados', findRichText: true), findsOneWidget);
      expect(find.textContaining('thediegosilva.github.io', findRichText: true), findsWidgets);
      expect(find.textContaining('MIT', findRichText: true), findsNothing);
    }
    tester.view.reset();
  });

  testWidgets('editar metadados alterna entre PDF e fotos', (tester) async {
    tester.view.physicalSize = const Size(400, 860);
    tester.view.devicePixelRatio = 1;
    await tester.pumpWidget(PdfPainelApp(settings: await _settings()));
    await tester.pumpAndSettle();
    GoRouter.of(tester.element(find.byType(Scaffold).first)).go('/editar-metadados');
    await tester.pumpAndSettle();
    expect(find.textContaining('Selecionar'), findsWidgets);
    await tester.tap(find.text('Fotos e imagens'));
    await tester.pumpAndSettle();
    expect(find.text('Selecionar fotos'), findsOneWidget);
    expect(tester.takeException(), isNull);
    tester.view.reset();
  });
}
