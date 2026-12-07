import 'package:material_ui/material_ui.dart';
import 'package:pdfrx/pdfrx.dart';

import '../../core/errors.dart';
import '../../core/format.dart';
import '../../core/tools.dart';
import '../../pdf/pdf_ops.dart';
import '../../services/file_io.dart';
import '../theme.dart';
import '../widgets/common.dart';
import '../widgets/eager_pan.dart';
import '../widgets/page_thumb.dart';
import '../widgets/runner.dart';
import '../widgets/single_pdf_tool.dart';
import '../widgets/workspace.dart';
import 'signature_pad.dart';

// ---------------------------------------------------------------------------
// Proteger
// ---------------------------------------------------------------------------

class ProtectTool extends StatelessWidget {
  const ProtectTool(this.tool, {super.key});
  final ToolDefinition tool;

  @override
  Widget build(BuildContext context) => SinglePdfTool(
        tool: tool,
        resultTitle: 'PDF protegido',
        editor: (input, runner) => _ProtectEditor(tool: tool, input: input, runner: runner),
      );
}

String? validateNewPassword(String pw, String confirm) {
  if (pw.isEmpty) return 'Defina uma senha.';
  if (pw.length < 4) return 'A senha deve ter pelo menos 4 caracteres.';
  if (pw.length > 64) return 'A senha deve ter no máximo 64 caracteres.';
  if (!passwordPattern.hasMatch(pw)) return 'Use apenas letras sem acento, números, espaços e símbolos comuns.';
  if (pw != confirm) return 'As senhas não coincidem.';
  return null;
}

class _ProtectEditor extends StatefulWidget {
  const _ProtectEditor({required this.tool, required this.input, required this.runner});
  final ToolDefinition tool;
  final PdfInput input;
  final RunController runner;

  @override
  State<_ProtectEditor> createState() => _ProtectEditorState();
}

class _ProtectEditorState extends State<_ProtectEditor> {
  final _pw = TextEditingController();
  final _confirm = TextEditingController();

  @override
  void dispose() {
    _pw.dispose();
    _confirm.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final problem = validateNewPassword(_pw.text, _confirm.text);
    final mismatch = _confirm.text.isNotEmpty && _pw.text != _confirm.text;
    return Workspace(
      runner: widget.runner,
      actionLabel: widget.tool.actionLabel,
      disabledReason: problem,
      main: Panel(
        padding: const EdgeInsets.all(20),
        child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          PasswordField(
            label: 'Senha',
            controller: _pw,
            hint: 'De 4 a 64 caracteres. Sem acentos, para funcionar em qualquer leitor de PDF.',
            onChanged: (_) => setState(() {}),
          ),
          const SizedBox(height: 16),
          PasswordField(
            label: 'Confirme a senha',
            controller: _confirm,
            error: mismatch ? 'As senhas não coincidem.' : null,
            onChanged: (_) => setState(() {}),
          ),
        ]),
      ),
      options: [
        AppAlert.text(
          'Criptografia AES de 256 bits, feita no seu dispositivo: o arquivo e a senha não são enviados a lugar nenhum. Guarde a senha em local seguro — ela não pode ser recuperada.',
        ),
      ],
      onAction: () => widget.runner.run((ctx) async {
        final out = await protectPdf(widget.input.bytes, _pw.text);
        return RunResult(
          [OutputFile('${baseName(widget.input.name)}_protegido.pdf', out)],
          summary: 'O arquivo agora exige a senha definida para ser aberto. Guarde-a em local seguro: ela não pode ser recuperada.',
        );
      }),
    );
  }
}

// ---------------------------------------------------------------------------
// Desbloquear
// ---------------------------------------------------------------------------

class UnlockTool extends StatelessWidget {
  const UnlockTool(this.tool, {super.key});
  final ToolDefinition tool;

  static Future<String?> _check(PdfInput input) async {
    final doc = await openPdf(input.bytes).then<PdfDocument?>((d) => d, onError: (Object e) {
      if (e is PdfError && e.code == PdfErrorCode.encrypted) return null;
      throw e;
    });
    if (doc == null) return null; // exige senha: ok
    final restricted = doc.isEncrypted;
    await doc.dispose();
    return restricted
        ? null
        : 'Este PDF não está protegido — não há nada a desbloquear. Você já pode usá-lo nas demais ferramentas.';
  }

