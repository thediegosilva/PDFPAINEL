import 'package:flutter/gestures.dart';
import 'package:material_ui/material_ui.dart';

/// Arrasto que vence a rolagem da página logo no primeiro toque
/// (necessário para desenhar a assinatura e mover a caixa no celular).
class EagerPan extends StatelessWidget {
  const EagerPan({super.key, required this.child, this.onStart, this.onUpdate, this.onEnd});

  final Widget child;
  final GestureDragStartCallback? onStart;
  final GestureDragUpdateCallback? onUpdate;
  final GestureDragEndCallback? onEnd;

  @override
  Widget build(BuildContext context) => RawGestureDetector(
        behavior: HitTestBehavior.opaque,
        gestures: {
          _EagerPanRecognizer: GestureRecognizerFactoryWithHandlers<_EagerPanRecognizer>(
            _EagerPanRecognizer.new,
            (r) => r
              ..onStart = onStart
              ..onUpdate = onUpdate
              ..onEnd = onEnd,
          ),
        },
        child: child,
      );
}

class _EagerPanRecognizer extends PanGestureRecognizer {
  _EagerPanRecognizer() : super(supportedDevices: null);

  @override
  void addAllowedPointer(PointerDownEvent event) {
    super.addAllowedPointer(event);
    resolve(GestureDisposition.accepted);
  }
}
