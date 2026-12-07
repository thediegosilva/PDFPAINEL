import 'dart:async';
import 'dart:math' as math;

import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/tools.dart';
import '../../services/api_client.dart';
import '../app_scope.dart';
import '../covers.dart';
import '../layout.dart';
import '../theme.dart';
import '../widgets/common.dart';
import '../widgets/poster.dart';

const _featured = ['ler-qr-code', 'juntar-pdf', 'jpg-para-pdf', 'pdf-para-jpg', 'assinar-pdf', 'comprimir-pdf'];
const _popular = [
  'pdf-para-jpg',
  'ler-qr-code',
  'ler-pdf',
  'jpg-para-pdf',
  'juntar-pdf',
  'assinar-pdf',
  'comprimir-pdf',
  'dividir-pdf',
  'girar-pdf',
];

/// Slugs das ferramentas de servidor que estão indisponíveis agora.
class UnavailableBuilder extends StatefulWidget {
  const UnavailableBuilder({super.key, required this.builder});
  final Widget Function(BuildContext context, Set<String> unavailable) builder;

  @override
  State<UnavailableBuilder> createState() => _UnavailableBuilderState();
}

class _UnavailableBuilderState extends State<UnavailableBuilder> {
  Future<Health>? _health;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _health = AppScope.settingsOf(context).hasServer ? AppScope.apiOf(context).health() : null;
  }

  @override
  Widget build(BuildContext context) => FutureBuilder<Health>(
    future: _health,
    builder: (context, snap) {
      final h = snap.data;
      final out = <String>{};
      for (final t in tools.where((t) => !t.isLocal)) {
        final down =
            _health == null ||
            snap.hasError ||
            (h != null && !(t.capability == ServerCapability.ghostscript ? h.ghostscript : h.libreoffice));
        if (down) out.add(t.slug);
      }
      return widget.builder(context, out);
    },
  );
}

class HomePage extends StatelessWidget {
  const HomePage({super.key});

  @override
  Widget build(BuildContext context) => UnavailableBuilder(
    builder: (context, unavailable) {
      final rows = <(String, List<ToolDefinition>)>[
        ('Mais usadas', [for (final s in _popular) getTool(s)!]),
        ('Sem upload: 100% no seu aparelho', tools.where((t) => t.isLocal).toList()),
        for (final cat in categories)
          if (cat.id != CategoryId.otimizar) (cat.name, tools.where((t) => t.category == cat.id).toList()),
      ];
      return Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Billboard(tools: [for (final s in _featured) getTool(s)!]),
          for (final (title, list) in rows) ...[
            PosterRow(title: title, tools: list, unavailable: unavailable),
            SizedBox(height: sizeClassOf(context) == SizeClass.compact ? 14 : 22),
          ],
          const _PrivacyStrip(),
        ],
      );
    },
  );
}

/// Banner principal com destaque rotativo.
class Billboard extends StatefulWidget {
  const Billboard({super.key, required this.tools});
  final List<ToolDefinition> tools;

  @override
  State<Billboard> createState() => _BillboardState();
}