  @override
  Widget build(BuildContext context) => SinglePdfTool(
        tool: tool,
        allowEncrypted: true,
        validate: _check,
        resultTitle: 'PDF desbloqueado',
        editor: (input, runner) => _UnlockEditor(tool: tool, input: input, runner: runner),
      );
}

class _UnlockEditor extends StatefulWidget {
  const _UnlockEditor({required this.tool, required this.input, required this.runner});
  final ToolDefinition tool;
  final PdfInput input;
  final RunController runner;

  @override
  State<_UnlockEditor> createState() => _UnlockEditorState();
}

class _UnlockEditorState extends State<_UnlockEditor> {
  final _pw = TextEditingController();

  /// Sem senha para abrir: o PDF só tem restrições (impressão, cópia…).
  bool get _requires => widget.input.pageCount == 0;

  @override
  void dispose() {
    _pw.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final problem = _requires && _pw.text.isEmpty
        ? 'Informe a senha do PDF.'
        : !passwordPattern.hasMatch(_pw.text)
            ? 'A senha contém caracteres não suportados.'
            : null;
    return Workspace(
      runner: widget.runner,
      actionLabel: widget.tool.actionLabel,
      disabledReason: problem,
      main: Panel(
        padding: const EdgeInsets.all(20),
        child: _requires
            ? PasswordField(
                label: 'Senha atual do PDF',
                controller: _pw,
                hint: 'Necessária para abrir o arquivo.',
                onChanged: (_) => setState(() {}),
              )
            : AppAlert.text(
                'Este PDF abre sem senha, mas possui restrições (impressão, cópia ou edição). Elas serão removidas.',
                title: 'Senha não necessária',
              ),
      ),
      options: const [MutedText('Use esta ferramenta somente em documentos que você tem o direito de acessar. Tudo acontece no seu dispositivo.')],
      onAction: () => widget.runner.run((ctx) async {
        final out = await unlockPdf(widget.input.bytes, _pw.text);
        return RunResult(
          [OutputFile('${baseName(widget.input.name)}_desbloqueado.pdf', out)],
          summary: 'A proteção foi removida. O arquivo abre sem senha e pode ser usado nas demais ferramentas.',
        );
      }),
    );
  }
}

// ---------------------------------------------------------------------------
// Assinar
// ---------------------------------------------------------------------------

class SignTool extends StatelessWidget {
  const SignTool(this.tool, {super.key});
  final ToolDefinition tool;

  @override
  Widget build(BuildContext context) => SinglePdfTool(
        tool: tool,
        resultTitle: 'Documento assinado',
        editor: (input, runner) => _SignEditor(tool: tool, input: input, runner: runner),
      );
}

class _SignEditor extends StatefulWidget {
  const _SignEditor({required this.tool, required this.input, required this.runner});
  final ToolDefinition tool;
  final PdfInput input;
  final RunController runner;

  @override
  State<_SignEditor> createState() => _SignEditorState();
}

class _SignEditorState extends State<_SignEditor> {
  SignatureImage? _sig;
  int _page = 0;
  bool _all = false;
  double _nx = 0.55, _ny = 0.78, _nw = 0.3;

  double _nh(double pageAspect) => _sig == null ? 0.08 : (_nw * pageAspect) / _sig!.aspect;

