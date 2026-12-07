import 'dart:math' as math;
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:material_ui/material_ui.dart';

import '../theme.dart';
import '../widgets/common.dart';
import '../widgets/eager_pan.dart';

class SignatureImage {
  const SignatureImage(this.png, this.aspect);
  final Uint8List png;

  /// largura / altura
  final double aspect;
}

const _colors = [(Color(0xFF111827), 'Preto'), (Color(0xFF1D4ED8), 'Azul'), (Color(0xFFB91C1C), 'Vermelho')];

/// Cria a assinatura desenhando (dedo, caneta ou mouse) ou digitando o nome.
class SignaturePad extends StatefulWidget {
  const SignaturePad({super.key, required this.onChanged});
  final ValueChanged<SignatureImage?> onChanged;

  @override
  State<SignaturePad> createState() => _SignaturePadState();
}

class _SignaturePadState extends State<SignaturePad> {
  bool _typing = false;
  Color _color = _colors.first.$1;
  final _strokes = <List<Offset>>[];
  final _typed = TextEditingController();
  int _gen = 0;

  @override
  void dispose() {
    _typed.dispose();
    super.dispose();
  }

  Future<void> _emit() async {
    final gen = ++_gen;
    final sig = _typing ? await _renderTyped(_typed.text.trim(), _color) : await _renderStrokes(_strokes, _color);
    if (mounted && gen == _gen) widget.onChanged(sig);
  }

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Segmented<bool>(
          label: 'Assinatura',
          value: _typing,
          onChanged: (v) {
            setState(() => _typing = v);
            _emit();
          },
          options: const [SegmentOption(false, 'Desenhar'), SegmentOption(true, 'Digitar')],
        ),
        const SizedBox(height: 12),
        Row(children: [
          for (final (color, label) in _colors)
            Padding(
              padding: const EdgeInsets.only(right: 8),
              child: Tooltip(
                message: label,
                child: Semantics(
                  label: 'Cor $label',
                  checked: color == _color,
                  child: InkWell(
                    customBorder: const CircleBorder(),
                    onTap: () {
                      setState(() => _color = color);
                      _emit();
                    },
                    child: Container(
                      width: 28,
                      height: 28,
                      decoration: BoxDecoration(
                        color: color,
                        shape: BoxShape.circle,
                        border: Border.all(color: color == _color ? c.brand : Colors.transparent, width: 3),
                      ),
                    ),
                  ),
                ),
              ),
            ),
        ]),
        const SizedBox(height: 12),
        if (!_typing) ...[
          ClipRRect(
            borderRadius: BorderRadius.circular(12),
            child: Container(
              height: 150,
              decoration: BoxDecoration(color: Colors.white, border: Border.all(color: c.borderStrong), borderRadius: BorderRadius.circular(12)),
              child: EagerPan(
                onStart: (d) => setState(() => _strokes.add([d.localPosition])),
                onUpdate: (d) => setState(() => _strokes.last.add(d.localPosition)),
                onEnd: (_) => _emit(),
                child: CustomPaint(
                  painter: _StrokesPainter(_strokes, _color),
                  child: Stack(children: [
                    if (_strokes.isEmpty)
                      const Center(child: Text('Desenhe sua assinatura aqui', style: TextStyle(color: Color(0xFF9CA3AF)))),
                    Positioned(left: 24, right: 24, bottom: 32, child: Container(height: 1, color: const Color(0xFFD1D5DB))),
                  ]),
                ),
              ),
            ),
          ),
          Align(
            alignment: Alignment.centerLeft,
            child: TextButton.icon(
              onPressed: _strokes.isEmpty
                  ? null
                  : () {
                      setState(_strokes.clear);
                      _emit();
                    },
              icon: const Icon(Icons.cleaning_services_outlined, size: 16),
              label: const Text('Limpar'),
            ),
          ),
        ] else ...[
          TextField(
            controller: _typed,
            maxLength: 60,
            decoration: const InputDecoration(hintText: 'Digite seu nome', counterText: ''),
            onChanged: (_) {
              setState(() {});
              _emit();
            },
          ),
          const SizedBox(height: 8),
          Container(
            height: 96,
            alignment: Alignment.center,
            padding: const EdgeInsets.symmetric(horizontal: 12),
            decoration: BoxDecoration(color: Colors.white, border: Border.all(color: c.borderStrong), borderRadius: BorderRadius.circular(12)),
            child: _typed.text.trim().isEmpty
                ? const Text('Prévia', style: TextStyle(color: Color(0xFF9CA3AF), fontSize: 22))
                : FittedBox(child: Text(_typed.text, style: _typedStyle(_color, 48))),
          ),
        ],
      ],
    );
  }
}