class _BillboardState extends State<Billboard> {
  int _i = 0;
  Timer? _timer;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _restart();
  }

  void _restart() {
    _timer?.cancel();
    if (MediaQuery.disableAnimationsOf(context)) return;
    _timer = Timer.periodic(const Duration(seconds: 8), (_) => _go(1, restart: false));
  }

  void _go(int delta, {bool restart = true}) {
    setState(() => _i = (_i + delta) % widget.tools.length);
    if (restart) _restart();
  }

  @override
  void dispose() {
    _timer?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final size = MediaQuery.sizeOf(context);
    final compact = sizeClassOf(context) == SizeClass.compact;
    final edge = edgeInset(context);
    // Celular: barra do topo + pôster 2:3 inteiro + faixa dos botões.
    final header = headerExtent(context);
    final posterH = size.width * 1.5;
    final h = compact ? math.min(header + posterH + 84, size.height * 0.92) : (size.height * 0.8).clamp(480.0, 820.0);
    final t = widget.tools[_i];
    final cover = Covers.of(t);
    final compactCover = compact && cover != null;
    final bg = context.colors.bg;

    final dots = Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        for (var k = 0; k < widget.tools.length; k++)
          GestureDetector(
            onTap: () => _go(k - _i),
            child: AnimatedContainer(
              duration: const Duration(milliseconds: 300),
              margin: const EdgeInsets.symmetric(horizontal: 3),
              width: k == _i ? 22 : 8,
              height: 4,
              decoration: BoxDecoration(
                color: Colors.white.withValues(alpha: k == _i ? 0.95 : 0.4),
                borderRadius: BorderRadius.circular(2),
              ),
            ),
          ),
      ],
    );

    return GestureDetector(
      onHorizontalDragEnd: (d) {
        final v = d.primaryVelocity ?? 0;
        if (v.abs() > 200) _go(v < 0 ? 1 : -1);
      },
      child: SizedBox(
        height: h,
        child: Stack(
          fit: StackFit.expand,
          children: [
            // A arte precisa ocupar o banner inteiro: o layout padrão do
            // AnimatedSwitcher passa restrições soltas e a arte encolhia.
            AnimatedSwitcher(
              duration: const Duration(milliseconds: 700),
              layoutBuilder: (current, previous) => Stack(fit: StackFit.expand, children: [...previous, ?current]),
              child: SizedBox.expand(
                key: ValueKey(t.slug),
                child: _BillboardArt(tool: t, compact: compact),
              ),
            ),
            // Escurece a área do texto (legível também no tema claro).
            if (compactCover)
              Positioned(
                left: 0,
                right: 0,
                top: math.min(header + posterH, h) - 44,
                bottom: 0,
                child: DecoratedBox(
                  decoration: BoxDecoration(
                    gradient: LinearGradient(
                      begin: Alignment.topCenter,
                      end: Alignment.bottomCenter,
                      colors: [bg.withValues(alpha: 0), bg],
                    ),
                  ),
                ),
              )
            else
              DecoratedBox(
                decoration: BoxDecoration(
                  gradient: compact
                      ? const LinearGradient(
                          begin: Alignment.topCenter,
                          end: Alignment.bottomCenter,
                          colors: [Color(0x66000000), Color(0x00000000), Color(0x00000000), Color(0xB3000000)],
                          stops: [0, 0.22, 0.4, 0.88],
                        )
                      : const LinearGradient(
                          colors: [Color(0xCC000000), Color(0x66000000), Color(0x00000000)],
                          stops: [0, 0.4, 0.7],
                        ),
                ),
              ),
            if (!compact)
              const DecoratedBox(
                decoration: BoxDecoration(
                  gradient: LinearGradient(
                    begin: Alignment.topCenter,
                    end: Alignment.bottomCenter,
                    colors: [Color(0x80000000), Color(0x00000000)],
                    stops: [0, 0.25],
                  ),
                ),
              ),
            // Fusão com o fundo da página (degradê simples, só na faixa de baixo:
            // degradês com "stops" saíam errados no Impeller do Linux).
            Positioned(
              left: 0,
              right: 0,
              bottom: 0,
              height: h * 0.12,
              child: DecoratedBox(
                decoration: BoxDecoration(
                  gradient: LinearGradient(
                    begin: Alignment.topCenter,
                    end: Alignment.bottomCenter,
                    colors: [bg.withValues(alpha: 0), bg],
                  ),
                ),
              ),
            ),
            Positioned(
              left: edge,
              right: edge,
              bottom: compact ? 26 : h * 0.2,
              child: AnimatedSwitcher(
                duration: const Duration(milliseconds: 400),
                layoutBuilder: (current, previous) => Stack(
                  alignment: compact ? Alignment.bottomCenter : Alignment.bottomLeft,
                  children: [...previous, ?current],
                ),
                child: KeyedSubtree(
                  key: ValueKey(t.slug),
                  child: _BillboardInfo(tool: t, compact: compact, wide: size.width, titleInArt: compactCover),
                ),
              ),
            ),
            // PC: pontinhos à esquerda, abaixo dos botões (à direita fica o pôster).
            if (compact)
              Positioned(left: 0, right: 0, bottom: 8, child: Center(child: dots))
            else
              Positioned(left: edge - 3, bottom: h * 0.2 - 30, child: dots),
          ],
        ),
      ),
    );
  }
}