  void _constrain(double pageAspect) {
    _nw = _nw.clamp(0.05, 1.0);
    _nx = _nx.clamp(0.0, 1 - _nw);
    _ny = _ny.clamp(0.0, (1 - _nh(pageAspect)).clamp(0.0, 1.0));
  }

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final n = widget.input.pageCount;
    return PdfDocHolder(
      bytes: widget.input.bytes,
      builder: (context, doc) {
        final page = doc?.pages[_page];
        final aspect = page == null ? 1 / 1.4142 : page.width / page.height;
        return Workspace(
          runner: widget.runner,
          actionLabel: widget.tool.actionLabel,
          disabledReason: _sig == null ? 'Crie sua assinatura primeiro.' : null,
          main: Panel(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Row(children: [
                  Expanded(
                    child: Text(_sig != null ? 'Arraste a assinatura para posicioná-la' : 'Crie sua assinatura no painel de opções',
                        style: const TextStyle(fontWeight: FontWeight.w500)),
                  ),
                  IconButton(
                    tooltip: 'Página anterior',
                    onPressed: _page > 0 ? () => setState(() => _page--) : null,
                    icon: const Icon(Icons.chevron_left),
                  ),
                  Text('${_page + 1} / $n'),
                  IconButton(
                    tooltip: 'Próxima página',
                    onPressed: _page < n - 1 ? () => setState(() => _page++) : null,
                    icon: const Icon(Icons.chevron_right),
                  ),
                ]),
                const SizedBox(height: 8),
                Container(
                  padding: const EdgeInsets.all(12),
                  decoration: BoxDecoration(color: c.surface2, borderRadius: BorderRadius.circular(10)),
                  child: LayoutBuilder(builder: (context, box) {
                    final maxH = MediaQuery.sizeOf(context).height - 220;
                    final w = (box.maxWidth).clamp(0.0, maxH * aspect).toDouble();
                    final h = w / aspect;
                    final nh = _nh(aspect);
                    return Center(
                      child: SizedBox(
                        width: w,
                        height: h,
                        child: Stack(children: [
                          Positioned.fill(
                            child: DecoratedBox(
                              decoration: BoxDecoration(color: Colors.white, boxShadow: [BoxShadow(color: Colors.black.withValues(alpha: 0.2), blurRadius: 4)]),
                              child: doc == null ? null : PdfPageView(document: doc, pageNumber: _page + 1),
                            ),
                          ),
                          if (_sig != null)
                            Positioned(
                              left: _nx * w,
                              top: _ny * h,
                              width: _nw * w,
                              height: nh * h,
                              child: EagerPan(
                                onUpdate: (d) => setState(() {
                                  _nx += d.delta.dx / w;
                                  _ny += d.delta.dy / h;
                                  _constrain(aspect);
                                }),
                                child: MouseRegion(
                                  cursor: SystemMouseCursors.move,
                                  child: Stack(clipBehavior: Clip.none, children: [
                                    Positioned.fill(
                                      child: DecoratedBox(
                                        decoration: BoxDecoration(border: Border.all(color: c.brand, width: 1.5)),
                                        child: Image.memory(_sig!.png, fit: BoxFit.fill, gaplessPlayback: true),
                                      ),
                                    ),
                                    Positioned(
                                      right: -10,
                                      bottom: -10,
                                      child: EagerPan(
                                        onUpdate: (d) => setState(() {
                                          _nw += d.delta.dx / w;
                                          _constrain(aspect);
                                        }),
                                        child: MouseRegion(
                                          cursor: SystemMouseCursors.resizeDownRight,
                                          child: Container(
                                            width: 20,
                                            height: 20,
                                            decoration: BoxDecoration(
                                              color: c.brand,
                                              shape: BoxShape.circle,
                                              border: Border.all(color: Colors.white, width: 2),
                                            ),
                                          ),
                                        ),
                                      ),
                                    ),
                                  ]),
                                ),
                              ),
                            ),
                        ]),
                      ),
                    );
                  }),
                ),
                if (_sig != null) ...[
                  const SizedBox(height: 8),
                  SliderField(
                    label: 'Tamanho da assinatura',
                    value: (_nw * 100).roundToDouble(),
                    min: 5,
                    max: 100,
                    onChanged: (v) => setState(() {
                      _nw = v / 100;
                      _constrain(aspect);
                    }),
                    format: (v) => '${v.round()}% da largura',
                  ),
                ],
              ],
            ),
          ),
          options: [
            SignaturePad(onChanged: (s) => setState(() {
                  _sig = s;
                  _constrain(aspect);
                })),
            OptionGroup(title: 'Aplicar em', children: [
              Segmented<bool>(
                label: 'Páginas',
                value: _all,
                onChanged: (v) => setState(() => _all = v),
                options: [SegmentOption(false, 'Página ${_page + 1}'), const SegmentOption(true, 'Todas')],
              ),
            ]),
            const MutedText('Assinatura visual (imagem). Não substitui assinatura digital com certificado ICP-Brasil.', size: 12.5),
          ],
          onAction: () => widget.runner.run((ctx) async {
            final sig = _sig!;
            final pages = _all ? [for (var i = 0; i < n; i++) i] : [_page];
            final out = await stampImage(widget.input.bytes, sig.png, [
              for (final p in pages) SignaturePlacement(pageIndex: p, nx: _nx, ny: _ny, nw: _nw),
            ]);
            return RunResult([OutputFile('${baseName(widget.input.name)}_assinado.pdf', out)],
                summary: 'Assinatura inserida em ${plural(pages.length, 'página', 'páginas')}.');
          }),
        );
      },
    );
  }
}
