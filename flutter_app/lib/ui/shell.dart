import 'package:flutter/services.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';
import 'package:url_launcher/url_launcher.dart';

import '../core/pix.dart';
import '../core/tools.dart';
import 'app_scope.dart';
import 'layout.dart';
import 'theme.dart';
import 'widgets/cinematic_background.dart';
import 'widgets/common.dart';
import 'widgets/workspace.dart';

class Logo extends StatelessWidget {
  const Logo({super.key, this.color});
  final Color? color;

  @override
  Widget build(BuildContext context) => InkWell(
    borderRadius: BorderRadius.circular(10),
    onTap: () => context.go('/'),
    child: Padding(
      padding: const EdgeInsets.all(4),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          ClipRRect(
            borderRadius: BorderRadius.circular(8),
            child: Image.asset('assets/brand/logo.png', width: 30, height: 30),
          ),
          const SizedBox(width: 10),
          Text(
            'PDFPAINEL',
            style: TextStyle(fontWeight: FontWeight.w800, fontSize: 17, letterSpacing: 0.4, color: color),
          ),
        ],
      ),
    ),
  );
}

/// Estrutura comum: cabeçalho sobreposto (transparente no topo, sólido ao rolar),
/// navegação inferior no celular, rodapé e barra de ação.
class AppShell extends StatefulWidget {
  const AppShell({super.key, required this.child});
  final Widget child;

  @override
  State<AppShell> createState() => _AppShellState();
}

class _AppShellState extends State<AppShell> {
  final _slot = ValueNotifier<Widget?>(null);
  final _offset = ValueNotifier<double>(0);
  GoRouter? _router;
  String _path = '/';

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final r = GoRouter.of(context);
    if (r != _router) {
      _router?.routerDelegate.removeListener(_onRoute);
      _router = r..routerDelegate.addListener(_onRoute);
      _path = _current();
    }
  }

  String _current() => _router!.routerDelegate.currentConfiguration.uri.path;

  void _onRoute() {
    final p = _current();
    if (p != _path) {
      setState(() => _path = p);
      _offset.value = 0;
    }
  }

  @override
  void dispose() {
    _router?.routerDelegate.removeListener(_onRoute);
    _slot.dispose();
    _offset.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final mobile = usesBottomNav(context);
    final seg = _path.split('/').where((s) => s.isNotEmpty).firstOrNull;
    final tool = seg == null ? null : getTool(seg);
    final top = seg == null || seg == 'buscar' || seg == 'mais';
    final dark = Theme.of(context).brightness == Brightness.dark;
    // Para onde o "voltar" leva (botão do cabeçalho e voltar do Android).
    final backTo = top ? null : (tool == null && mobile ? '/mais' : '/');

    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: (dark ? SystemUiOverlayStyle.light : SystemUiOverlayStyle.dark).copyWith(
        statusBarColor: Colors.transparent,
      ),
      child: PopScope(
        canPop: _path == '/',
        onPopInvokedWithResult: (didPop, _) {
          if (!didPop) context.go(backTo ?? '/');
        },
        child: Scaffold(
          backgroundColor: c.bg,
          body: BottomActionSlot(
            slot: _slot,
            child: Column(
              children: [
                Expanded(
                  child: CinematicBackground(
                    child: Stack(
                      children: [
                        NotificationListener<ScrollNotification>(
                          onNotification: (n) {
                            if (n.depth == 0 && n.metrics.axis == Axis.vertical) _offset.value = n.metrics.pixels;
                            return false;
                          },
                          child: widget.child,
                        ),
                        Positioned(
                          left: 0,
                          right: 0,
                          top: 0,
                          child: _TopBar(offset: _offset, path: _path, tool: tool, mobile: mobile, backTo: backTo),
                        ),
                      ],
                    ),
                  ),
                ),
                ValueListenableBuilder<Widget?>(
                  valueListenable: _slot,
                  builder: (context, w, _) => w ?? const SizedBox.shrink(),
                ),
              ],
            ),
          ),
          bottomNavigationBar: mobile && tool == null ? _BottomNav(path: _path) : null,
        ),
      ),
    );
  }
}

