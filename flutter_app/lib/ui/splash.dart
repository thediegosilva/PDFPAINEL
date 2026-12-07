import 'dart:math' as math;

import 'package:flutter/scheduler.dart';
import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import 'widgets/cinematic_background.dart' show neonBlue, neonCyan, neonEmber, neonRed, paintGlow;

/// Uma etapa real de carregamento exibida na abertura.
class LoadStep {
  const LoadStep(this.label, this.run);
  final String label;
  final Future<void> Function() run;
}

/// Abertura do PDFPAINEL: feixes de luz convergem, explosão de luz, o logo
/// surge com brilho, o nome aparece letra a letra e, quando o carregamento
/// termina, a câmera "atravessa" o logo revelando o app.
///
/// É também a tela de carregamento: a barra mostra o progresso real das
/// [steps]. Reage ao mouse/toque (parallax e partículas que fogem do dedo).
/// Toque para pular quando já estiver carregado.
class IntroSplash extends StatefulWidget {
  const IntroSplash({super.key, required this.steps, required this.onFinished, this.onExitStart});

  final List<LoadStep> steps;
  final VoidCallback onFinished;

  /// Chamado quando começa o zoom final (o app já pode aparecer por trás).
  final VoidCallback? onExitStart;

  @override
  State<IntroSplash> createState() => _IntroSplashState();
}

class _IntroSplashState extends State<IntroSplash> with TickerProviderStateMixin {
  late final AnimationController _intro;
  late final AnimationController _exit;
  late final AnimationController _progress;
  late final Ticker _ticker;
  final _time = ValueNotifier<double>(0);

  Offset _pointer = Offset.zero; // -1..1, suavizado
  Offset _pointerTarget = Offset.zero;
  Offset? _touch; // posição em pixels (repele partículas)

  String _label = '';
  bool _loaded = false;
  bool _hapticDone = false;
  bool _started = false;
  bool _reduced = false;
  Object? _error;

