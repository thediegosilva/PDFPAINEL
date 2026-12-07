import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';
import 'package:mobile_scanner/mobile_scanner.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../core/qr.dart';
import '../../core/tools.dart';
import '../../services/file_io.dart';
import '../layout.dart';
import '../theme.dart';
import '../widgets/common.dart';

/// Câmera disponível pelo mobile_scanner (Linux e Windows não têm suporte).
bool get cameraScanSupported =>
    kIsWeb ||
    const [TargetPlatform.android, TargetPlatform.iOS, TargetPlatform.macOS].contains(defaultTargetPlatform);

class QrTool extends StatefulWidget {
  const QrTool(this.tool, {super.key});
  final ToolDefinition tool;

  @override
  State<QrTool> createState() => _QrToolState();
}

class _QrToolState extends State<QrTool> {
  MobileScannerController? _cam;
  QrContent? _current;
  final _history = <QrContent>[];
  bool _decoding = false;
  String? _imageError;

  @override
  void dispose() {
    _cam?.dispose();
    super.dispose();
  }

  void _startCamera() {
    setState(() {
      _current = null;
      _imageError = null;
      _cam ??= MobileScannerController(formats: const [BarcodeFormat.qrCode], detectionSpeed: DetectionSpeed.noDuplicates);
    });
    _cam!.start().catchError((_) {});
  }

  Future<void> _closeCamera() async {
    final cam = _cam;
    setState(() => _cam = null);
    await cam?.dispose();
  }

  void _found(String raw) {
    HapticFeedback.mediumImpact();
    final content = QrContent.parse(raw);
    setState(() {
      _current = content;
      _history.removeWhere((h) => h.raw == raw);
      _history.insert(0, content);
    });
  }

  Future<void> _onDetect(BarcodeCapture capture) async {
    final raw = capture.barcodes.map((b) => b.rawValue).nonNulls.firstOrNull;
    if (raw == null || _current != null) return;
    await _cam?.stop();
    _found(raw);
  }

  Future<void> _fromImage() async {
    final files = await pickFiles(AcceptKind.image, multiple: false);
    if (files.isEmpty) return;
    setState(() {
      _decoding = true;
      _imageError = null;
    });
    try {
      final bytes = await files.first.readAsBytes();
      final raw = await compute(decodeQrImage, bytes);
      if (raw == null) {
        setState(() => _imageError = 'Nenhum QR Code encontrado nessa imagem. Tente uma foto mais nítida e de perto.');
      } else {
        if (_cam != null) await _cam!.stop();
        _found(raw);
      }
    } catch (_) {
      setState(() => _imageError = 'Não foi possível ler essa imagem.');
    } finally {
      if (mounted) setState(() => _decoding = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final compact = sizeClassOf(context) == SizeClass.compact;
    final camera = cameraScanSupported;

    final imageButton = OutlinedButton.icon(
      onPressed: _decoding ? null : _fromImage,
      icon: _decoding
          ? const SizedBox(width: 18, height: 18, child: CircularProgressIndicator(strokeWidth: 2))
          : const Icon(Icons.image_search),
      label: const Text('Ler de uma foto ou print'),
    );

    Widget scanner() {
      if (_cam == null) {
        return Panel(
          padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 36),
          child: Column(children: [
            Container(
              width: 72,
              height: 72,
              decoration: BoxDecoration(color: c.categorySoft[CategoryId.leitura], borderRadius: BorderRadius.circular(20)),
              child: Icon(Icons.qr_code_scanner, size: 38, color: c.category[CategoryId.leitura]),
            ),
            const SizedBox(height: 16),
            if (camera) ...[
              FilledButton.icon(
                style: FilledButton.styleFrom(minimumSize: const Size(220, 52)),
                onPressed: _startCamera,
                icon: const Icon(Icons.photo_camera_outlined),
                label: const Text('Abrir câmera', style: TextStyle(fontSize: 16)),
              ),
              const SizedBox(height: 10),
              imageButton,
              const SizedBox(height: 12),
              const MutedText('A imagem da câmera é analisada no aparelho e não é enviada.', size: 12.5, align: TextAlign.center),
            ] else ...[
              const MutedText('A câmera não está disponível neste sistema. Escolha uma foto ou print do QR Code.',
                  align: TextAlign.center),
              const SizedBox(height: 14),
              imageButton,
            ],
          ]),
        );
      }
      return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        ClipRRect(
          borderRadius: BorderRadius.circular(18),
          child: AspectRatio(
            aspectRatio: compact ? 3 / 4 : 16 / 10,
            child: Stack(fit: StackFit.expand, children: [
              MobileScanner(
                controller: _cam,
                onDetect: _onDetect,
                errorBuilder: (context, error) => ColoredBox(
                  color: Colors.black,
                  child: Center(
                    child: Padding(
                      padding: const EdgeInsets.all(24),
                      child: Text(
                        error.errorCode == MobileScannerErrorCode.permissionDenied
                            ? 'Permita o uso da câmera nas configurações do aparelho para ler QR Codes.'
                            : 'Não foi possível abrir a câmera.${kIsWeb ? ' No navegador, a câmera só funciona em endereços HTTPS.' : ''}',
                        textAlign: TextAlign.center,
                        style: const TextStyle(color: Colors.white),
                      ),
                    ),
                  ),
                ),
              ),
              const IgnorePointer(child: _ScanFrame()),
              if (_current != null)
                ColoredBox(
                  color: Colors.black54,
                  child: Center(child: Icon(Icons.check_circle, size: 72, color: c.success)),
                ),
              Positioned(
                right: 8,
                top: 8,
                child: Column(children: [
                  _CamButton(icon: Icons.close, tooltip: 'Fechar câmera', onTap: _closeCamera),
                  const SizedBox(height: 8),
                  ValueListenableBuilder<MobileScannerState>(
                    valueListenable: _cam!,
                    builder: (context, s, _) => s.torchState == TorchState.unavailable
                        ? const SizedBox.shrink()
                        : _CamButton(
                            icon: s.torchState == TorchState.on ? Icons.flash_on : Icons.flash_off,
                            tooltip: 'Lanterna',
                            onTap: () => _cam?.toggleTorch(),
                          ),
                  ),
                  const SizedBox(height: 8),
                  if (!kIsWeb)
                    _CamButton(icon: Icons.cameraswitch_outlined, tooltip: 'Trocar câmera', onTap: () => _cam?.switchCamera()),
                ]),
              ),
            ]),
          ),
        ),
        const SizedBox(height: 10),
        if (_current == null)
          const MutedText('Aponte para o QR Code — a leitura é automática.', align: TextAlign.center)
        else
          FilledButton.icon(
            onPressed: _startCamera,
            icon: const Icon(Icons.qr_code_scanner),
            label: const Text('Ler outro QR Code'),
          ),
        const SizedBox(height: 8),
        imageButton,
      ]);
    }