class _BillboardArt extends StatelessWidget {
  const _BillboardArt({required this.tool, required this.compact});
  final ToolDefinition tool;
  final bool compact;

  @override
  Widget build(BuildContext context) {
    final medium = sizeClassOf(context) == SizeClass.medium;
    final cover = Covers.of(tool);
    if (cover != null) return _coverArt(context, cover, medium);
    final base = context.colors.category[tool.category]!;
    return LayoutBuilder(
      builder: (context, box) {
        final h = box.maxHeight;
        return DecoratedBox(
          decoration: BoxDecoration(
            gradient: RadialGradient(
              center: compact ? const Alignment(0, -0.35) : const Alignment(0.55, -0.1),
              radius: compact ? 1.0 : 0.95,
              colors: [
                Color.lerp(base, Colors.white, 0.08)!,
                Color.lerp(base, Colors.black, 0.6)!,
                Color.lerp(base, Colors.black, 0.85)!,
              ],
              stops: const [0, 0.55, 1],
            ),
          ),
          child: Stack(
            fit: StackFit.expand,
            children: [
              CustomPaint(painter: DotsPainter()),
              Align(
                alignment: compact
                    ? const Alignment(0, -0.42)
                    : medium
                    ? const Alignment(0.8, -0.5)
                    : const Alignment(0.6, -0.05),
                child: Transform.rotate(
                  angle: -0.12,
                  child: Icon(
                    toolIcons[tool.icon],
                    size: compact ? h * 0.36 : (medium ? h * 0.4 : h * 0.6),
                    color: Colors.white.withValues(alpha: 0.92),
                    shadows: const [Shadow(color: Color(0x80000000), blurRadius: 40, offset: Offset(0, 16))],
                  ),
                ),
              ),
            ],
          ),
        );
      },
    );
  }
}

extension on _BillboardArt {
  Widget _coverArt(BuildContext context, String cover, bool medium) {
    if (compact) {
      // Pôster inteiro no topo; abaixo, a faixa dos botões.
      final w = MediaQuery.sizeOf(context).width;
      return ColoredBox(
        color: context.colors.bg,
        child: Stack(
          children: [
            // Começa abaixo da barra do topo para o logo não cobrir a capa.
            Positioned(
              left: 0,
              right: 0,
              top: headerExtent(context),
              height: w * 1.5,
              child: Image.asset(cover, fit: BoxFit.cover, alignment: Alignment.topCenter, cacheWidth: 1080),
            ),
          ],
        ),
      );
    }
    // PC/tablet: a cena da capa, nítida, ocupando o lado direito e se
    // fundindo ao preto à esquerda (onde fica o texto).
    return LayoutBuilder(
      builder: (context, box) {
        final artW = box.maxWidth * (medium ? 0.78 : 0.64);
        return ColoredBox(
          color: Colors.black,
          child: Stack(
            fit: StackFit.expand,
            children: [
              Positioned(
                right: 0,
                top: 0,
                bottom: 0,
                width: artW,
                child: Image.asset(
                  cover,
                  fit: BoxFit.cover,
                  alignment: const Alignment(0, -0.22),
                  filterQuality: FilterQuality.medium,
                ),
              ),
              Positioned(
                right: artW * 0.62,
                top: 0,
                bottom: 0,
                width: artW * 0.38,
                child: const DecoratedBox(
                  decoration: BoxDecoration(gradient: LinearGradient(colors: [Colors.black, Color(0x00000000)])),
                ),
              ),
            ],
          ),
        );
      },
    );
  }
}

class _BillboardInfo extends StatelessWidget {
  const _BillboardInfo({required this.tool, required this.compact, required this.wide, this.titleInArt = false});
  final ToolDefinition tool;
  final bool compact;
  final double wide;

  /// A capa já mostra o nome: exibe só os botões.
  final bool titleInArt;

