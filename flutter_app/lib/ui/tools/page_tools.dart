import 'dart:convert';

import 'package:material_ui/material_ui.dart';

import '../../core/errors.dart';
import '../../core/format.dart';
import '../../core/ranges.dart';
import '../../core/tools.dart';
import '../../pdf/images.dart';
import '../../pdf/pdf_ops.dart';
import '../../services/file_io.dart';
import '../theme.dart';
import '../widgets/common.dart';
import '../widgets/page_grid.dart';
import '../widgets/page_thumb.dart';
import '../widgets/runner.dart';
import '../widgets/single_pdf_tool.dart';
import '../widgets/sortable_grid.dart';
import '../widgets/workspace.dart';

// ---------------------------------------------------------------------------
// Dividir
// ---------------------------------------------------------------------------

class SplitTool extends StatelessWidget {
  const SplitTool(this.tool, {super.key});
  final ToolDefinition tool;

  @override
  Widget build(BuildContext context) => SinglePdfTool(
        tool: tool,
        zipName: (i) => '${baseName(i.name)}_dividido.zip',
        editor: (input, runner) => _SplitEditor(tool: tool, input: input, runner: runner),
      );
}

enum _SplitMode { ranges, every, all }

class _SplitEditor extends StatefulWidget {
  const _SplitEditor({required this.tool, required this.input, required this.runner});
  final ToolDefinition tool;
  final PdfInput input;
  final RunController runner;

  @override
  State<_SplitEditor> createState() => _SplitEditorState();
}

class _SplitEditorState extends State<_SplitEditor> {
  late final int n = widget.input.pageCount;
  late _SplitMode _mode = n > 1 ? _SplitMode.ranges : _SplitMode.all;
  late final _ranges = TextEditingController(
    text: n > 1 ? '1-${(n / 2).ceil()}, ${(n / 2).ceil() + 1}-$n' : '1',
  );
  late int _every = n < 2 ? n : 2;

  @override
  void dispose() {
    _ranges.dispose();
    super.dispose();
  }

  (List<List<int>>, String?) _plan() {
    try {
      return switch (_mode) {
        _SplitMode.all => (groupsEvery(n, 1), null),
        _SplitMode.every => (groupsEvery(n, _every), null),
        _SplitMode.ranges => (parseRangeGroups(_ranges.text, n), null),
      };
    } on PdfError catch (e) {
      return (<List<int>>[], e.message);
    }
  }

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final (groups, error) = _plan();
    final base = baseName(widget.input.name);
    return PdfDocHolder(
      bytes: widget.input.bytes,
      builder: (context, doc) => Workspace(
        runner: widget.runner,
        actionLabel: widget.tool.actionLabel,
        disabledReason: error,
        cancellable: true,
        main: Panel(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text(error != null ? 'Prévia indisponível' : 'Prévia: ${plural(groups.length, 'arquivo', 'arquivos')}',
                  style: const TextStyle(fontWeight: FontWeight.w500)),
              const SizedBox(height: 12),
              GridView.builder(
                shrinkWrap: true,
                physics: const NeverScrollableScrollPhysics(),
                gridDelegate: const SliverGridDelegateWithMaxCrossAxisExtent(
                  maxCrossAxisExtent: 260,
                  mainAxisExtent: 150,
                  mainAxisSpacing: 12,
                  crossAxisSpacing: 12,
                ),
                itemCount: groups.length > 60 ? 60 : groups.length,
                itemBuilder: (context, k) {
                  final g = groups[k];
                  return Container(
                    padding: const EdgeInsets.all(10),
                    decoration: BoxDecoration(
                      color: c.surface2,
                      borderRadius: BorderRadius.circular(12),
                      border: Border.all(color: c.border),
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Expanded(
                          child: Row(children: [
                            SizedBox(width: 56, child: PageThumb(doc: doc, pageNumber: g.first + 1)),
                            if (g.length > 1) ...[
                              Padding(padding: const EdgeInsets.all(4), child: Text('…', style: TextStyle(color: c.subtle))),
                              SizedBox(width: 56, child: PageThumb(doc: doc, pageNumber: g.last + 1)),
                            ],
                          ]),
                        ),
                        const SizedBox(height: 6),
                        Text('Arquivo ${k + 1}', style: const TextStyle(fontSize: 12.5, fontWeight: FontWeight.w500)),
                        Text(
                          '${g.length == 1 ? 'Página ${g.first + 1}' : 'Páginas ${formatRange(g)}'} · ${plural(g.length, 'pág.', 'págs.')}',
                          style: TextStyle(fontSize: 12, color: c.muted),
                          overflow: TextOverflow.ellipsis,
                        ),
                      ],
                    ),
                  );
                },
              ),
              if (groups.length > 60) ...[
                const SizedBox(height: 12),
                MutedText('… e mais ${groups.length - 60} arquivos.', size: 12.5),
              ],
            ],
          ),
        ),
        options: [
          OptionGroup(title: 'Modo de divisão', children: [
            Segmented<_SplitMode>(
              label: 'Como dividir',
              vertical: true,
              value: _mode,
              onChanged: (v) => setState(() => _mode = v),
              options: const [
                SegmentOption(_SplitMode.ranges, 'Por intervalos', description: 'Cada intervalo vira um arquivo.'),
                SegmentOption(_SplitMode.every, 'A cada N páginas', description: 'Blocos de tamanho fixo.'),
                SegmentOption(_SplitMode.all, 'Todas as páginas', description: 'Um arquivo por página.'),
              ],
            ),
            if (_mode == _SplitMode.ranges)
              TextFieldBox(
                label: 'Intervalos',
                controller: _ranges,
                hint: 'Separe com vírgulas. Ex.: 1-3, 4-6, 7',
                error: error,
                onChanged: (_) => setState(() {}),
              ),
            if (_mode == _SplitMode.every)
              NumberField(label: 'Páginas por arquivo', value: _every, min: 1, max: n, onChanged: (v) => setState(() => _every = v)),
          ]),
        ],
        onAction: () => widget.runner.run((ctx) async {
          final outs = await splitByGroups(
            widget.input.bytes,
            groups,
            onProgress: (d, t) => ctx.setProgress(d / t, 'Gerando arquivo ${d + 1} de $t…'),
            isCancelled: () => ctx.cancelled,
          );
          return RunResult(
            [
              for (var k = 0; k < outs.length; k++)
                OutputFile(
                  '${base}_${groups[k].length == 1 ? 'pagina-${groups[k].first + 1}' : 'paginas-${groups[k].first + 1}-${groups[k].last + 1}'}.pdf',
                  outs[k],
                ),
            ],
            summary: '${plural(outs.length, 'arquivo gerado', 'arquivos gerados')}.',
          );
        }),
      ),
    );
  }
}