TextStyle _typedStyle(Color color, double size) => TextStyle(
      fontFamily: signatureFont,
      fontSize: size,
      color: color,
      fontVariations: const [ui.FontVariation('wght', 700)],
      fontWeight: FontWeight.w700,
    );

class _StrokesPainter extends CustomPainter {
  _StrokesPainter(this.strokes, this.color);
  final List<List<Offset>> strokes;
  final Color color;

  @override
  void paint(Canvas canvas, Size size) => _paintStrokes(canvas, strokes, color, 1);

  @override
  bool shouldRepaint(_StrokesPainter old) => true;
}

void _paintStrokes(Canvas canvas, List<List<Offset>> strokes, Color color, double scale) {
  final paint = Paint()
    ..color = color
    ..strokeWidth = 2.6 * scale
    ..strokeCap = StrokeCap.round
    ..strokeJoin = StrokeJoin.round
    ..style = PaintingStyle.stroke;
  for (final s in strokes) {
    if (s.length == 1) {
      canvas.drawCircle(s.first * scale, 1.3 * scale, Paint()..color = color);
      continue;
    }
    final path = Path()..moveTo(s.first.dx * scale, s.first.dy * scale);
    for (final p in s.skip(1)) {
      path.lineTo(p.dx * scale, p.dy * scale);
    }
    canvas.drawPath(path, paint);
  }
}

/// Desenha os traços recortados (com margem) em alta resolução e devolve um PNG transparente.
Future<SignatureImage?> _renderStrokes(List<List<Offset>> strokes, Color color) async {
  final points = strokes.expand((s) => s).toList();
  if (points.isEmpty) return null;
  const pad = 6.0, scale = 3.0;
  final minX = points.map((p) => p.dx).reduce(math.min) - pad;
  final minY = points.map((p) => p.dy).reduce(math.min) - pad;
  final maxX = points.map((p) => p.dx).reduce(math.max) + pad;
  final maxY = points.map((p) => p.dy).reduce(math.max) + pad;
  final w = maxX - minX, h = maxY - minY;
  final rec = ui.PictureRecorder();
  final canvas = Canvas(rec);
  canvas.translate(-minX * scale, -minY * scale);
  _paintStrokes(canvas, strokes, color, scale);
  return _toPng(rec, (w * scale).ceil(), (h * scale).ceil());
}

Future<SignatureImage?> _renderTyped(String text, Color color) async {
  if (text.isEmpty) return null;
  final tp = TextPainter(text: TextSpan(text: text, style: _typedStyle(color, 96)), textDirection: TextDirection.ltr)..layout();
  const pad = 12.0;
  final rec = ui.PictureRecorder();
  tp.paint(Canvas(rec), const Offset(pad, pad));
  return _toPng(rec, (tp.width + pad * 2).ceil(), (tp.height + pad * 2).ceil());
}

Future<SignatureImage?> _toPng(ui.PictureRecorder rec, int w, int h) async {
  if (w < 1 || h < 1) return null;
  final image = await rec.endRecording().toImage(math.min(w, 4000), math.min(h, 4000));
  final data = await image.toByteData(format: ui.ImageByteFormat.png);
  image.dispose();
  if (data == null) return null;
  return SignatureImage(data.buffer.asUint8List(), w / h);
}