    return Center(
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 640),
        child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          if (_current != null) ...[
            QrResultCard(content: _current!),
            const SizedBox(height: 16),
          ],
          if (_imageError != null) ...[
            AppAlert.text(_imageError!, tone: Tone.warning),
            const SizedBox(height: 12),
          ],
          scanner(),
          if (_history.length > 1) ...[
            const SizedBox(height: 24),
            const Text('Lidos agora há pouco', style: TextStyle(fontWeight: FontWeight.w600)),
            const SizedBox(height: 8),
            Panel(
              padding: EdgeInsets.zero,
              child: Column(children: [
                for (final h in _history.skip(1).take(10))
                  ListTile(
                    dense: true,
                    leading: Icon(_iconFor(h.kind), color: c.muted),
                    title: Text(h.raw, maxLines: 1, overflow: TextOverflow.ellipsis),
                    subtitle: Text(h.label),
                    onTap: () => setState(() => _current = h),
                  ),
              ]),
            ),
          ],
        ]),
      ),
    );
  }
}

IconData _iconFor(QrKind k) => switch (k) {
      QrKind.url => Icons.link,
      QrKind.pix => Icons.pix,
      QrKind.wifi => Icons.wifi,
      QrKind.email => Icons.mail_outline,
      QrKind.phone => Icons.phone_outlined,
      QrKind.text => Icons.notes,
    };

class _CamButton extends StatelessWidget {
  const _CamButton({required this.icon, required this.tooltip, required this.onTap});
  final IconData icon;
  final String tooltip;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => IconButton.filled(
        tooltip: tooltip,
        style: IconButton.styleFrom(backgroundColor: Colors.black54, foregroundColor: Colors.white),
        onPressed: onTap,
        icon: Icon(icon),
      );
}

/// Moldura com cantos destacados no centro da câmera.
class _ScanFrame extends StatelessWidget {
  const _ScanFrame();

  @override
  Widget build(BuildContext context) => LayoutBuilder(builder: (context, box) {
        final s = (box.biggest.shortestSide * 0.68).clamp(160.0, 340.0);
        return Center(child: SizedBox.square(dimension: s, child: CustomPaint(painter: _FramePainter())));
      });
}

class _FramePainter extends CustomPainter {
  @override
  void paint(Canvas canvas, Size size) {
    final p = Paint()
      ..color = Colors.white
      ..strokeWidth = 4
      ..style = PaintingStyle.stroke
      ..strokeCap = StrokeCap.round;
    final l = size.width * 0.18;
    final w = size.width, h = size.height;
    final path = Path()
      ..moveTo(0, l)
      ..lineTo(0, 0)
      ..lineTo(l, 0)
      ..moveTo(w - l, 0)
      ..lineTo(w, 0)
      ..lineTo(w, l)
      ..moveTo(w, h - l)
      ..lineTo(w, h)
      ..lineTo(w - l, h)
      ..moveTo(l, h)
      ..lineTo(0, h)
      ..lineTo(0, h - l);
    canvas.drawPath(path, p);
  }

