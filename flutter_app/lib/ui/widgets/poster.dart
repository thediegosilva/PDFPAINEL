import 'dart:math' as math;

import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/tools.dart';
import '../covers.dart';
import '../layout.dart';
import '../theme.dart';
import 'common.dart';

void openTool(BuildContext context, ToolDefinition t) => context.go('/${t.slug}');

const _textShadow = [Shadow(color: Color(0x99000000), blurRadius: 12, offset: Offset(0, 2))];

/// Arte da ferramenta: degradê da cor da categoria, brilho e o ícone gigante.
class ToolArt extends StatelessWidget {
  const ToolArt({super.key, required this.tool, this.child, this.dots = false});
  final ToolDefinition tool;
  final Widget? child;
  final bool dots;

  @override
  Widget build(BuildContext context) {
    final cover = Covers.of(tool);
    if (cover != null) {
      // Faixa larga da capa: mostra a cena (o título do pôster fica de fora).
      return Stack(fit: StackFit.expand, children: [
        Image.asset(cover, fit: BoxFit.cover, alignment: const Alignment(0, -0.3), cacheWidth: 1080),
        const ColoredBox(color: Color(0x59000000)),
        if (child != null) child!,
      ]);
    }
    final base = context.colors.category[tool.category]!;
    final deep = Color.lerp(base, Colors.black, 0.55)!;
    return LayoutBuilder(builder: (context, box) {
      final s = math.min(box.maxWidth, box.maxHeight);
      return DecoratedBox(
        decoration: BoxDecoration(
          gradient: LinearGradient(
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
            colors: [Color.lerp(base, Colors.white, 0.1)!, deep],
          ),
        ),
        child: SizedBox.expand(
          child: Stack(clipBehavior: Clip.hardEdge, children: [
            if (dots) Positioned.fill(child: CustomPaint(painter: DotsPainter())),
            Positioned(
              left: -s * 0.35,
              top: -s * 0.45,
              child: Container(
                width: s * 1.2,
                height: s * 1.2,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  gradient: RadialGradient(colors: [Colors.white.withValues(alpha: 0.2), Colors.white.withValues(alpha: 0)]),
                ),
              ),
            ),
            Positioned(
              right: -s * 0.22,
              bottom: -s * 0.18,
              child: Transform.rotate(
                angle: -0.22,
                child: Icon(toolIcons[tool.icon], size: s * 0.95, color: Colors.white.withValues(alpha: 0.16)),
              ),
            ),
            if (child != null) Positioned.fill(child: child!),
          ]),
        ),
      );
    });
  }
}

/// Textura de pontos usada no banner.
class DotsPainter extends CustomPainter {
  @override
  void paint(Canvas canvas, Size size) {
    final p = Paint()..color = Colors.white.withValues(alpha: 0.07);
    const gap = 22.0;
    for (var y = gap / 2; y < size.height; y += gap) {
      for (var x = gap / 2; x < size.width; x += gap) {
        canvas.drawCircle(Offset(x, y), 1.2, p);
      }
    }
  }

  @override
  bool shouldRepaint(DotsPainter old) => false;
}

/// Capa da ferramenta (retrato no celular, paisagem em telas largas).
class ToolPoster extends StatefulWidget {
  const ToolPoster({super.key, required this.tool, required this.landscape, this.width, this.unavailable = false});
  final ToolDefinition tool;
  final bool landscape;

  /// Nulo = ocupa a largura disponível.
  final double? width;
  final bool unavailable;

  @override
  State<ToolPoster> createState() => _ToolPosterState();
}

class _ToolPosterState extends State<ToolPoster> {
  bool _hover = false;

  @override
  Widget build(BuildContext context) {
    final t = widget.tool;
    final land = widget.landscape;
    final radius = BorderRadius.circular(land ? 10 : 8);
    final card = AspectRatio(
      aspectRatio: land ? 16 / 9 : 2 / 3,
      child: Material(
        borderRadius: radius,
        clipBehavior: Clip.antiAlias,
        elevation: _hover ? 10 : 2,
        shadowColor: Colors.black,
        child: InkWell(
          onTap: () => openTool(context, t),
          onLongPress: () => showToolDetails(context, t),
          child: Covers.of(t) != null && !land
              ? _CoverPoster(tool: t, hover: _hover, unavailable: widget.unavailable)
              : ToolArt(
            tool: t,
            child: Padding(
              padding: EdgeInsets.all(land ? 12 : 10),
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Row(children: [
                  Icon(toolIcons[t.icon], color: Colors.white, size: land ? 22 : 20),
                  const Spacer(),
                  if (widget.unavailable)
                    const Flexible(child: FittedBox(fit: BoxFit.scaleDown, child: _Tag('INDISPONÍVEL')))
                  else if (!t.isLocal)
                    const Icon(Icons.cloud_outlined, color: Colors.white70, size: 16),
                ]),
                const Spacer(),
                Text(
                  t.name,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    color: Colors.white,
                    fontWeight: FontWeight.w800,
                    fontSize: land ? 18 : 15,
                    height: 1.1,
                    shadows: _textShadow,
                  ),
                ),
                AnimatedSize(
                  duration: const Duration(milliseconds: 180),
                  child: _hover
                      ? Padding(
                          padding: const EdgeInsets.only(top: 4),
                          child: Text(t.summary,
                              maxLines: 2,
                              overflow: TextOverflow.ellipsis,
                              style: const TextStyle(color: Colors.white70, fontSize: 12, height: 1.3)),
                        )
                      : const SizedBox(width: double.infinity),
                ),
              ]),
            ),
          ),
        ),
      ),
    );
    return MouseRegion(
      onEnter: (_) => setState(() => _hover = true),
      onExit: (_) => setState(() => _hover = false),
      child: AnimatedScale(
        scale: _hover ? 1.07 : 1,
        duration: const Duration(milliseconds: 180),
        curve: Curves.easeOut,
        child: Semantics(
          button: true,
          label: t.name,
          child: widget.width == null ? card : SizedBox(width: widget.width, child: card),
        ),
      ),
    );
  }
}

