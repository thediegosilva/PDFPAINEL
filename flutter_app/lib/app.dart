import 'package:flutter/gestures.dart' show PointerDeviceKind;
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import 'core/tools.dart';
import 'services/settings.dart';
import 'ui/app_scope.dart';
import 'ui/pages/content_pages.dart';
import 'ui/pages/home_page.dart';
import 'ui/pages/more_page.dart';
import 'ui/pages/search_page.dart';
import 'ui/pages/tool_page.dart';
import 'ui/shell.dart';
import 'ui/theme.dart';

GoRouter buildRouter() => GoRouter(
      routes: [
        ShellRoute(
          builder: (context, state, child) => AppShell(child: child),
          routes: [
            GoRoute(path: '/', builder: (_, _) => const ScrollPage(fullBleed: true, child: HomePage())),
            GoRoute(
              path: '/buscar',
              builder: (_, state) {
                final cat = CategoryId.values.asNameMap()[state.uri.queryParameters['cat']];
                return ScrollPage(child: SearchPage(key: ValueKey(cat), initialCategory: cat));
              },
            ),
            GoRoute(path: '/mais', builder: (_, _) => const ScrollPage(child: MorePage())),
            GoRoute(path: '/como-funciona', builder: (_, _) => const ScrollPage(child: HowItWorksPage())),
            GoRoute(path: '/privacidade', builder: (_, _) => const ScrollPage(child: PrivacyPage())),
            GoRoute(path: '/termos', builder: (_, _) => const ScrollPage(child: TermsPage())),
            GoRoute(path: '/apoiar', builder: (_, _) => const ScrollPage(child: SupportPage())),
            GoRoute(path: '/status', builder: (_, _) => const ScrollPage(child: StatusPage())),
            GoRoute(
              path: '/:slug',
              builder: (_, state) {
                final tool = getTool(state.pathParameters['slug']!);
                return tool == null
                    ? const ScrollPage(child: NotFoundPage())
                    : ScrollPage(key: ValueKey(tool.slug), fullBleed: true, child: ToolPage(tool: tool));
              },
            ),
          ],
        ),
      ],
      errorBuilder: (context, state) => const AppShell(child: ScrollPage(child: NotFoundPage())),
    );

class PdfPainelApp extends StatefulWidget {
  const PdfPainelApp({super.key, required this.settings});
  final AppSettings settings;

  @override
  State<PdfPainelApp> createState() => _PdfPainelAppState();
}

class _PdfPainelAppState extends State<PdfPainelApp> {
  late final _router = buildRouter();

  @override
  Widget build(BuildContext context) => AppScope(
        settings: widget.settings,
        child: ListenableBuilder(
          listenable: widget.settings,
          builder: (context, _) => MaterialApp.router(
            title: 'PDFPAINEL',
            debugShowCheckedModeBanner: false,
            routerConfig: _router,
            theme: buildTheme(Brightness.light),
            darkTheme: buildTheme(Brightness.dark),
            themeMode: widget.settings.themeMode,
            locale: const Locale('pt', 'BR'),
            supportedLocales: const [Locale('pt', 'BR')],
            localizationsDelegates: GlobalMaterialLocalizations.delegates,
            scrollBehavior: const MaterialScrollBehavior().copyWith(
              dragDevices: {...PointerDeviceKind.values}, // arrastar para rolar também com mouse
            ),
          ),
        ),
      );
}
