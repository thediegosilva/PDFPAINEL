import 'dart:typed_data';

import 'package:cross_file/cross_file.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/errors.dart';
import '../../core/files.dart';
import '../../core/format.dart';
import '../../core/tools.dart';
import '../../pdf/pdf_ops.dart';
import '../theme.dart';
import 'common.dart';
import 'dropzone.dart';
import 'result_view.dart';
import 'runner.dart';

class PdfInput {
  const PdfInput({required this.name, required this.bytes, required this.pageCount});
  final String name;
  final Uint8List bytes;

  /// 0 quando o PDF está protegido e não pôde ser aberto.
  final int pageCount;

  int get size => bytes.length;
}

/// Fluxo padrão de ferramentas com um PDF de entrada:
/// seleção → configuração (editor) → resultado.
/// O editor permanece montado (oculto) na tela de resultado, preservando os
/// ajustes quando o usuário toca em "Voltar e ajustar".
class SinglePdfTool extends StatefulWidget {
  const SinglePdfTool({
    super.key,
    required this.tool,
    required this.editor,
    this.resultTitle,
    this.zipName,
    this.maxMb = localMaxMb,
    this.allowEncrypted = false,
    this.validate,
  });

  final ToolDefinition tool;
  final Widget Function(PdfInput input, RunController runner) editor;
  final String? resultTitle;
  final String Function(PdfInput input)? zipName;
  final int maxMb;
  final bool allowEncrypted;

  /// Validação extra após carregar o arquivo; retorna mensagem de erro ou null.
  final Future<String?> Function(PdfInput input)? validate;

  @override
  State<SinglePdfTool> createState() => _SinglePdfToolState();
}

class _SinglePdfToolState extends State<SinglePdfTool> {
  final _runner = RunController();
  PdfInput? _input;
  String? _error;
  bool _loading = false;
  int _generation = 0;

  @override
  void dispose() {
    _runner.dispose();
    super.dispose();
  }

  Future<void> _select(List<XFile> files) async {
    if (files.isEmpty) return;
    final file = files.first;
    _runner.reset();
    setState(() {
      _error = null;
      _loading = true;
    });
    try {
      final len = await file.length();
      if (len > widget.maxMb * 1024 * 1024) {
        throw PdfError(PdfErrorCode.tooLarge, 'O arquivo tem ${formatBytes(len)}. O limite é ${widget.maxMb} MB.');
      }
      final bytes = await file.readAsBytes();
      if (sniffBytes(bytes, file.name) != SniffedKind.pdf) {
        throw PdfError(PdfErrorCode.invalidPdf, '“${file.name}” não é um PDF válido.');
      }
      var pageCount = 0;
      try {
        pageCount = await getPageCount(bytes);
      } on PdfError catch (e) {
        if (!(widget.allowEncrypted && e.code == PdfErrorCode.encrypted)) rethrow;
      }
      setState(() {
        _input = PdfInput(name: file.name, bytes: bytes, pageCount: pageCount);
        _generation++;
      });
    } catch (e) {
      setState(() => _error = toUserMessage(e));
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  void _restart() {
    _runner.reset();
    setState(() {
      _input = null;
      _error = null;
    });
  }

  @override
  Widget build(BuildContext context) {
    final input = _input;
    if (input == null) {
      return Dropzone(
        accept: AcceptKind.pdf,
        multiple: false,
        maxMb: widget.maxMb,
        loading: _loading,
        error: _error,
        onFiles: _select,
      );
    }
    return ListenableBuilder(
      listenable: _runner,
      builder: (context, _) {
        final result = _runner.result;
        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            if (result != null)
              ResultView(
                tool: widget.tool,
                files: result.files,
                title: widget.resultTitle ?? 'Pronto!',
                summary: result.summary,
                zipName: widget.zipName == null ? null : () => widget.zipName!(input),
                onRestart: _restart,
                onBack: _runner.clearResult,
              ),
            Visibility(
              visible: result == null,
              maintainState: true,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  FileHeader(name: input.name, size: input.size, pageCount: input.pageCount, onChange: _restart),
                  LargeFileNotice(bytes: input.size, local: widget.tool.isLocal),
                  const SizedBox(height: 16),
                  _ValidatedEditor(
                    key: ValueKey(_generation),
                    input: input,
                    validate: widget.validate,
                    child: widget.editor(input, _runner),
                  ),
                ],
              ),
            ),
          ],
        );
      },
    );
  }
}

class _ValidatedEditor extends StatefulWidget {
  const _ValidatedEditor({super.key, required this.input, required this.validate, required this.child});
  final PdfInput input;
  final Future<String?> Function(PdfInput)? validate;
  final Widget child;

  @override
  State<_ValidatedEditor> createState() => _ValidatedEditorState();
}

class _ValidatedEditorState extends State<_ValidatedEditor> {
  late bool _checked = widget.validate == null;
  String? _error;

  @override
  void initState() {
    super.initState();
    final v = widget.validate;
    if (v != null) {
      v(widget.input).then(
        (e) => mounted ? setState(() { _checked = true; _error = e; }) : null,
        onError: (_) => mounted ? setState(() { _checked = true; _error = 'Não foi possível analisar o arquivo.'; }) : null,
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    if (!_checked) return const CenteredSpinner(label: 'Analisando arquivo…');
    if (_error != null) return AppAlert.text(_error!, tone: Tone.warning);
    return widget.child;
  }
}

class FileHeader extends StatelessWidget {
  const FileHeader({super.key, required this.name, required this.size, this.pageCount = 0, required this.onChange, this.icon = Icons.picture_as_pdf_outlined});

  final String name;
  final int size;
  final int pageCount;
  final VoidCallback onChange;
  final IconData icon;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    return Panel(
      child: Row(
        children: [
          Container(
            width: 40,
            height: 40,
            decoration: BoxDecoration(color: c.surface2, borderRadius: BorderRadius.circular(12)),
            child: Icon(icon, color: c.muted, size: 22),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(name, overflow: TextOverflow.ellipsis, style: const TextStyle(fontWeight: FontWeight.w500)),
                Text(
                  [if (pageCount > 0) plural(pageCount, 'página', 'páginas'), formatBytes(size)].join(' · '),
                  style: TextStyle(fontSize: 12.5, color: c.muted),
                ),
              ],
            ),
          ),
          TextButton(onPressed: onChange, child: const Text('Trocar')),
        ],
      ),
    );
  }
}

/// Aviso não bloqueante para arquivos grandes.
class LargeFileNotice extends StatelessWidget {
  const LargeFileNotice({super.key, required this.bytes, this.local = true});
  final int bytes;
  final bool local;

  @override
  Widget build(BuildContext context) {
    if (bytes <= largeFileMb * 1024 * 1024) return const SizedBox.shrink();
    return Padding(
      padding: const EdgeInsets.only(top: 16),
      child: AppAlert.text(
        local
            ? 'O processamento acontece no seu dispositivo e pode levar alguns minutos e usar bastante memória. No celular, prefira arquivos menores.'
            : 'O envio e o processamento podem levar vários minutos, dependendo da sua conexão. Mantenha o app aberto até o fim.',
        tone: Tone.warning,
        title: 'Arquivo grande (${formatBytes(bytes)})',
      ),
    );
  }
}