  @override
  bool shouldRepaint(_FramePainter old) => false;
}

/// Conteúdo lido, com a ação adequada (abrir link, copiar…).
class QrResultCard extends StatefulWidget {
  const QrResultCard({super.key, required this.content});
  final QrContent content;

  @override
  State<QrResultCard> createState() => _QrResultCardState();
}

class _QrResultCardState extends State<QrResultCard> {
  String? _copied;

  Future<void> _copy(String text, String what) async {
    await Clipboard.setData(ClipboardData(text: text));
    HapticFeedback.selectionClick();
    setState(() => _copied = what);
    await Future<void>.delayed(const Duration(seconds: 2));
    if (mounted) setState(() => _copied = null);
  }

  Future<void> _open(Uri uri) async {
    final ok = await launchUrl(uri, mode: LaunchMode.externalApplication);
    if (!ok && mounted) {
      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Nenhum app conseguiu abrir este endereço.')));
    }
  }

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final q = widget.content;
    final full = const Size.fromHeight(48);

    final List<Widget> actions = [];
    switch (q.kind) {
      case QrKind.url:
        actions.add(FilledButton.icon(
          style: FilledButton.styleFrom(minimumSize: full),
          onPressed: () => _open(q.uri!),
          icon: const Icon(Icons.open_in_new),
          label: Text('Abrir ${q.uri!.host}', overflow: TextOverflow.ellipsis),
        ));
      case QrKind.email || QrKind.phone when q.uri != null:
        actions.add(FilledButton.icon(
          style: FilledButton.styleFrom(minimumSize: full),
          onPressed: () => _open(q.uri!),
          icon: Icon(q.kind == QrKind.email ? Icons.mail_outline : Icons.call),
          label: Text(q.kind == QrKind.email ? 'Escrever e-mail' : 'Ligar'),
        ));
      case QrKind.wifi when q.wifiPassword != null && q.wifiPassword!.isNotEmpty:
        actions.add(FilledButton.icon(
          style: FilledButton.styleFrom(minimumSize: full),
          onPressed: () => _copy(q.wifiPassword!, 'senha'),
          icon: Icon(_copied == 'senha' ? Icons.check : Icons.key),
          label: Text(_copied == 'senha' ? 'Senha copiada!' : 'Copiar senha do Wi-Fi'),
        ));
      default:
    }
    final primaryIsCopy = actions.isEmpty;
    final copyLabel = switch (q.kind) {
      QrKind.pix => 'Copiar código Pix',
      QrKind.url => 'Copiar link',
      _ => 'Copiar texto',
    };
    final copyBtn = (primaryIsCopy ? FilledButton.icon : OutlinedButton.icon)(
      style: (primaryIsCopy ? FilledButton.styleFrom : OutlinedButton.styleFrom)(minimumSize: full),
      onPressed: () => _copy(q.raw, 'texto'),
      icon: Icon(_copied == 'texto' ? Icons.check : Icons.copy),
      label: Text(_copied == 'texto' ? 'Copiado!' : copyLabel),
    );
    actions.add(copyBtn);

    return Panel(
      padding: const EdgeInsets.all(18),
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        Row(children: [
          Container(
            width: 40,
            height: 40,
            decoration: BoxDecoration(color: c.categorySoft[CategoryId.leitura], borderRadius: BorderRadius.circular(12)),
            child: Icon(_iconFor(q.kind), color: c.category[CategoryId.leitura]),
          ),
          const SizedBox(width: 12),
          Expanded(child: Text(q.label, style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 16))),
        ]),
        const SizedBox(height: 12),
        if (q.kind == QrKind.wifi) ...[
          Text('Rede: ${q.wifiSsid ?? '—'}', style: const TextStyle(fontWeight: FontWeight.w600)),
          if (q.wifiPassword != null) SelectableText('Senha: ${q.wifiPassword}'),
        ] else
          Container(
            constraints: const BoxConstraints(maxHeight: 220),
            padding: const EdgeInsets.all(12),
            decoration: BoxDecoration(color: c.surface2, borderRadius: BorderRadius.circular(10)),
            child: SingleChildScrollView(
              child: SelectableText(q.raw, style: TextStyle(fontSize: 14.5, height: 1.4, color: q.kind == QrKind.url ? c.brand : c.text)),
            ),
          ),
        if (q.kind == QrKind.url) ...[
          const SizedBox(height: 8),
          MutedText('Confira o endereço antes de abrir: QR Codes podem levar a sites falsos.', size: 12),
        ],
        const SizedBox(height: 14),
        ...spaced(actions, 8),
      ]),
    );
  }
}