  @override
  void initState() {
    super.initState();
    _intro = AnimationController(vsync: this, duration: const Duration(milliseconds: 3400))
      ..addListener(_onIntroTick)
      ..addStatusListener((_) => _maybeExit());
    _exit = AnimationController(vsync: this, duration: const Duration(milliseconds: 950))
      ..addStatusListener((s) {
        if (s == AnimationStatus.completed) widget.onFinished();
      });
    _progress = AnimationController(vsync: this, duration: const Duration(milliseconds: 450));
    _ticker = createTicker((elapsed) {
      _time.value = elapsed.inMicroseconds / 1e6;
      _pointer = Offset.lerp(_pointer, _pointerTarget, 0.08)!;
    });
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_started) return;
    _started = true;
    _reduced = MediaQuery.disableAnimationsOf(context);
    if (_reduced) _intro.duration = const Duration(milliseconds: 500);
    _ticker.start();
    _intro.forward();
    _load();
  }

  void _onIntroTick() {
    if (!_hapticDone && _intro.value >= 0.44) {
      _hapticDone = true;
      HapticFeedback.mediumImpact();
    }
  }

  Future<void> _load() async {
    final n = widget.steps.length;
    for (var i = 0; i < n; i++) {
      if (!mounted) return;
      setState(() => _label = widget.steps[i].label);
      try {
        await widget.steps[i].run();
      } catch (e) {
        // Uma etapa opcional falhou (ex.: pré-carregar capas): segue mesmo assim.
        _error ??= e;
      }
      if (!mounted) return;
      _progress.animateTo((i + 1) / n, curve: Curves.easeOutCubic);
    }
    if (!mounted) return;
    setState(() {
      _loaded = true;
      _label = 'Pronto';
    });
    _maybeExit();
  }

  void _maybeExit() {
    if (_loaded && _intro.isCompleted && !_exit.isAnimating && !_exit.isCompleted) {
      widget.onExitStart?.call();
      _exit.forward();
    }
  }

  void _skip() {
    if (!_loaded) return;
    _intro.value = 1;
    _maybeExit();
  }

  void _setPointer(Offset local, Size size) {
    _touch = local;
    _pointerTarget = Offset((local.dx / size.width) * 2 - 1, (local.dy / size.height) * 2 - 1);
  }

  @override
  void dispose() {
    _ticker.dispose();
    _intro.dispose();
    _exit.dispose();
    _progress.dispose();
    _time.dispose();
    super.dispose();
  }

  static double _seg(double t, double a, double b) => ((t - a) / (b - a)).clamp(0.0, 1.0);

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, box) {
        final size = box.biggest;
        final logoSize = (size.shortestSide * 0.24).clamp(84.0, 150.0);
        return MouseRegion(
          cursor: _loaded ? SystemMouseCursors.click : MouseCursor.defer,
          onHover: (e) => _setPointer(e.localPosition, size),
          onExit: (_) {
            _touch = null;
            _pointerTarget = Offset.zero;
          },
          child: Listener(
            onPointerDown: (e) => _setPointer(e.localPosition, size),
            onPointerMove: (e) => _setPointer(e.localPosition, size),
            onPointerUp: (_) => _touch = null,
            child: GestureDetector(
              behavior: HitTestBehavior.opaque,
              onTap: _skip,
              child: AnimatedBuilder(
                animation: Listenable.merge([_intro, _exit, _progress, _time]),
                builder: (context, _) {
                  final t = _intro.value;
                  final ex = Curves.easeInCubic.transform(_exit.value);
                  final appear = _seg(t, 0.42, 0.62);
                  final logoScale = (_reduced ? 1.0 : 2.4 - 1.4 * Curves.easeOutBack.transform(appear)) * (1 + ex * 14);
                  final breathe = 1 + 0.025 * math.sin(_time.value * 2.4) * appear;
                  final par = _pointer * 14;

                  return Opacity(
                    opacity: (1 - _seg(_exit.value, 0.55, 1)).clamp(0.0, 1.0),
                    child: Stack(
                      fit: StackFit.expand,
                      children: [
                        const ColoredBox(color: Color(0xFF03050A)),
                        CustomPaint(
                          painter: _IntroPainter(
                            t: t,
                            time: _time.value,
                            pointer: _pointer,
                            touch: _touch,
                            exit: ex,
                            reduced: _reduced,
                          ),
                        ),
                        // Logo com brilho.
                        Center(
                          child: Transform.translate(
                            offset: Offset(-par.dx, -par.dy - size.height * 0.06),
                            child: Opacity(
                              opacity: _seg(t, 0.42, 0.5) * (1 - _seg(_exit.value, 0.35, 0.8)),
                              child: Transform.scale(
                                scale: logoScale * breathe,
                                child: Container(
                                  width: logoSize,
                                  height: logoSize,
                                  decoration: BoxDecoration(
                                    borderRadius: BorderRadius.circular(logoSize * 0.24),
                                    boxShadow: [
                                      BoxShadow(
                                        color: neonRed.withValues(alpha: 0.55),
                                        blurRadius: 60,
                                        spreadRadius: 4,
                                      ),
                                      BoxShadow(
                                        color: neonBlue.withValues(alpha: 0.35),
                                        blurRadius: 110,
                                        spreadRadius: 10,
                                      ),
                                    ],
                                  ),
                                  clipBehavior: Clip.antiAlias,
                                  child: Image.asset('assets/brand/logo.png', fit: BoxFit.cover),
                                ),
                              ),
                            ),
                          ),
                        ),
                        // Nome letra a letra + frase.
                        Align(
                          alignment: const Alignment(0, 0.32),
                          child: Transform.translate(
                            offset: Offset(-par.dx * 0.6, -par.dy * 0.6),
                            child: Opacity(
                              opacity: 1 - _seg(_exit.value, 0, 0.4),
                              child: Column(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  _Wordmark(t: t, reduced: _reduced, size: (size.width * 0.075).clamp(30.0, 54.0)),
                                  const SizedBox(height: 10),
                                  Opacity(
                                    opacity: _seg(t, 0.8, 0.95),
                                    child: const Text(
                                      'Tudo o que você faz com PDF, em um só painel.',
                                      textAlign: TextAlign.center,
                                      style: TextStyle(color: Color(0xB3FFFFFF), fontSize: 15, letterSpacing: 0.3),
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ),
                        ),
                        // Carregamento real.
                        Positioned(
                          left: 0,
                          right: 0,
                          bottom: 48 + MediaQuery.paddingOf(context).bottom,
                          child: Opacity(
                            opacity: _seg(t, 0.15, 0.35) * (1 - _seg(_exit.value, 0, 0.3)),
                            child: _LoadingBar(progress: _progress.value, label: _label, loaded: _loaded),
                          ),
                        ),
                      ],
                    ),
                  );
                },
              ),
            ),
          ),
        );
      },
    );
  }
}

class _Wordmark extends StatelessWidget {
  const _Wordmark({required this.t, required this.reduced, required this.size});
  final double t;
  final bool reduced;
  final double size;

  @override
  Widget build(BuildContext context) {
    const word = 'PDFPAINEL';
    final spacing = reduced ? 6.0 : 6 + 16 * (1 - Curves.easeOutCubic.transform(((t - 0.55) / 0.35).clamp(0.0, 1.0)));
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        for (var i = 0; i < word.length; i++)
          Builder(
            builder: (context) {
              final start = 0.55 + i * 0.028;
              final k = reduced ? 1.0 : Curves.easeOutCubic.transform(((t - start) / 0.14).clamp(0.0, 1.0));
              return Opacity(
                opacity: k,
                child: Transform.translate(
                  offset: Offset(0, 18 * (1 - k)),
                  child: Padding(
                    padding: EdgeInsets.symmetric(horizontal: spacing / 2),
                    child: ShaderMask(
                      shaderCallback: (r) => LinearGradient(
                        begin: Alignment.topCenter,
                        end: Alignment.bottomCenter,
                        colors: i < 3
                            ? [Colors.white, const Color(0xFFFFC2B8)]
                            : [Colors.white, const Color(0xFFB8E8FF)],
                      ).createShader(r),
                      child: Text(
                        word[i],
                        style: TextStyle(
                          color: Colors.white,
                          fontSize: size,
                          fontWeight: FontWeight.w900,
                          height: 1,
                          shadows: [Shadow(color: (i < 3 ? neonRed : neonBlue).withValues(alpha: 0.8), blurRadius: 24)],
                        ),
                      ),
                    ),
                  ),
                ),
              );
            },
          ),
      ],
    );
  }
}