/// Capa feita pelo usuário: a imagem já traz o título.
class _CoverPoster extends StatelessWidget {
  const _CoverPoster({required this.tool, required this.hover, required this.unavailable});
  final ToolDefinition tool;
  final bool hover;
  final bool unavailable;

  @override
  Widget build(BuildContext context) => Stack(fit: StackFit.expand, children: [
        Semantics(
          label: tool.name,
          image: true,
          child: Image.asset(Covers.of(tool)!, fit: BoxFit.cover, cacheWidth: 480),
        ),
        if (unavailable) const Positioned(top: 8, right: 8, child: _Tag('INDISPONÍVEL')),
        // No mouse, o resumo aparece por cima ao passar o cursor.
        AnimatedOpacity(
          opacity: hover ? 1 : 0,
          duration: const Duration(milliseconds: 180),
          child: DecoratedBox(
            decoration: const BoxDecoration(
              gradient: LinearGradient(
                begin: Alignment.topCenter,
                end: Alignment.bottomCenter,
                colors: [Color(0x00000000), Color(0xE6000000)],
              ),
            ),
            child: Align(
              alignment: Alignment.bottomLeft,
              child: Padding(
                padding: const EdgeInsets.all(12),
                child: Text(tool.summary,
                    maxLines: 4,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(color: Colors.white, fontSize: 12.5, height: 1.3)),
              ),
            ),
          ),
        ),
      ]);
}

class _Tag extends StatelessWidget {
  const _Tag(this.text);
  final String text;
  @override
  Widget build(BuildContext context) => Container(
        padding: const EdgeInsets.symmetric(horizontal: 5, vertical: 2),
        decoration: BoxDecoration(color: Colors.black54, borderRadius: BorderRadius.circular(4)),
        child: Text(text, style: const TextStyle(color: Colors.white, fontSize: 8.5, fontWeight: FontWeight.w700, letterSpacing: 0.5)),
      );
}

/// Fileira horizontal de capas com título (setas ao passar o mouse em telas largas).
class PosterRow extends StatefulWidget {
  const PosterRow({super.key, required this.title, required this.tools, this.unavailable = const {}});
  final String title;
  final List<ToolDefinition> tools;
  final Set<String> unavailable;

  @override
  State<PosterRow> createState() => _PosterRowState();
}

class _PosterRowState extends State<PosterRow> {
  final _scroll = ScrollController();
  bool _hover = false;

  @override
  void dispose() {
    _scroll.dispose();
    super.dispose();
  }

  void _page(int dir) {
    final p = _scroll.position;
    _scroll.animateTo(
      (p.pixels + dir * p.viewportDimension * 0.8).clamp(0, p.maxScrollExtent),
      duration: const Duration(milliseconds: 450),
      curve: Curves.easeOutCubic,
    );
  }