// ---------------------------------------------------------------------------
// Remover / Extrair
// ---------------------------------------------------------------------------

class RemovePagesTool extends StatelessWidget {
  const RemovePagesTool(this.tool, {super.key});
  final ToolDefinition tool;

  @override
  Widget build(BuildContext context) => SinglePdfTool(
        tool: tool,
        editor: (input, runner) => _SelectEditor(
          input: input,
          runner: runner,
          danger: true,
          label: 'Páginas a remover',
          initial: const {},
          builder: (selected, setSel) {
            final n = input.pageCount;
            return (
              options: [
                MutedText(selected.isEmpty
                    ? 'Selecione as páginas que deseja excluir.'
                    : '${plural(selected.length, 'página será removida', 'páginas serão removidas')}; ${plural(n - selected.length, 'permanece', 'permanecem')}.'),
              ],
              disabled: selected.isEmpty
                  ? 'Selecione ao menos uma página.'
                  : selected.length == n
                      ? 'Mantenha pelo menos uma página no documento.'
                      : null,
              action: () => runner.run((ctx) async {
                final out = await removePages(input.bytes, selected.toList()..sort());
                return RunResult(
                  [OutputFile('${baseName(input.name)}_editado.pdf', out)],
                  summary:
                      '${plural(selected.length, 'página removida', 'páginas removidas')}. O novo PDF tem ${plural(n - selected.length, 'página', 'páginas')}.',
                );
              }),
            );
          },
          actionLabel: tool.actionLabel,
        ),
      );
}

class ExtractPagesTool extends StatelessWidget {
  const ExtractPagesTool(this.tool, {super.key});
  final ToolDefinition tool;

  @override
  Widget build(BuildContext context) => SinglePdfTool(
        tool: tool,
        zipName: (i) => '${baseName(i.name)}_paginas.zip',
        editor: (input, runner) => _ExtractEditor(tool: tool, input: input, runner: runner),
      );
}

class _ExtractEditor extends StatefulWidget {
  const _ExtractEditor({required this.tool, required this.input, required this.runner});
  final ToolDefinition tool;
  final PdfInput input;
  final RunController runner;

