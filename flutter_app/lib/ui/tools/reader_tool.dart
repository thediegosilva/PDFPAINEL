import 'dart:typed_data';

import 'package:cross_file/cross_file.dart';
import 'package:material_ui/material_ui.dart';
import 'package:pdfrx/pdfrx.dart';

import '../../core/files.dart';
import '../../core/format.dart';
import '../../core/tools.dart';
import '../layout.dart';
import '../theme.dart';
import '../widgets/common.dart';
import '../widgets/dropzone.dart';

/// "Ler PDF": escolhe o arquivo e abre o leitor em tela cheia.
class ReaderTool extends StatefulWidget {
  const ReaderTool(this.tool, {super.key});
  final ToolDefinition tool;

  @override
  State<ReaderTool> createState() => _ReaderToolState();
}

class _ReaderToolState extends State<ReaderTool> {
  bool _loading = false;
  String? _error;
  (String, Uint8List)? _last;

  Future<void> _open(List<XFile> files) async {
    if (files.isEmpty) return;
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final f = files.first;
      final bytes = await f.readAsBytes();
      if (sniffBytes(bytes, f.name) != SniffedKind.pdf) {
        setState(() => _error = '“${f.name}” não é um PDF válido.');
        return;
      }
      _last = (f.name, bytes);
      if (mounted) await _show();
    } catch (_) {
      setState(() => _error = 'Não foi possível abrir o arquivo.');
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  Future<void> _show() async {
    final (name, bytes) = _last!;
    await Navigator.of(context, rootNavigator: true).push(
      MaterialPageRoute<void>(builder: (_) => PdfReaderScreen(name: name, bytes: bytes)),
    );
  }

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      if (_last != null) ...[
        Panel(
          padding: EdgeInsets.zero,
          child: ListTile(
            leading: Icon(Icons.menu_book_outlined, color: c.category[CategoryId.leitura]),
            title: Text(_last!.$1, maxLines: 1, overflow: TextOverflow.ellipsis),
            subtitle: Text('Continuar lendo · ${formatBytes(_last!.$2.length)}'),
            trailing: const Icon(Icons.chevron_right),
            onTap: _show,
          ),
        ),
        const SizedBox(height: 12),
      ],
      Dropzone(
        accept: AcceptKind.pdf,
        multiple: false,
        onFiles: _open,
        loading: _loading,
        error: _error,
        maxMb: localMaxMb,
      ),
    ]);
  }
}

/// Leitor em tela cheia: rolagem contínua, pinça/zoom, busca e ir para página.
class PdfReaderScreen extends StatefulWidget {
  const PdfReaderScreen({super.key, required this.name, required this.bytes});
  final String name;
  final Uint8List bytes;

  @override
  State<PdfReaderScreen> createState() => _PdfReaderScreenState();
}

class _PdfReaderScreenState extends State<PdfReaderScreen> {
  final _ctrl = PdfViewerController();
  late final _searcher = PdfTextSearcher(_ctrl);
  final _query = TextEditingController();
  int? _page;
  int _count = 0;
  bool _searching = false;
  bool _passwordCancelled = false;

  @override
  void initState() {
    super.initState();
    _searcher.addListener(_refresh);
  }

  void _refresh() {
    if (mounted) setState(() {});
  }

  @override
  void dispose() {
    _searcher.dispose();
    _query.dispose();
    super.dispose();
  }

