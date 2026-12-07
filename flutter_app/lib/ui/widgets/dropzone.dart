import 'package:cross_file/cross_file.dart';
import 'package:desktop_drop/desktop_drop.dart';
import 'package:flutter/foundation.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/tools.dart';
import '../../services/file_io.dart';
import '../theme.dart';
import 'common.dart';

bool get dropSupported =>
    kIsWeb ||
    const [TargetPlatform.windows, TargetPlatform.macOS, TargetPlatform.linux].contains(defaultTargetPlatform);

/// Área para escolher arquivos (botão) ou soltá-los (web e desktop).
class Dropzone extends StatefulWidget {
  const Dropzone({
    super.key,
    required this.accept,
    required this.multiple,
    required this.onFiles,
    this.loading = false,
    this.error,
    this.maxMb,
    this.title,
  });

  final AcceptKind accept;
  final bool multiple;
  final ValueChanged<List<XFile>> onFiles;
  final bool loading;
  final String? error;
  final int? maxMb;
  final String? title;

  @override
  State<Dropzone> createState() => _DropzoneState();
}

class _DropzoneState extends State<Dropzone> {
  bool _over = false;

  Future<void> _pick() async {
    final files = await pickFiles(widget.accept, multiple: widget.multiple);
    if (files.isNotEmpty) widget.onFiles(files);
  }

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final w = widget;
    Widget zone = AnimatedContainer(
      duration: const Duration(milliseconds: 200),
      constraints: const BoxConstraints(minHeight: 280),
      padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 40),
      decoration: BoxDecoration(
        color: _over ? c.brandSoft : c.surface,
        borderRadius: BorderRadius.circular(26),
        border: Border.all(color: _over ? c.brand : c.borderStrong, width: 2),
      ),
      child: Center(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(
              width: 64,
              height: 64,
              decoration: BoxDecoration(color: c.brandSoft, borderRadius: BorderRadius.circular(18)),
              child: Icon(Icons.upload_file, size: 32, color: c.brand),
            ),
            const SizedBox(height: 20),
            FilledButton.icon(
              onPressed: w.loading ? null : _pick,
              style: FilledButton.styleFrom(
                shape: const StadiumBorder(),
                padding: const EdgeInsets.symmetric(horizontal: 32, vertical: 20),
                textStyle: const TextStyle(fontSize: 16, fontWeight: FontWeight.w600),
              ),
              icon: w.loading
                  ? SizedBox(width: 18, height: 18, child: CircularProgressIndicator(strokeWidth: 2, color: c.subtle))
                  : const Icon(Icons.add),
              label: Text(w.loading
                  ? 'Lendo arquivo…'
                  : w.title ?? (w.multiple ? 'Selecionar arquivos' : 'Selecionar arquivo')),
            ),
            const SizedBox(height: 14),
            if (dropSupported) MutedText('ou arraste e solte ${w.multiple ? 'os arquivos' : 'o arquivo'} aqui'),
            const SizedBox(height: 4),
            Text(
              '${acceptLabel[w.accept]}${w.maxMb != null ? ' · até ${w.maxMb} MB${w.multiple ? ' por arquivo' : ''}' : ''}',
              textAlign: TextAlign.center,
              style: TextStyle(color: c.subtle, fontSize: 12.5),
            ),
          ],
        ),
      ),
    );
    if (dropSupported) {
      zone = DropTarget(
        enable: !w.loading,
        onDragEntered: (_) => setState(() => _over = true),
        onDragExited: (_) => setState(() => _over = false),
        onDragDone: (d) {
          setState(() => _over = false);
          final files = d.files.cast<XFile>();
          if (files.isNotEmpty) w.onFiles(w.multiple ? files : files.take(1).toList());
        },
        child: zone,
      );
    }
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        zone,
        if (w.error != null) ...[const SizedBox(height: 16), AppAlert.text(w.error!, tone: Tone.danger)],
      ],
    );
  }
}

/// Botão compacto para adicionar mais arquivos a uma lista existente.
class AddFilesButton extends StatelessWidget {
  const AddFilesButton({super.key, required this.accept, required this.onFiles, this.label = 'Adicionar arquivos'});

  final AcceptKind accept;
  final ValueChanged<List<XFile>> onFiles;
  final String label;

  @override
  Widget build(BuildContext context) => OutlinedButton.icon(
        style: OutlinedButton.styleFrom(padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10)),
        onPressed: () async {
          final files = await pickFiles(accept, multiple: true);
          if (files.isNotEmpty) onFiles(files);
        },
        icon: const Icon(Icons.add, size: 18),
        label: Text(label),
      );
}