  @override
  Widget build(BuildContext context) {
    final sc = sizeClassOf(context);
    final edge = edgeInset(context);
    // Capas em pé (pôster 2:3) em todos os tamanhos de tela.
    final w = switch (sc) { SizeClass.compact => 118.0, SizeClass.medium => 150.0, SizeClass.expanded => 180.0 };
    final h = w * 1.5;
    const vpad = 14.0;
    final arrows = sc == SizeClass.expanded && _hover;
    Widget arrow(int dir) => Positioned(
          top: vpad,
          bottom: vpad,
          left: dir < 0 ? 0 : null,
          right: dir > 0 ? 0 : null,
          width: edge,
          child: Material(
            color: Colors.black.withValues(alpha: 0.5),
            child: InkWell(
              onTap: () => _page(dir),
              child: Icon(dir < 0 ? Icons.chevron_left : Icons.chevron_right, color: Colors.white, size: 36),
            ),
          ),
        );
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      Padding(
        padding: EdgeInsets.symmetric(horizontal: edge),
        child: Text(widget.title,
            style: TextStyle(fontSize: sc == SizeClass.compact ? 17 : 21, fontWeight: FontWeight.w700, letterSpacing: -0.2)),
      ),
      MouseRegion(
        onEnter: (_) => setState(() => _hover = true),
        onExit: (_) => setState(() => _hover = false),
        child: SizedBox(
          height: h + vpad * 2,
          child: Stack(children: [
            ListView.separated(
              controller: _scroll,
              scrollDirection: Axis.horizontal,
              clipBehavior: Clip.none,
              padding: EdgeInsets.symmetric(horizontal: edge, vertical: vpad),
              itemCount: widget.tools.length,
              separatorBuilder: (_, _) => const SizedBox(width: 8),
              itemBuilder: (context, i) {
                final t = widget.tools[i];
                return ToolPoster(tool: t, landscape: false, width: w, unavailable: widget.unavailable.contains(t.slug));
              },
            ),
            if (arrows) ...[arrow(-1), arrow(1)],
          ]),
        ),
      ),
    ]);
  }
}

/// Folha de detalhes (toque longo na capa ou "Mais informações").
Future<void> showToolDetails(BuildContext context, ToolDefinition t) => showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      backgroundColor: context.colors.surface,
      clipBehavior: Clip.antiAlias,
      constraints: const BoxConstraints(maxWidth: 640),
      shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(20))),
      builder: (sheet) {
        final c = sheet.colors;
        return SingleChildScrollView(
          child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            SizedBox(
              height: 190,
              child: ToolArt(
                tool: t,
                dots: true,
                child: Stack(children: [
                  Positioned(
                    right: 8,
                    top: 8,
                    child: IconButton.filled(
                      tooltip: 'Fechar',
                      style: IconButton.styleFrom(backgroundColor: Colors.black54, foregroundColor: Colors.white),
                      onPressed: () => Navigator.pop(sheet),
                      icon: const Icon(Icons.close),
                    ),
                  ),
                  Positioned(
                    left: 20,
                    right: 20,
                    bottom: 16,
                    child: Text(t.name,
                        style: const TextStyle(color: Colors.white, fontSize: 30, fontWeight: FontWeight.w900, shadows: _textShadow)),
                  ),
                ]),
              ),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 16, 20, 24),
              child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                MetaLine(tool: t),
                const SizedBox(height: 16),
                FilledButton.icon(
                  style: FilledButton.styleFrom(minimumSize: const Size.fromHeight(50)),
                  onPressed: () {
                    Navigator.pop(sheet);
                    openTool(context, t);
                  },
                  icon: const Icon(Icons.play_arrow_rounded, size: 28),
                  label: const Text('Abrir', style: TextStyle(fontSize: 16, fontWeight: FontWeight.w700)),
                ),
                const SizedBox(height: 16),
                Text(t.description, style: TextStyle(fontSize: 15, height: 1.5, color: c.text)),
                const SizedBox(height: 12),
                MutedText(
                  t.isLocal
                      ? 'Processado no seu dispositivo — o arquivo não é enviado a lugar nenhum.'
                      : 'Processado no servidor configurado — o arquivo é apagado logo após o processamento.',
                  size: 13,
                ),
              ]),
            ),
          ]),
        );
      },
    );

/// "Converter • No dispositivo • PDF"
class MetaLine extends StatelessWidget {
  const MetaLine({super.key, required this.tool, this.onDark = false, this.center = false});
  final ToolDefinition tool;
  final bool onDark;
  final bool center;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final fg = onDark ? Colors.white.withValues(alpha: 0.85) : c.muted;
    final where = tool.isLocal ? 'No dispositivo' : 'No servidor';
    final whereColor = tool.isLocal ? (onDark ? const Color(0xFF6EE7B7) : c.success) : (onDark ? const Color(0xFF93C5FD) : c.info);
    final items = <Widget>[
      Text(categoryOf(tool.category).name, style: TextStyle(color: fg)),
      Text(where, style: TextStyle(color: whereColor, fontWeight: FontWeight.w700)),
      Text(switch (tool.accept) { AcceptKind.pdf => 'PDF', AcceptKind.image => 'Imagens', AcceptKind.office => 'Office' }, style: TextStyle(color: fg)),
    ];
    return DefaultTextStyle.merge(
      style: TextStyle(fontSize: 13.5, shadows: onDark ? _textShadow : null),
      child: Wrap(
        alignment: center ? WrapAlignment.center : WrapAlignment.start,
        crossAxisAlignment: WrapCrossAlignment.center,
        spacing: 8,
        runSpacing: 4,
        children: [
          for (var i = 0; i < items.length; i++) ...[
            if (i > 0) Text('•', style: TextStyle(color: fg)),
            items[i],
          ],
        ],
      ),
    );
  }
}