class _LoadingBar extends StatelessWidget {
  const _LoadingBar({required this.progress, required this.label, required this.loaded});
  final double progress;
  final String label;
  final bool loaded;

  @override
  Widget build(BuildContext context) {
    const w = 240.0;
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        SizedBox(
          width: w,
          height: 3,
          child: Stack(
            children: [
              Container(
                decoration: BoxDecoration(color: const Color(0x1FFFFFFF), borderRadius: BorderRadius.circular(2)),
              ),
              Container(
                width: w * progress,
                decoration: BoxDecoration(
                  borderRadius: BorderRadius.circular(2),
                  gradient: const LinearGradient(colors: [neonBlue, neonCyan, neonEmber, neonRed]),
                  boxShadow: [BoxShadow(color: neonCyan.withValues(alpha: 0.6), blurRadius: 10)],
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: 12),
        Text(
          loaded ? 'Pronto · toque para entrar' : '$label… ${(progress * 100).round()}%',
          style: const TextStyle(color: Color(0x99FFFFFF), fontSize: 12.5, letterSpacing: 0.4),
        ),
      ],
    );
  }
}

class _Streak {
  const _Streak(this.side, this.y0, this.delay, this.width, this.color);
  final double side, y0, delay, width;
  final Color color;
}

class _Particle {
  const _Particle(this.angle, this.radius, this.speed, this.size, this.hot);
  final double angle, radius, speed, size;
  final bool hot;
}

final _streaks = () {
  final r = math.Random(3);
  const colors = [neonBlue, neonCyan, neonRed, neonEmber, Color(0xFF2DD4A7)];
  return List.generate(
    30,
    (i) => _Streak(
      i.isEven ? -1 : 1,
      r.nextDouble(),
      r.nextDouble() * 0.14,
      1.2 + r.nextDouble() * 2.6,
      colors[r.nextInt(colors.length)],
    ),
  );
}();

final _particles = () {
  final r = math.Random(5);
  return List.generate(
    80,
    (_) => _Particle(
      r.nextDouble() * math.pi * 2,
      0.12 + r.nextDouble() * 0.55,
      (r.nextBool() ? 1 : -1) * (0.04 + r.nextDouble() * 0.14),
      0.8 + r.nextDouble() * 2.2,
      r.nextDouble() < 0.4,
    ),
  );
}();

class _IntroPainter extends CustomPainter {
  _IntroPainter({
    required this.t,
    required this.time,
    required this.pointer,
    required this.touch,
    required this.exit,
    required this.reduced,
  });

  final double t, time, exit;
  final Offset pointer;
  final Offset? touch;
  final bool reduced;

  static double _seg(double t, double a, double b) => ((t - a) / (b - a)).clamp(0.0, 1.0);

  @override
  void paint(Canvas canvas, Size size) {
    final s = size.longestSide;
    final center = Offset(size.width / 2, size.height * 0.44);
    final far = center + pointer * -10;
    final fade = 1 - exit;
    final appear = _seg(t, 0.3, 0.6);

    // Luzes ambientes.
    paintGlow(canvas, far + Offset(-s * 0.12, 0), s * 0.55, neonBlue.withValues(alpha: 0.2 * appear * fade));
    paintGlow(canvas, far + Offset(s * 0.14, s * 0.04), s * 0.42, neonRed.withValues(alpha: 0.16 * appear * fade));

    if (!reduced) {
      // Raios girando atrás do logo.
      final rays = _seg(t, 0.45, 0.75) * fade;
      if (rays > 0) {
        final paint = Paint()
          ..shader = RadialGradient(
            colors: [
              Colors.white.withValues(alpha: 0.07 * rays),
              Colors.white.withValues(alpha: 0),
            ],
          ).createShader(Rect.fromCircle(center: far, radius: s * 0.6));
        for (var i = 0; i < 12; i++) {
          final a = time * 0.18 + i * math.pi * 2 / 12;
          final path = Path()
            ..moveTo(far.dx, far.dy)
            ..lineTo(far.dx + math.cos(a - 0.07) * s, far.dy + math.sin(a - 0.07) * s)
            ..lineTo(far.dx + math.cos(a + 0.07) * s, far.dy + math.sin(a + 0.07) * s)
            ..close();
          canvas.drawPath(path, paint);
        }
      }

      // Feixes de luz convergindo para o centro.
      for (final st in _streaks) {
        final u = _seg(t, st.delay, st.delay + 0.3);
        if (u <= 0 || u >= 1) continue;
        final e = Curves.easeInCubic.transform(u);
        final start = Offset(st.side < 0 ? -40 : size.width + 40, st.y0 * size.height);
        final head = Offset.lerp(start, center, e)!;
        final dir = (center - start) / (center - start).distance;
        final tail = head - dir * (40 + 220 * (1 - e) + 120 * e);
        final paint = Paint()
          ..strokeWidth = st.width
          ..strokeCap = StrokeCap.round
          ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 2.5)
          ..shader = LinearGradient(
            colors: [
              st.color.withValues(alpha: 0),
              st.color.withValues(alpha: 0.95 * (1 - u * 0.4)),
            ],
          ).createShader(Rect.fromPoints(tail, head));
        canvas.drawLine(tail, head, paint);
      }

      // Explosão de luz quando os feixes se encontram.
      final burst = _seg(t, 0.42, 0.62);
      if (burst > 0 && burst < 1) {
        final r = s * 0.7 * Curves.easeOutCubic.transform(burst);
        canvas.drawCircle(
          center,
          r,
          Paint()
            ..style = PaintingStyle.stroke
            ..strokeWidth = 3 + 10 * (1 - burst)
            ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 6)
            ..color = Color.lerp(neonCyan, neonRed, burst)!.withValues(alpha: 0.7 * (1 - burst)),
        );
        final flash = 1 - (burst * 3).clamp(0.0, 1.0);
        if (flash > 0) {
          canvas.drawRect(Offset.zero & size, Paint()..color = Colors.white.withValues(alpha: 0.22 * flash));
        }
      }
    }

    // Partículas em órbita (fogem do dedo/mouse e se espalham na saída).
    final pAlpha = _seg(t, 0.35, 0.7);
    if (pAlpha > 0) {
      final near = center + pointer * 22;
      for (final p in _particles) {
        final a = p.angle + time * p.speed * (reduced ? 0 : 1);
        final rr = p.radius * s * (0.6 + 0.4 * appear) * (1 + exit * 2.5);
        var pos = near + Offset(math.cos(a) * rr, math.sin(a) * rr * 0.62);
        final tp = touch;
        if (tp != null) {
          final d = pos - tp;
          final dist = d.distance;
          if (dist < 140 && dist > 0.1) pos += d / dist * (140 - dist) * 0.6;
        }
        final twinkle = 0.55 + 0.45 * math.sin(time * 3 + p.angle * 7);
        canvas.drawCircle(
          pos,
          p.size,
          Paint()..color = (p.hot ? neonEmber : neonCyan).withValues(alpha: 0.75 * twinkle * pAlpha * fade),
        );
      }
    }
  }

  @override
  bool shouldRepaint(_IntroPainter old) => true;
}
