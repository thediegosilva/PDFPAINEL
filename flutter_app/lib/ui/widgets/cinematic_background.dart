import 'dart:async';
import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';

import '../theme.dart';

/// Fundo "sala de cinema" (mesmo estilo do AgendaÍ), nas cores das capas do
/// PDFPAINEL: luzes de projetor azul neon e vermelho, bokeh subindo devagar
/// e vinheta nas bordas.
///
/// Leve no celular: ~30 fps com Timer (o movimento é lento) e bokeh com
/// degradê radial em vez de blur em tempo real.
class CinematicBackground extends StatefulWidget {
  const CinematicBackground({super.key, required this.child});
  final Widget child;

  @override
  State<CinematicBackground> createState() => _CinematicBackgroundState();
}

class _CinematicBackgroundState extends State<CinematicBackground> {
  static const _period = Duration(seconds: 48);
  static const _frame = Duration(milliseconds: 33);

  final _t = ValueNotifier<double>(0);
  final _clock = Stopwatch();
  Timer? _timer;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final animate = !MediaQuery.disableAnimationsOf(context) && TickerMode.valuesOf(context).enabled;
    if (animate && _timer == null) {
      _clock.start();
      _timer = Timer.periodic(_frame, (_) {
        _t.value = (_clock.elapsedMilliseconds % _period.inMilliseconds) / _period.inMilliseconds;
      });
    } else if (!animate) {
      _timer?.cancel();
      _timer = null;
      _clock.stop();
    }
  }

  @override
  void dispose() {
    _timer?.cancel();
    _t.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final dark = Theme.of(context).brightness == Brightness.dark;
    return Stack(fit: StackFit.expand, children: [
      ColoredBox(color: c.bg),
      RepaintBoundary(child: CustomPaint(painter: _CinemaPainter(_t, dark: dark, brand: c.brand))),
      // Vinheta: escurece as bordas como numa tela de cinema.
      if (dark)
        const IgnorePointer(
          child: DecoratedBox(
            decoration: BoxDecoration(
              gradient: RadialGradient(radius: 1.2, colors: [Color(0x00000000), Color(0xB3000000)], stops: [0.55, 1]),
            ),
          ),
        ),
      widget.child,
    ]);
  }
}

/// Cores das capas: azul neon, vermelho/brasa e o verde da marca.
const neonBlue = Color(0xFF2FA8FF);
const neonCyan = Color(0xFF22D3EE);
const neonRed = Color(0xFFFF3B3B);
const neonEmber = Color(0xFFFF7A3D);

class _Bokeh {
  const _Bokeh(this.x, this.y, this.r, this.alpha, this.speed, this.phase, this.hot);
  final double x, y, r, alpha, speed, phase;
  final bool hot;
}

final _bokeh = () {
  final rnd = math.Random(11);
  return List.generate(24, (_) {
    final big = rnd.nextDouble() < 0.3;
    return _Bokeh(
      rnd.nextDouble(),
      rnd.nextDouble(),
      big ? 36 + rnd.nextDouble() * 46 : 8 + rnd.nextDouble() * 18,
      big ? 0.1 + rnd.nextDouble() * 0.12 : 0.25 + rnd.nextDouble() * 0.35,
      0.3 + rnd.nextDouble() * 0.7,
      rnd.nextDouble() * math.pi * 2,
      rnd.nextDouble() < 0.45,
    );
  });
}();

void paintGlow(Canvas canvas, Offset center, double radius, Color color) {
  final paint = Paint()
    ..shader = RadialGradient(
      colors: [color, color.withValues(alpha: color.a * 0.5), color.withValues(alpha: 0)],
      stops: const [0, 0.45, 1],
    ).createShader(Rect.fromCircle(center: center, radius: radius));
  canvas.drawCircle(center, radius, paint);
}

class _CinemaPainter extends CustomPainter {
  _CinemaPainter(this.t, {required this.dark, required this.brand}) : super(repaint: t);
  final ValueNotifier<double> t;
  final bool dark;
  final Color brand;

  @override
  void paint(Canvas canvas, Size size) {
    final a = t.value * 2 * math.pi;
    final s = size.longestSide;
    final k = dark ? 1.0 : 0.45; // no tema claro, bem mais sutil

    // Luzes grandes de projetor.
    paintGlow(canvas, Offset(size.width * (0.15 + 0.06 * math.sin(a)), size.height * (0.1 + 0.05 * math.cos(a))), s * 0.55,
        neonBlue.withValues(alpha: 0.16 * k));
    paintGlow(canvas, Offset(size.width * (0.92 + 0.05 * math.cos(a)), size.height * (0.82 + 0.06 * math.sin(a))), s * 0.5,
        neonRed.withValues(alpha: 0.12 * k));
    paintGlow(canvas, Offset(size.width * (0.75 + 0.04 * math.sin(a * 2)), size.height * 0.35), s * 0.32,
        brand.withValues(alpha: 0.07 * k));

    // Bokeh: sobe devagar e balança de leve.
    for (final b in _bokeh) {
      final y = (b.y - t.value * b.speed * 0.6) % 1.0;
      final x = b.x + 0.015 * math.sin(a * 2 * b.speed + b.phase);
      final pulse = 0.75 + 0.25 * math.sin(a * 3 + b.phase);
      final base = b.hot ? Color.lerp(neonRed, neonEmber, b.phase / (math.pi * 2))! : Color.lerp(neonBlue, neonCyan, b.phase / (math.pi * 2))!;
      paintGlow(canvas, Offset(x * size.width, y * size.height), b.r, base.withValues(alpha: b.alpha * pulse * k));
    }
  }

  @override
  bool shouldRepaint(_CinemaPainter old) => old.t != t || old.dark != dark || old.brand != brand;
}