String? _titleFor(String path) => switch (path) {
  '/como-funciona' => 'Como funciona',
  '/privacidade' => 'Privacidade',
  '/termos' => 'Termos de uso',
  '/apoiar' => 'Apoie o projeto',
  '/status' => 'Servidor e status',
  '/buscar' => 'Buscar',
  '/mais' => 'Mais',
  _ => null,
};

class _TopBar extends StatelessWidget {
  const _TopBar({
    required this.offset,
    required this.path,
    required this.tool,
    required this.mobile,
    required this.backTo,
  });
  final ValueNotifier<double> offset;
  final String path;
  final ToolDefinition? tool;
  final bool mobile;
  final String? backTo;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final edge = edgeInset(context);
    final top = MediaQuery.paddingOf(context).top;
    return ValueListenableBuilder<double>(
      valueListenable: offset,
      builder: (context, off, _) {
        final solid = (off / 90).clamp(0.0, 1.0);
        final fg = Color.lerp(Colors.white, c.text, solid)!;
        final title = tool?.name ?? _titleFor(path);
        final List<Widget> lead;
        if (mobile && backTo != null) {
          lead = [
            IconButton(
              tooltip: 'Voltar',
              color: fg,
              icon: const Icon(Icons.arrow_back),
              onPressed: () => context.go(backTo!),
            ),
            const SizedBox(width: 4),
            if (title != null)
              Expanded(
                child: Opacity(
                  opacity: tool == null ? 1 : solid,
                  child: Text(
                    title,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(color: fg, fontSize: 18, fontWeight: FontWeight.w700),
                  ),
                ),
              ),
          ];
        } else {
          lead = [
            Logo(color: fg),
            if (!mobile) ...[
              const SizedBox(width: 24),
              Expanded(
                child: SingleChildScrollView(
                  scrollDirection: Axis.horizontal,
                  child: Row(
                    children: [
                      for (final (label, to) in [
                        ('Início', '/'),
                        for (final cat in categories)
                          if (cat.id != CategoryId.otimizar) (cat.name, '/buscar?cat=${cat.id.name}'),
                        ('Como funciona', '/como-funciona'),
                      ])
                        _NavLink(label: label, to: to, color: fg, active: to == path),
                    ],
                  ),
                ),
              ),
            ] else
              const Spacer(),
          ];
        }
        return Container(
          height: topBarHeight + top,
          padding: EdgeInsets.only(top: top, left: mobile ? 8 : edge - 8, right: mobile ? 8 : edge - 8),
          decoration: BoxDecoration(
            color: c.bg.withValues(alpha: 0.97 * solid),
            gradient: solid >= 1
                ? null
                : LinearGradient(
                    begin: Alignment.topCenter,
                    end: Alignment.bottomCenter,
                    colors: [
                      Color.lerp(Colors.black.withValues(alpha: 0.55), c.bg, solid)!,
                      Color.lerp(Colors.black.withValues(alpha: 0), c.bg, solid)!,
                    ],
                  ),
            border: Border(
              bottom: BorderSide(color: c.border.withValues(alpha: solid)),
            ),
          ),
          child: IconTheme.merge(
            data: IconThemeData(color: fg),
            child: Row(
              children: [
                ...lead,
                if (!mobile) ...[
                  IconButton(
                    tooltip: 'Buscar',
                    color: fg,
                    icon: const Icon(Icons.search),
                    onPressed: () => context.go('/buscar'),
                  ),
                  TextButton.icon(
                    style: TextButton.styleFrom(foregroundColor: fg),
                    onPressed: () => context.go('/apoiar'),
                    icon: Icon(Icons.favorite, size: 16, color: c.category[CategoryId.seguranca]),
                    label: const Text('Apoiar'),
                  ),
                  IconButton(
                    tooltip: 'Servidor e status',
                    color: fg,
                    icon: const Icon(Icons.dns_outlined),
                    onPressed: () => context.go('/status'),
                  ),
                ],
                _ThemeButton(color: fg),
              ],
            ),
          ),
        );
      },
    );
  }
}

