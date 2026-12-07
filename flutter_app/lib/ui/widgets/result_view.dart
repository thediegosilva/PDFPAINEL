import 'package:flutter/services.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/format.dart';
import '../../core/tools.dart';
import '../../services/file_io.dart';
import '../../services/folder_save.dart';
import '../../services/gallery.dart';
import '../theme.dart';
import 'common.dart';

class ResultView extends StatefulWidget {
  const ResultView({
    super.key,
    required this.tool,
    required this.files,
    this.zipName,
    this.title = 'Pronto!',
    this.summary,
    required this.onRestart,
    this.onBack,
  });

  final ToolDefinition tool;
  final List<OutputFile> files;

  /// Nome do ZIP, avaliado no momento de salvar.
  final String Function()? zipName;
  final String title;
  final String? summary;
  final VoidCallback onRestart;
  final VoidCallback? onBack;

  @override
  State<ResultView> createState() => _ResultViewState();
}

class _ResultViewState extends State<ResultView> {
  bool _zipping = false;
  int? _separateDone;
  int? _galleryDone;
  bool _savedToGallery = false;
  String? _message;
  bool _messageIsError = false;

  @override
  void initState() {
    super.initState();
    HapticFeedback.mediumImpact();
  }

  void _say(String msg, {bool error = false}) => setState(() {
        _savedToGallery = _savedToGallery && !error && msg.contains('galeria');
        _message = msg;
        _messageIsError = error;
      });

  Future<void> _save(OutputFile f) async {
    try {
      if (await saveOutput(f)) _say('“${f.name}” salvo.');
    } catch (_) {
      _say('Não foi possível salvar “${f.name}”.', error: true);
    }
  }

  Future<void> _saveZip() async {
    setState(() => _zipping = true);
    try {
      final bytes = await zipFiles(widget.files);
      final name = widget.zipName?.call() ?? 'arquivos.zip';
      if (await saveOutput(OutputFile(name, bytes))) _say('“$name” salvo.');
    } catch (_) {
      _say('Não foi possível gerar o ZIP. Salve os arquivos individualmente.', error: true);
    } finally {
      if (mounted) setState(() => _zipping = false);
    }
  }

  Future<void> _saveGallery(List<OutputFile> files) async {
    setState(() => _galleryDone = 0);
    try {
      await saveToGallery(files, onProgress: (d) => setState(() => _galleryDone = d));
      _savedToGallery = true;
      _say(files.length == 1
          ? 'Imagem salva na galeria (álbum $galleryAlbum).'
          : '${files.length} imagens salvas na galeria (álbum $galleryAlbum).');
    } on GalleryError catch (e) {
      _say(e.message, error: true);
    } catch (_) {
      _say('Não foi possível salvar na galeria.', error: true);
    } finally {
      if (mounted) setState(() => _galleryDone = null);
    }
  }

  Future<void> _saveSeparately() async {
    setState(() => _separateDone = 0);
    try {
      final dir = await saveAllToFolder(widget.files, onProgress: (d) => setState(() => _separateDone = d));
      if (dir != null) _say('${plural(widget.files.length, 'arquivo salvo', 'arquivos salvos')} em $dir.');
    } catch (_) {
      _say('Não foi possível salvar os arquivos nessa pasta.', error: true);
    } finally {
      if (mounted) setState(() => _separateDone = null);
    }
  }

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final files = widget.files;
    final single = files.length == 1;
    final total = files.fold<int>(0, (s, f) => s + f.size);
    final gallery = canSaveToGallery && files.isNotEmpty && files.every(isGalleryImage);
    final busy = _zipping || _separateDone != null || _galleryDone != null;
    final related = tools.where((t) => t.slug != widget.tool.slug && t.accept == AcceptKind.pdf).take(4);