  @override
  State<_ExtractEditor> createState() => _ExtractEditorState();
}

class _ExtractEditorState extends State<_ExtractEditor> {
  bool _separate = false;

  @override
  Widget build(BuildContext context) {
    final input = widget.input;
    final base = baseName(input.name);
    return _SelectEditor(
      input: input,
      runner: widget.runner,
      label: 'Páginas a extrair',
      initial: const {},
      actionLabel: widget.tool.actionLabel,
      builder: (selected, _) => (
        options: [
          Segmented<bool>(
            label: 'Resultado',
            vertical: true,
            value: _separate,
            onChanged: (v) => setState(() => _separate = v),
            options: const [
              SegmentOption(false, 'Um único PDF', description: 'Todas as páginas selecionadas juntas.'),
              SegmentOption(true, 'Um PDF por página', description: 'Salvos juntos em um ZIP ou separados.'),
            ],
          ),
        ],
        disabled: selected.isEmpty ? 'Selecione ao menos uma página.' : null,
        action: () => widget.runner.run((ctx) async {
          final pages = selected.toList()..sort();
          if (_separate) {
            final outs = await splitByGroups(input.bytes, [for (final p in pages) [p]],
                onProgress: (d, t) => ctx.setProgress(d / t), isCancelled: () => ctx.cancelled);
            return RunResult(
              [for (var k = 0; k < outs.length; k++) OutputFile('${base}_pagina-${pages[k] + 1}.pdf', outs[k])],
              summary: '${plural(outs.length, 'arquivo gerado', 'arquivos gerados')}, um por página.',
            );
          }
          final out = await extractPages(input.bytes, pages);
          return RunResult([OutputFile('${base}_extraido.pdf', out)],
              summary: 'Novo PDF com ${plural(pages.length, 'página', 'páginas')}.');
        }),
      ),
    );
  }
}

typedef _SelectSpec = ({List<Widget> options, String? disabled, VoidCallback action});

/// Editor genérico: grade de seleção de páginas + opções.
class _SelectEditor extends StatefulWidget {
  const _SelectEditor({
    required this.input,
    required this.runner,
    required this.label,
    required this.initial,
    required this.builder,
    required this.actionLabel,
    this.danger = false,
    this.cancellable = false,
  });

  final PdfInput input;
  final RunController runner;
  final String label;
  final Set<int> initial;
  final bool danger;
  final String actionLabel;
  final bool cancellable;
  final _SelectSpec Function(Set<int> selected, ValueChanged<Set<int>> setSelected) builder;

  @override
  State<_SelectEditor> createState() => _SelectEditorState();
}

class _SelectEditorState extends State<_SelectEditor> {
  late Set<int> _selected = widget.initial;

  @override
  Widget build(BuildContext context) {
    void setSel(Set<int> s) => setState(() => _selected = s);
    final spec = widget.builder(_selected, setSel);
    return PdfDocHolder(
      bytes: widget.input.bytes,
      builder: (context, doc) => Workspace(
        runner: widget.runner,
        actionLabel: widget.actionLabel,
        disabledReason: spec.disabled,
        cancellable: widget.cancellable,
        onAction: spec.action,
        options: spec.options,
        main: PageGrid(
          doc: doc,
          pageCount: widget.input.pageCount,
          selected: _selected,
          onChanged: setSel,
          danger: widget.danger,
          selectionLabel: widget.label,
        ),
      ),
    );
  }
}

// ---------------------------------------------------------------------------
// Girar
// ---------------------------------------------------------------------------

class RotateTool extends StatelessWidget {
  const RotateTool(this.tool, {super.key});
  final ToolDefinition tool;

  @override
  Widget build(BuildContext context) => SinglePdfTool(
        tool: tool,
        editor: (input, runner) => _RotateEditor(tool: tool, input: input, runner: runner),
      );
}

class _RotateEditor extends StatefulWidget {
  const _RotateEditor({required this.tool, required this.input, required this.runner});
  final ToolDefinition tool;
  final PdfInput input;
  final RunController runner;

  @override
  State<_RotateEditor> createState() => _RotateEditorState();
}

class _RotateEditorState extends State<_RotateEditor> {
  int _angle = 90;
  bool _all = true;
  Set<int> _selected = {};