class _NavLink extends StatelessWidget {
  const _NavLink({required this.label, required this.to, required this.color, required this.active});
  final String label;
  final String to;
  final Color color;
  final bool active;

  @override
  Widget build(BuildContext context) => TextButton(
    style: TextButton.styleFrom(foregroundColor: color, padding: const EdgeInsets.symmetric(horizontal: 10)),
    onPressed: () => context.go(to),
    child: Text(
      label,
      style: TextStyle(
        fontWeight: active ? FontWeight.w700 : FontWeight.w400,
        color: active ? color : color.withValues(alpha: 0.8),
      ),
    ),
  );
}

class _BottomNav extends StatelessWidget {
  const _BottomNav({required this.path});
  final String path;

  static const _paths = ['/', '/buscar', '/mais'];

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final index = path == '/' ? 0 : (path == '/buscar' ? 1 : 2);
    return DecoratedBox(
      decoration: BoxDecoration(
        border: Border(top: BorderSide(color: c.border)),
      ),
      child: NavigationBar(
        height: 64,
        backgroundColor: c.bg.withValues(alpha: 0.92),
        surfaceTintColor: Colors.transparent,
        indicatorColor: c.brandSoft,
        selectedIndex: index,
        labelBehavior: NavigationDestinationLabelBehavior.alwaysShow,
        onDestinationSelected: (i) => context.go(_paths[i]),
        destinations: const [
          NavigationDestination(icon: Icon(Icons.home_outlined), selectedIcon: Icon(Icons.home), label: 'Início'),
          NavigationDestination(icon: Icon(Icons.search), selectedIcon: Icon(Icons.search), label: 'Buscar'),
          NavigationDestination(icon: Icon(Icons.menu), selectedIcon: Icon(Icons.menu_open), label: 'Mais'),
        ],
      ),
    );
  }
}

class _ThemeButton extends StatelessWidget {
  const _ThemeButton({this.color});
  final Color? color;

  @override
  Widget build(BuildContext context) {
    final settings = AppScope.settingsOf(context);
    final dark = Theme.of(context).brightness == Brightness.dark;
    return IconButton(
      tooltip: dark ? 'Usar tema claro' : 'Usar tema escuro',
      color: color,
      icon: Icon(dark ? Icons.light_mode_outlined : Icons.dark_mode_outlined),
      onPressed: () => settings.setThemeMode(dark ? ThemeMode.light : ThemeMode.dark),
    );
  }
}

/// Página rolável com o rodapé no fim (cada rota tem a sua rolagem).
class ScrollPage extends StatefulWidget {
  const ScrollPage({super.key, required this.child, this.fullBleed = false});
  final Widget child;

  /// Conteúdo começa sob o cabeçalho transparente (banner/arte).
  final bool fullBleed;

  @override
  State<ScrollPage> createState() => _ScrollPageState();
}

class _ScrollPageState extends State<ScrollPage> {
  final _scroll = ScrollController();

  @override
  void dispose() {
    _scroll.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => Material(
    type: MaterialType.transparency,
    child: Scrollbar(
      controller: _scroll,
      child: SingleChildScrollView(
        controller: _scroll,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            SizedBox(height: widget.fullBleed ? 0 : headerExtent(context)),
            widget.child,
            if (usesBottomNav(context))
              const Padding(padding: EdgeInsets.fromLTRB(16, 40, 16, 28), child: AuthorCredit(centered: true))
            else
              const _Footer(),
          ],
        ),
      ),
    ),
  );
}

Future<void> openUrl(String url) => launchUrl(Uri.parse(url), mode: LaunchMode.externalApplication);