  Future<String?> _askPassword() async {
    if (_passwordCancelled || !mounted) return null;
    final ctrl = TextEditingController();
    final pw = await showDialog<String>(
      context: context,
      barrierDismissible: false,
      builder: (ctx) => AlertDialog(
        title: const Text('PDF protegido'),
        content: Column(mainAxisSize: MainAxisSize.min, children: [
          const MutedText('Digite a senha para abrir este documento.'),
          const SizedBox(height: 12),
          PasswordField(label: 'Senha', controller: ctrl),
        ]),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('Cancelar')),
          FilledButton(onPressed: () => Navigator.pop(ctx, ctrl.text), child: const Text('Abrir')),
        ],
      ),
    );
    ctrl.dispose();
    if (pw == null) _passwordCancelled = true;
    return pw;
  }

  Future<void> _goToPageDialog() async {
    if (_count == 0) return;
    final ctrl = TextEditingController(text: '${_page ?? 1}');
    final n = await showDialog<int>(
      context: context,
      builder: (ctx) {
        void submit() => Navigator.pop(ctx, int.tryParse(ctrl.text.trim()));
        return AlertDialog(
          title: const Text('Ir para a página'),
          content: TextField(
            controller: ctrl,
            autofocus: true,
            keyboardType: TextInputType.number,
            decoration: InputDecoration(helperText: 'De 1 a $_count'),
            onSubmitted: (_) => submit(),
          ),
          actions: [
            TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('Cancelar')),
            FilledButton(onPressed: submit, child: const Text('Ir')),
          ],
        );
      },
    );
    ctrl.dispose();
    if (n != null && _ctrl.isReady) await _ctrl.goToPage(pageNumber: n.clamp(1, _count));
  }

  void _closeSearch() {
    _searcher.resetTextSearch();
    _query.clear();
    setState(() => _searching = false);
  }

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final compact = sizeClassOf(context) == SizeClass.compact;
    final matches = _searcher.matches.length;
    final idx = _searcher.currentIndex;
    final ready = _count > 0;

    return Scaffold(
      backgroundColor: c.bg,
      appBar: AppBar(
        backgroundColor: c.surface,
        surfaceTintColor: Colors.transparent,
        leading: IconButton(
          tooltip: _searching ? 'Fechar busca' : 'Fechar leitor',
          icon: Icon(_searching ? Icons.arrow_back : Icons.close),
          onPressed: _searching ? _closeSearch : () => Navigator.pop(context),
        ),
        titleSpacing: 0,
        title: _searching
            ? TextField(
                controller: _query,
                autofocus: true,
                textInputAction: TextInputAction.search,
                decoration: const InputDecoration(
                  hintText: 'Buscar no documento…',
                  border: InputBorder.none,
                  enabledBorder: InputBorder.none,
                  focusedBorder: InputBorder.none,
                  filled: false,
                ),
                onChanged: (v) => v.trim().isEmpty ? _searcher.resetTextSearch() : _searcher.startTextSearch(v.trim()),
              )
            : Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text(baseName(widget.name), maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w600)),
                if (ready) Text('${plural(_count, 'página', 'páginas')}', style: TextStyle(fontSize: 12, color: c.muted)),
              ]),
        actions: [
          if (_searching) ...[
            if (_query.text.trim().isNotEmpty)
              Center(
                child: Text(
                  _searcher.isSearching && matches == 0 ? '…' : (matches == 0 ? '0' : '${(idx ?? 0) + 1}/$matches'),
                  style: TextStyle(color: c.muted, fontSize: 13),
                ),
              ),
            IconButton(tooltip: 'Anterior', icon: const Icon(Icons.keyboard_arrow_up), onPressed: matches == 0 ? null : _searcher.goToPrevMatch),
            IconButton(tooltip: 'Próximo', icon: const Icon(Icons.keyboard_arrow_down), onPressed: matches == 0 ? null : _searcher.goToNextMatch),
          ] else if (ready)
            IconButton(tooltip: 'Buscar no documento', icon: const Icon(Icons.search), onPressed: () => setState(() => _searching = true)),
          const SizedBox(width: 4),
        ],
      ),
      body: PdfViewer.data(
        widget.bytes,
        sourceName: widget.name,
        controller: _ctrl,
        passwordProvider: _askPassword,
        params: PdfViewerParams(
          backgroundColor: Theme.of(context).brightness == Brightness.dark ? const Color(0xFF05080D) : const Color(0xFFDDE1E7),
          pagePaintCallbacks: [_searcher.pageTextMatchPaintCallback],
          onViewerReady: (doc, ctrl) => setState(() {
            _count = doc.pages.length;
            _page = ctrl.pageNumber ?? 1;
          }),
          onPageChanged: (n) => setState(() => _page = n),
          errorBannerBuilder: (context, error, stack, ref) => Center(
            child: Padding(
              padding: const EdgeInsets.all(24),
              child: AppAlert.text(
                _passwordCancelled ? 'O documento é protegido por senha.' : 'Não foi possível abrir este PDF.',
                tone: Tone.danger,
              ),
            ),
          ),
          viewerOverlayBuilder: (context, size, handleLinkTap) => [
            PdfViewerScrollThumb(
              controller: _ctrl,
              thumbSize: const Size(44, 28),
              thumbBuilder: (context, thumbSize, pageNumber, controller) => Container(
                decoration: BoxDecoration(color: Colors.black.withValues(alpha: 0.65), borderRadius: BorderRadius.circular(6)),
                alignment: Alignment.center,
                child: Text('${pageNumber ?? ''}', style: const TextStyle(color: Colors.white, fontSize: 12, fontWeight: FontWeight.w600)),
              ),
            ),
          ],
        ),
      ),
      bottomNavigationBar: !ready
          ? null
          : Material(
              color: c.surface,
              child: SafeArea(
                top: false,
                child: SizedBox(
                  height: 56,
                  child: Row(children: [
                    const SizedBox(width: 4),
                    IconButton(
                      tooltip: 'Página anterior',
                      icon: const Icon(Icons.chevron_left),
                      onPressed: (_page ?? 1) <= 1 ? null : () => _ctrl.goToPage(pageNumber: (_page ?? 1) - 1),
                    ),
                    Expanded(
                      child: TextButton(
                        onPressed: _goToPageDialog,
                        child: Text('Página ${_page ?? 1} de $_count', style: const TextStyle(fontWeight: FontWeight.w600)),
                      ),
                    ),
                    IconButton(
                      tooltip: 'Próxima página',
                      icon: const Icon(Icons.chevron_right),
                      onPressed: (_page ?? 1) >= _count ? null : () => _ctrl.goToPage(pageNumber: (_page ?? 1) + 1),
                    ),
                    if (!compact) const VerticalDivider(indent: 14, endIndent: 14),
                    IconButton(tooltip: 'Diminuir zoom', icon: const Icon(Icons.zoom_out), onPressed: () => _ctrl.zoomDown()),
                    IconButton(tooltip: 'Aumentar zoom', icon: const Icon(Icons.zoom_in), onPressed: () => _ctrl.zoomUp()),
                    const SizedBox(width: 4),
                  ]),
                ),
              ),
            ),
    );
  }
}