  @override
  Widget build(BuildContext context) {
    final n = widget.input.pageCount;
    final effective = _all ? {for (var i = 0; i < n; i++) i} : _selected;
    return PdfDocHolder(
      bytes: widget.input.bytes,
      builder: (context, doc) => Workspace(
        runner: widget.runner,
        actionLabel: widget.tool.actionLabel,
        disabledReason: effective.isEmpty ? 'Selecione ao menos uma página.' : null,
        main: PageGrid(
          doc: doc,
          pageCount: n,
          selected: effective,
          selectionLabel: 'Páginas a girar',
          onChanged: (s) => setState(() {
            _all = false;
            _selected = s;
          }),
          rotationFor: (i) => effective.contains(i) ? _angle : 0,
        ),
        options: [
          OptionGroup(title: 'Ângulo', children: [
            Segmented<int>(
              label: 'Direção da rotação',
              value: _angle,
              onChanged: (v) => setState(() => _angle = v),
              options: const [
                SegmentOption(270, '90° esq.', icon: Icons.rotate_left),
                SegmentOption(90, '90° dir.', icon: Icons.rotate_right),
                SegmentOption(180, '180°'),
              ],
            ),
          ]),
          Segmented<bool>(
            label: 'Aplicar em',
            value: _all,
            onChanged: (v) => setState(() => _all = v),
            options: const [SegmentOption(true, 'Todas as páginas'), SegmentOption(false, 'Selecionadas')],
          ),
        ],
        onAction: () => widget.runner.run((ctx) async {
          final pages = effective.toList()..sort();
          final out = await rotatePages(widget.input.bytes, _angle, pages);
          return RunResult(
            [OutputFile('${baseName(widget.input.name)}_girado.pdf', out)],
            summary: '${plural(pages.length, 'página girada', 'páginas giradas')} em ${_angle == 270 ? '-90' : _angle}°.',
          );
        }),
      ),
    );
  }
}

// ---------------------------------------------------------------------------
// Organizar
// ---------------------------------------------------------------------------

class OrganizeTool extends StatelessWidget {
  const OrganizeTool(this.tool, {super.key});
  final ToolDefinition tool;

  @override
  Widget build(BuildContext context) => SinglePdfTool(
        tool: tool,
        editor: (input, runner) => _OrganizeEditor(tool: tool, input: input, runner: runner),
      );
}

class _PageItem {
  const _PageItem(this.index, [this.rotate = 0]);
  final int index;
  final int rotate;
}

class _OrganizeEditor extends StatefulWidget {
  const _OrganizeEditor({required this.tool, required this.input, required this.runner});
  final ToolDefinition tool;
  final PdfInput input;
  final RunController runner;

  @override
  State<_OrganizeEditor> createState() => _OrganizeEditorState();
}

class _OrganizeEditorState extends State<_OrganizeEditor> {
  late final int n = widget.input.pageCount;
  late List<_PageItem> _pages = _initial();

  List<_PageItem> _initial() => [for (var i = 0; i < n; i++) _PageItem(i)];

  bool get _changed =>
      _pages.length != n || _pages.asMap().entries.any((e) => e.value.index != e.key || e.value.rotate % 360 != 0);