class _Footer extends StatelessWidget {
  const _Footer();

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    Widget link(String label, VoidCallback onTap) => InkWell(
      onTap: onTap,
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 4),
        child: Text(label, style: TextStyle(color: c.muted, fontSize: 13.5)),
      ),
    );
    Widget column(String title, List<Widget> children) => SizedBox(
      width: 180,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(title, style: const TextStyle(fontWeight: FontWeight.w600, fontSize: 13.5)),
          const SizedBox(height: 8),
          ...children,
        ],
      ),
    );
    return Container(
      margin: const EdgeInsets.only(top: 64),
      decoration: BoxDecoration(
        color: c.surface.withValues(alpha: 0.72),
        border: Border(top: BorderSide(color: c.border)),
      ),
      padding: const EdgeInsets.symmetric(vertical: 40),
      child: Constrained(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Wrap(
              spacing: 32,
              runSpacing: 28,
              children: [
                SizedBox(
                  width: 280,
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const Logo(),
                      const SizedBox(height: 10),
                      const MutedText(
                        'Ferramentas de PDF rápidas e privadas. A maioria roda direto no seu dispositivo — seus arquivos não saem dele.',
                        size: 13.5,
                      ),
                      const SizedBox(height: 10),
                      Row(
                        children: [
                          for (final (icon, url, label) in [
                            (Icons.code, Author.github, 'GitHub'),
                            (Icons.work_outline, Author.linkedin, 'LinkedIn'),
                            (Icons.camera_alt_outlined, Author.instagram, 'Instagram'),
                            (Icons.public, Author.portfolio, 'Portfólio'),
                          ])
                            IconButton(
                              tooltip: label,
                              icon: Icon(icon, size: 20),
                              color: c.muted,
                              onPressed: () => openUrl(url),
                            ),
                        ],
                      ),
                    ],
                  ),
                ),
                for (final cat in categories)
                  column(cat.name, [
                    for (final t in tools.where((t) => t.category == cat.id))
                      link(t.name, () => context.go('/${t.slug}')),
                  ]),
                column('PDFPAINEL', [
                  link('Como funciona', () => context.go('/como-funciona')),
                  link('Privacidade', () => context.go('/privacidade')),
                  link('Termos de uso', () => context.go('/termos')),
                  link('Servidor e status', () => context.go('/status')),
                  link('Apoie o projeto', () => context.go('/apoiar')),
                ]),
              ],
            ),
            const SizedBox(height: 28),
            Divider(color: c.border),
            const SizedBox(height: 12),
            const AuthorCredit(),
          ],
        ),
      ),
    );
  }
}

/// Direitos autorais + link para o portfólio do autor (fim de toda página).
class AuthorCredit extends StatelessWidget {
  const AuthorCredit({super.key, this.centered = false});
  final bool centered;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final align = centered ? TextAlign.center : TextAlign.start;
    return Column(
      crossAxisAlignment: centered ? CrossAxisAlignment.center : CrossAxisAlignment.start,
      children: [
        MutedText('© ${Author.copyrightYear} ${Author.name}. Todos os direitos reservados.', size: 12.5, align: align),
        const SizedBox(height: 6),
        Semantics(
          link: true,
          label: 'Abrir o portfólio de ${Author.name}',
          child: InkWell(
            borderRadius: BorderRadius.circular(8),
            onTap: () => openUrl(Author.portfolio),
            child: Padding(
              padding: const EdgeInsets.symmetric(vertical: 6, horizontal: 2),
              child: Text.rich(
                TextSpan(
                  children: [
                    TextSpan(
                      text: 'Criado por ${Author.name} · ',
                      style: TextStyle(color: c.muted),
                    ),
                    TextSpan(
                      text: 'conheça meu portfólio',
                      style: TextStyle(color: c.brand, fontWeight: FontWeight.w600),
                    ),
                    TextSpan(
                      text: '  ${Uri.parse(Author.portfolio).host} ↗',
                      style: TextStyle(color: c.subtle),
                    ),
                  ],
                ),
                textAlign: align,
                style: const TextStyle(fontSize: 13, height: 1.4),
              ),
            ),
          ),
        ),
      ],
    );
  }
}