  @override
  Widget build(BuildContext context) {
    final align = compact ? CrossAxisAlignment.center : CrossAxisAlignment.start;
    final titleSize = compact ? 40.0 : (wide * 0.045).clamp(44.0, 76.0);
    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: align,
      children: [
        if (!titleInArt) ...[
          Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              ClipRRect(
                borderRadius: BorderRadius.circular(4),
                child: Image.asset('assets/brand/logo.png', width: 18, height: 18),
              ),
              const SizedBox(width: 8),
              const Text(
                'FERRAMENTA',
                style: TextStyle(color: Colors.white70, fontSize: 12, fontWeight: FontWeight.w600, letterSpacing: 3),
              ),
            ],
          ),
          const SizedBox(height: 8),
          Text(
            tool.name,
            textAlign: compact ? TextAlign.center : TextAlign.start,
            style: TextStyle(
              color: Colors.white,
              fontSize: titleSize,
              fontWeight: FontWeight.w900,
              height: 1.0,
              letterSpacing: -1,
              shadows: const [Shadow(color: Color(0x99000000), blurRadius: 18, offset: Offset(0, 3))],
            ),
          ),
          const SizedBox(height: 10),
          MetaLine(tool: tool, onDark: true, center: compact),
        ],
        if (!compact) ...[
          const SizedBox(height: 12),
          ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 500),
            child: Text(
              tool.description,
              maxLines: 3,
              overflow: TextOverflow.ellipsis,
              style: const TextStyle(
                color: Color(0xE6FFFFFF),
                fontSize: 16.5,
                height: 1.45,
                shadows: [Shadow(color: Color(0x99000000), blurRadius: 10)],
              ),
            ),
          ),
        ],
        if (!titleInArt) const SizedBox(height: 18),
        Builder(
          builder: (context) {
            final open = FilledButton.icon(
              style: FilledButton.styleFrom(
                backgroundColor: Colors.white,
                foregroundColor: Colors.black,
                padding: EdgeInsets.symmetric(horizontal: compact ? 12 : 28, vertical: compact ? 12 : 16),
                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(6)),
              ),
              onPressed: () => openTool(context, tool),
              icon: const Icon(Icons.play_arrow_rounded, size: 30),
              label: const Text('Abrir', style: TextStyle(fontSize: 17, fontWeight: FontWeight.w700)),
            );
            final info = FilledButton.icon(
              style: FilledButton.styleFrom(
                backgroundColor: const Color(0x66808080),
                foregroundColor: Colors.white,
                padding: EdgeInsets.symmetric(horizontal: compact ? 12 : 24, vertical: compact ? 12 : 16),
                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(6)),
              ),
              onPressed: () => showToolDetails(context, tool),
              icon: const Icon(Icons.info_outline, size: 24),
              label: Text(
                compact ? 'Detalhes' : 'Mais informações',
                style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w600),
              ),
            );
            // Celular: dois botões de mesma largura ocupando a linha.
            return compact
                ? ConstrainedBox(
                    constraints: const BoxConstraints(maxWidth: 420),
                    child: Row(
                      children: [
                        Expanded(child: open),
                        const SizedBox(width: 10),
                        Expanded(child: info),
                      ],
                    ),
                  )
                : Row(mainAxisSize: MainAxisSize.min, children: [open, const SizedBox(width: 10), info]);
          },
        ),
      ],
    );
  }
}

class _PrivacyStrip extends StatelessWidget {
  const _PrivacyStrip();

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final edge = edgeInset(context);
    return Padding(
      padding: EdgeInsets.fromLTRB(edge, 18, edge, 24),
      child: Material(
        color: c.surface,
        borderRadius: BorderRadius.circular(14),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: () => context.go('/como-funciona'),
          child: Padding(
            padding: const EdgeInsets.all(18),
            child: Row(
              children: [
                Container(
                  width: 46,
                  height: 46,
                  decoration: BoxDecoration(color: c.brandSoft, borderRadius: BorderRadius.circular(12)),
                  child: Icon(Icons.verified_user_outlined, color: c.brand),
                ),
                const SizedBox(width: 14),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        '$localToolCount de ${tools.length} ferramentas rodam no seu aparelho',
                        style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 15.5),
                      ),
                      const SizedBox(height: 2),
                      Text(
                        'Sem cadastro, sem marca d’água e sem enviar seus arquivos. Veja como funciona.',
                        style: TextStyle(color: c.muted, fontSize: 13.5),
                      ),
                    ],
                  ),
                ),
                Icon(Icons.chevron_right, color: c.subtle),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