    return Center(
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 680),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Panel(
              padding: const EdgeInsets.fromLTRB(24, 32, 24, 24),
              child: Column(
                children: [
                  TweenAnimationBuilder<double>(
                    tween: Tween(begin: 0.4, end: 1),
                    duration: const Duration(milliseconds: 450),
                    curve: Curves.elasticOut,
                    builder: (context, s, child) => Transform.scale(scale: s, child: child),
                    child: Container(
                      width: 56,
                      height: 56,
                      decoration: BoxDecoration(color: c.successSoft, shape: BoxShape.circle),
                      child: Icon(Icons.check_circle_outline, size: 30, color: c.success),
                    ),
                  ),
                  const SizedBox(height: 16),
                  Text(widget.title, style: const TextStyle(fontSize: 24, fontWeight: FontWeight.w600)),
                  if (widget.summary != null) ...[
                    const SizedBox(height: 8),
                    MutedText(widget.summary!, align: TextAlign.center),
                  ],
                  const SizedBox(height: 24),
                  if (gallery)
                    Padding(
                      padding: const EdgeInsets.only(bottom: 8),
                      child: FilledButton.icon(
                        style: FilledButton.styleFrom(minimumSize: const Size.fromHeight(50)),
                        onPressed: busy ? null : () => _saveGallery(files),
                        icon: _galleryDone != null
                            ? const SizedBox(width: 18, height: 18, child: CircularProgressIndicator(strokeWidth: 2))
                            : const Icon(Icons.photo_library_outlined),
                        label: Text(_galleryDone != null
                            ? 'Salvando ${_galleryDone! + 1 > files.length ? files.length : _galleryDone! + 1} de ${files.length}…'
                            : single
                                ? 'Salvar na galeria'
                                : 'Salvar ${files.length} imagens na galeria'),
                      ),
                    ),
                  if (single)
                    (gallery ? OutlinedButton.icon : FilledButton.icon)(
                      onPressed: busy ? null : () => _save(files.first),
                      icon: const Icon(Icons.download),
                      label: Text(gallery ? 'Salvar como arquivo' : 'Salvar arquivo'),
                    )
                  else
                    Wrap(
                      alignment: WrapAlignment.center,
                      spacing: 8,
                      runSpacing: 8,
                      children: [
                        (gallery ? OutlinedButton.icon : FilledButton.icon)(
                          onPressed: busy ? null : _saveZip,
                          icon: _zipping
                              ? const SizedBox(width: 18, height: 18, child: CircularProgressIndicator(strokeWidth: 2))
                              : const Icon(Icons.folder_zip_outlined),
                          label: const Text('Salvar tudo (.zip)'),
                        ),
                        if (canSaveToFolder)
                          OutlinedButton.icon(
                            onPressed: busy ? null : _saveSeparately,
                            icon: const Icon(Icons.file_copy_outlined),
                            label: Text(_separateDone != null
                                ? 'Salvando ${_separateDone! + 1 > files.length ? files.length : _separateDone! + 1} de ${files.length}…'
                                : 'Salvar separados'),
                          ),
                      ],
                    ),
                  const SizedBox(height: 10),
                  Text(
                    single ? '${files.first.name} · ${formatBytes(files.first.size)}' : '${files.length} arquivos · ${formatBytes(total)}',
                    style: TextStyle(fontSize: 12.5, color: c.subtle),
                    textAlign: TextAlign.center,
                  ),
                  if (_message != null) ...[
                    const SizedBox(height: 14),
                    AppAlert.text(_message!, tone: _messageIsError ? Tone.danger : Tone.success),
                    if (_savedToGallery && !_messageIsError)
                      TextButton.icon(
                        onPressed: openGallery,
                        icon: const Icon(Icons.photo_outlined, size: 18),
                        label: const Text('Abrir galeria'),
                      ),
                  ],
                  if (!single) ...[
                    const SizedBox(height: 20),
                    Container(
                      constraints: const BoxConstraints(maxHeight: 290),
                      decoration: BoxDecoration(
                        border: Border.all(color: c.border),
                        borderRadius: BorderRadius.circular(12),
                      ),
                      child: ListView.separated(
                        shrinkWrap: true,
                        itemCount: files.length,
                        separatorBuilder: (_, _) => Divider(height: 1, color: c.border),
                        itemBuilder: (context, i) => ListTile(
                          dense: true,
                          title: Text(files[i].name, overflow: TextOverflow.ellipsis),
                          subtitle: Text(formatBytes(files[i].size)),
                          trailing: Row(mainAxisSize: MainAxisSize.min, children: [
                            if (gallery)
                              IconButton(
                                tooltip: 'Salvar ${files[i].name} na galeria',
                                icon: const Icon(Icons.add_photo_alternate_outlined, size: 20),
                                onPressed: busy ? null : () => _saveGallery([files[i]]),
                              ),
                            IconButton(
                              tooltip: 'Salvar ${files[i].name}',
                              icon: const Icon(Icons.download, size: 20),
                              onPressed: () => _save(files[i]),
                            ),
                          ]),
                        ),
                      ),
                    ),
                  ],
                  const SizedBox(height: 24),
                  Divider(color: c.border),
                  const SizedBox(height: 12),
                  Wrap(
                    alignment: WrapAlignment.center,
                    spacing: 8,
                    runSpacing: 8,
                    children: [
                      if (widget.onBack != null)
                        TextButton.icon(
                          onPressed: widget.onBack,
                          icon: const Icon(Icons.arrow_back, size: 18),
                          label: const Text('Voltar e ajustar'),
                        ),
                      OutlinedButton.icon(
                        onPressed: widget.onRestart,
                        icon: const Icon(Icons.replay, size: 18),
                        label: const Text('Processar outro arquivo'),
                      ),
                    ],
                  ),
                ],
              ),
            ),
            const SizedBox(height: 20),
            Wrap(
              alignment: WrapAlignment.center,
              crossAxisAlignment: WrapCrossAlignment.center,
              children: [
                Icon(Icons.favorite, size: 16, color: c.category[CategoryId.seguranca]),
                const SizedBox(width: 6),
                MutedText('O PDFPAINEL te ajudou? '),
                InkWell(
                  onTap: () => context.go('/apoiar'),
                  child: Text('Apoie o projeto com qualquer valor.',
                      style: TextStyle(color: c.brand, fontWeight: FontWeight.w600)),
                ),
              ],
            ),
            const SizedBox(height: 32),
            MutedText('Continue com outra ferramenta'),
            const SizedBox(height: 10),
            GridView.extent(
              shrinkWrap: true,
              physics: const NeverScrollableScrollPhysics(),
              maxCrossAxisExtent: 340,
              mainAxisSpacing: 8,
              crossAxisSpacing: 8,
              childAspectRatio: 5,
              children: [
                for (final t in related)
                  Material(
                    color: c.surface,
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(12),
                      side: BorderSide(color: c.border),
                    ),
                    child: InkWell(
                      borderRadius: BorderRadius.circular(12),
                      onTap: () => context.go('/${t.slug}'),
                      child: Padding(
                        padding: const EdgeInsets.symmetric(horizontal: 10),
                        child: Row(children: [
                          ToolIconBox(t, size: 32),
                          const SizedBox(width: 10),
                          Expanded(child: Text(t.name, style: const TextStyle(fontWeight: FontWeight.w500))),
                        ]),
                      ),
                    ),
                  ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}