  void _rotate(int pos, int delta) => setState(() {
        final p = _pages[pos];
        _pages = [..._pages]..[pos] = _PageItem(p.index, (p.rotate + delta + 360) % 360);
      });

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final removed = n - _pages.length;
    return PdfDocHolder(
      bytes: widget.input.bytes,
      builder: (context, doc) => Workspace(
        runner: widget.runner,
        actionLabel: widget.tool.actionLabel,
        disabledReason: _pages.isEmpty
            ? 'O documento precisa ter ao menos uma página.'
            : !_changed
                ? 'Faça alguma alteração para continuar.'
                : null,
        options: const [
          MutedText('Arraste as miniaturas para reordenar (no celular, toque e segure). Use os botões de cada página para movê-la, girá-la ou excluí-la.'),
        ],
        main: Panel(
          padding: EdgeInsets.zero,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Padding(
                padding: const EdgeInsets.fromLTRB(16, 10, 8, 10),
                child: Row(children: [
                  Expanded(
                    child: Text(
                      '${plural(_pages.length, 'página', 'páginas')}${removed > 0 ? ' ($removed removida${removed == 1 ? '' : 's'})' : ''}',
                      style: const TextStyle(fontWeight: FontWeight.w500),
                    ),
                  ),
                  TextButton.icon(
                    onPressed: _changed ? () => setState(() => _pages = _initial()) : null,
                    icon: const Icon(Icons.undo, size: 18),
                    label: const Text('Restaurar original'),
                  ),
                ]),
              ),
              Divider(height: 1, color: c.border),
              SortableGrid<_PageItem>(
                items: _pages,
                onReorder: (l) => setState(() => _pages = l),
                aspectRatio: 0.58,
                itemBuilder: (context, p, i, dragging) => Container(
                  padding: const EdgeInsets.all(6),
                  decoration: BoxDecoration(
                    color: c.surface2,
                    borderRadius: BorderRadius.circular(12),
                    border: Border.all(color: dragging ? c.brand : Colors.transparent),
                  ),
                  child: Column(children: [
                    Expanded(child: PageThumb(doc: doc, pageNumber: p.index + 1, rotation: p.rotate)),
                    Text('${p.index + 1}', style: TextStyle(fontSize: 12, color: c.muted)),
                    FittedBox(
                      child: Row(children: [
                        MoveButtons(
                          index: i,
                          count: _pages.length,
                          label: 'página ${p.index + 1}',
                          onMove: (a, b) => setState(() => _pages = moveItem(_pages, a, b)),
                        ),
                        SmallIconButton(icon: Icons.rotate_left, tooltip: 'Girar página ${p.index + 1} para a esquerda', onPressed: () => _rotate(i, -90)),
                        SmallIconButton(icon: Icons.rotate_right, tooltip: 'Girar página ${p.index + 1} para a direita', onPressed: () => _rotate(i, 90)),
                        SmallIconButton(
                          icon: Icons.delete_outline,
                          danger: true,
                          tooltip: 'Excluir página ${p.index + 1}',
                          onPressed: () => setState(() => _pages = [..._pages]..removeAt(i)),
                        ),
                      ]),
                    ),
                  ]),
                ),
              ),
            ],
          ),
        ),
        onAction: () => widget.runner.run((ctx) async {
          final out = await organizePages(widget.input.bytes, [for (final p in _pages) PagePlan(p.index, p.rotate)]);
          return RunResult([OutputFile('${baseName(widget.input.name)}_organizado.pdf', out)],
              summary: 'Novo PDF com ${plural(_pages.length, 'página', 'páginas')}.');
        }),
      ),
    );
  }
}

// ---------------------------------------------------------------------------
// PDF → imagem
// ---------------------------------------------------------------------------

class PdfToImagesTool extends StatelessWidget {
  const PdfToImagesTool(this.tool, {super.key});
  final ToolDefinition tool;

  @override
  Widget build(BuildContext context) => SinglePdfTool(
        tool: tool,
        // ZIP nomeado com a data do download, ex.: "01 05 26.zip".
        zipName: (_) => '${dateStamp()}.zip',
        editor: (input, runner) => _ImagesEditor(tool: tool, input: input, runner: runner),
      );
}

class _ImagesEditor extends StatefulWidget {
  const _ImagesEditor({required this.tool, required this.input, required this.runner});
  final ToolDefinition tool;
  final PdfInput input;
  final RunController runner;

  @override
  State<_ImagesEditor> createState() => _ImagesEditorState();
}

class _ImagesEditorState extends State<_ImagesEditor> {
  ImageFormat _format = ImageFormat.jpg;
  int _dpi = 150;
  double _quality = 90;

  @override
  Widget build(BuildContext context) => _SelectEditor(
        input: widget.input,
        runner: widget.runner,
        label: 'Páginas a converter',
        initial: {for (var i = 0; i < widget.input.pageCount; i++) i},
        actionLabel: widget.tool.actionLabel,
        cancellable: true,
        builder: (selected, _) => (
          options: [
            OptionGroup(title: 'Imagem', children: [
              Segmented<ImageFormat>(
                label: 'Formato',
                value: _format,
                onChanged: (v) => setState(() => _format = v),
                options: const [SegmentOption(ImageFormat.jpg, 'JPG'), SegmentOption(ImageFormat.png, 'PNG')],
              ),
              Segmented<int>(
                label: 'Resolução',
                value: _dpi,
                onChanged: (v) => setState(() => _dpi = v),
                options: const [SegmentOption(72, '72 DPI'), SegmentOption(150, '150 DPI'), SegmentOption(300, '300 DPI')],
              ),
              if (_format == ImageFormat.jpg)
                SliderField(
                  label: 'Qualidade JPG',
                  value: _quality,
                  min: 40,
                  max: 100,
                  onChanged: (v) => setState(() => _quality = v),
                  format: (v) => '${v.round()}%',
                ),
              const MutedText('300 DPI gera imagens grandes, ideais para impressão; 150 DPI atende a maioria dos usos em tela.', size: 12.5),
            ]),
          ],
          disabled: selected.isEmpty ? 'Selecione ao menos uma página.' : null,
          action: () => widget.runner.run((ctx) async {
            final pages = selected.toList()..sort();
            final ext = _format == ImageFormat.jpg ? 'jpg' : 'png';
            final files = await pdfToImages(
              widget.input.bytes,
              pages,
              dpi: _dpi,
              format: _format,
              quality: _quality.round(),
              onProgress: (d, t) => ctx.setProgress(d / t, 'Convertendo página ${d + 1} de $t…'),
              isCancelled: () => ctx.cancelled,
            );
            return RunResult(
              [for (var k = 0; k < files.length; k++) OutputFile(sequenceName(k, files.length, ext), files[k].bytes)],
              summary: '${plural(files.length, 'imagem gerada', 'imagens geradas')} em ${ext.toUpperCase()}, $_dpi DPI.',
            );
          }),
        ),
      );
}

// ---------------------------------------------------------------------------
// PDF → texto
// ---------------------------------------------------------------------------

class PdfToTextTool extends StatelessWidget {
  const PdfToTextTool(this.tool, {super.key});
  final ToolDefinition tool;

  @override
  Widget build(BuildContext context) => SinglePdfTool(
        tool: tool,
        editor: (input, runner) => _TextEditor(tool: tool, input: input, runner: runner),
      );
}

class _TextEditor extends StatefulWidget {
  const _TextEditor({required this.tool, required this.input, required this.runner});
  final ToolDefinition tool;
  final PdfInput input;
  final RunController runner;

  @override
  State<_TextEditor> createState() => _TextEditorState();
}

class _TextEditorState extends State<_TextEditor> {
  bool _markers = true;
  String? _preview;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    return Workspace(
      runner: widget.runner,
      actionLabel: widget.tool.actionLabel,
      cancellable: true,
      main: Panel(
        padding: const EdgeInsets.all(20),
        child: _preview == null
            ? MutedText(
                'O texto selecionável de todas as ${widget.input.pageCount} páginas será extraído para um arquivo .txt (UTF-8). PDFs digitalizados como imagem não contêm texto — para eles seria necessário OCR, que esta ferramenta não realiza.')
            : Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  const Text('Prévia do texto extraído', style: TextStyle(fontWeight: FontWeight.w500)),
                  const SizedBox(height: 8),
                  Container(
                    constraints: const BoxConstraints(maxHeight: 380),
                    padding: const EdgeInsets.all(14),
                    decoration: BoxDecoration(color: c.surface2, borderRadius: BorderRadius.circular(12)),
                    child: SingleChildScrollView(
                      child: SelectableText(_preview!, style: const TextStyle(fontFamily: 'monospace', fontSize: 12.5, height: 1.5)),
                    ),
                  ),
                ],
              ),
      ),
      options: [
        CheckRow(
          label: 'Separar por página',
          description: 'Insere um marcador “— Página N —” antes do texto de cada página.',
          value: _markers,
          onChanged: (v) => setState(() => _markers = v),
        ),
      ],
      onAction: () => widget.runner.run((ctx) async {
        final res = await extractText(
          widget.input.bytes,
          onProgress: (d, t) => ctx.setProgress(d / t, 'Lendo página $d de $t…'),
          isCancelled: () => ctx.cancelled,
        );
        if (res.chars == 0) {
          throw const PdfError(PdfErrorCode.noText,
              'Este PDF não contém texto selecionável (provavelmente é uma digitalização). Nenhum texto foi extraído.');
        }
        final text = _markers
            ? [for (var i = 0; i < res.pages.length; i++) '— Página ${i + 1} —\n\n${res.pages[i]}'].join('\n\n')
            : res.pages.join('\n\n');
        setState(() => _preview = text.length > 5000 ? '${text.substring(0, 5000)}\n…' : text);
        return RunResult(
          [OutputFile('${baseName(widget.input.name)}.txt', utf8.encode('﻿$text'))],
          summary: '${formatInt(res.chars)} caracteres extraídos de ${plural(res.pages.length, 'página', 'páginas')}.',
        );
      }),
    );
  }
}
