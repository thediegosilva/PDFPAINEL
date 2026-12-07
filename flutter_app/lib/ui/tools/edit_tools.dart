import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';

import '../../core/errors.dart';
import '../../core/format.dart';
import '../../core/ranges.dart';
import '../../core/tools.dart';
import '../../pdf/pdf_ops.dart';
import '../../services/file_io.dart';
import '../theme.dart';
import '../widgets/common.dart';
import 'collection_tools.dart' show ImageMetadataTool;
import '../widgets/page_thumb.dart';
import '../widgets/runner.dart';
import '../widgets/single_pdf_tool.dart';
import '../widgets/workspace.dart';

/// Escopo "todas / intervalo" com validação do intervalo.
class _Scope {
  _Scope(String initial) : ctrl = TextEditingController(text: initial);
  bool all = true;
  final TextEditingController ctrl;

  (List<int>?, String?) resolve(int pageCount) {
    if (all) return (null, null);
    try {
      return (parseRangeSet(ctrl.text, pageCount)..sort(), null);
    } on PdfError catch (e) {
      return (null, e.message);
    }
  }
}

// ---------------------------------------------------------------------------
// Números de página
// ---------------------------------------------------------------------------

class PageNumbersTool extends StatelessWidget {
  const PageNumbersTool(this.tool, {super.key});
  final ToolDefinition tool;

  @override
  Widget build(BuildContext context) => SinglePdfTool(
    tool: tool,
    editor: (input, runner) => _NumbersEditor(tool: tool, input: input, runner: runner),
  );
}

const _positionLabels = {
  NumberPosition.topLeft: 'Superior esquerdo',
  NumberPosition.topCenter: 'Superior central',
  NumberPosition.topRight: 'Superior direito',
  NumberPosition.bottomLeft: 'Inferior esquerdo',
  NumberPosition.bottomCenter: 'Inferior central',
  NumberPosition.bottomRight: 'Inferior direito',
};

class _NumbersEditor extends StatefulWidget {
  const _NumbersEditor({required this.tool, required this.input, required this.runner});
  final ToolDefinition tool;
  final PdfInput input;
  final RunController runner;

  @override
  State<_NumbersEditor> createState() => _NumbersEditorState();
}

class _NumbersEditorState extends State<_NumbersEditor> {
  NumberPosition _position = NumberPosition.bottomCenter;
  NumberFormat _format = NumberFormat.n;
  int _startAt = 1;
  double _fontSize = 11;
  double _margin = 24;
  String _color = '#1f2937';
  late final _scope = _Scope(widget.input.pageCount > 1 ? '2-${widget.input.pageCount}' : '1');

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final n = widget.input.pageCount;
    final (pages, rangeError) = _scope.resolve(n);
    final count = pages?.length ?? n;
    final example = formatPageNumber(_format, _startAt, _startAt + count - 1);
    final top = _position.index <= NumberPosition.topRight.index;
    final col = _position.index % 3;
    return PdfDocHolder(
      bytes: widget.input.bytes,
      builder: (context, doc) => Workspace(
        runner: widget.runner,
        actionLabel: widget.tool.actionLabel,
        disabledReason: rangeError,
        main: Panel(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              const Text('Escolha a posição', style: TextStyle(fontWeight: FontWeight.w500)),
              const SizedBox(height: 12),
              Center(
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Container(
                      width: 240,
                      padding: const EdgeInsets.all(10),
                      decoration: BoxDecoration(color: c.surface2, borderRadius: BorderRadius.circular(12)),
                      child: Stack(
                        children: [
                          PageThumb(doc: doc, pageNumber: 1),
                          Positioned.fill(
                            child: Align(
                              alignment: Alignment(col - 1.0, top ? -0.92 : 0.92),
                              child: Container(
                                padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                                decoration: BoxDecoration(color: c.brand, borderRadius: BorderRadius.circular(4)),
                                child: Text(
                                  example,
                                  style: TextStyle(color: c.onBrand, fontSize: 10, fontWeight: FontWeight.w600),
                                ),
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(width: 16),
                    Container(
                      padding: const EdgeInsets.all(8),
                      decoration: BoxDecoration(
                        border: Border.all(color: c.border),
                        borderRadius: BorderRadius.circular(12),
                      ),
                      child: SizedBox(
                        width: 112,
                        height: 200,
                        child: Column(
                          mainAxisAlignment: MainAxisAlignment.spaceBetween,
                          children: [
                            for (final row in [NumberPosition.values.sublist(0, 3), NumberPosition.values.sublist(3)])
                              Row(
                                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                                children: [
                                  for (final p in row)
                                    Tooltip(
                                      message: _positionLabels[p]!,
                                      child: Semantics(
                                        label: _positionLabels[p],
                                        checked: p == _position,
                                        inMutuallyExclusiveGroup: true,
                                        child: InkWell(
                                          borderRadius: BorderRadius.circular(6),
                                          onTap: () => setState(() => _position = p),
                                          child: Container(
                                            width: 30,
                                            height: 30,
                                            decoration: BoxDecoration(
                                              color: p == _position ? c.brand : null,
                                              borderRadius: BorderRadius.circular(6),
                                              border: Border.all(
                                                color: p == _position ? c.brand : c.borderStrong,
                                                width: 2,
                                              ),
                                            ),
                                          ),
                                        ),
                                      ),
                                    ),
                                ],
                              ),
                          ],
                        ),
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 12),
              MutedText('Posição selecionada: ${_positionLabels[_position]}', size: 12.5, align: TextAlign.center),
            ],
          ),
        ),
        options: [
          OptionGroup(
            title: 'Formato',
            children: [
              Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  const FieldLabel('Texto'),
                  DropdownButtonFormField<NumberFormat>(
                    initialValue: _format,
                    onChanged: (v) => setState(() => _format = v ?? _format),
                    items: const [
                      DropdownMenuItem(value: NumberFormat.n, child: Text('1, 2, 3…')),
                      DropdownMenuItem(value: NumberFormat.nTotal, child: Text('1 / N')),
                      DropdownMenuItem(value: NumberFormat.paginaNDeTotal, child: Text('Página 1 de N')),
                      DropdownMenuItem(value: NumberFormat.pagN, child: Text('Pág. 1')),
                    ],
                  ),
                ],
              ),
              NumberField(label: 'Começar em', value: _startAt, onChanged: (v) => setState(() => _startAt = v)),
              ColorField(label: 'Cor', value: _color, onChanged: (v) => setState(() => _color = v)),
              SliderField(
                label: 'Tamanho da fonte',
                value: _fontSize,
                min: 6,
                max: 36,
                onChanged: (v) => setState(() => _fontSize = v),
                format: (v) => '${v.round()} pt',
              ),
              SliderField(
                label: 'Distância da borda',
                value: _margin,
                min: 6,
                max: 72,
                onChanged: (v) => setState(() => _margin = v),
                format: (v) => '${v.round()} pt',
              ),
            ],
          ),
          OptionGroup(
            title: 'Páginas',
            children: [
              Segmented<bool>(
                label: 'Numerar',
                value: _scope.all,
                onChanged: (v) => setState(() => _scope.all = v),
                options: const [SegmentOption(true, 'Todas'), SegmentOption(false, 'Intervalo')],
              ),
              if (!_scope.all)
                TextFieldBox(
                  label: 'Páginas a numerar',
                  controller: _scope.ctrl,
                  hint: 'Ex.: 2-10 (pula a capa)',
                  error: rangeError,
                  onChanged: (_) => setState(() {}),
                ),
            ],
          ),
        ],
        onAction: () => widget.runner.run((ctx) async {
          final out = await addPageNumbers(
            widget.input.bytes,
            PageNumberOptions(
              position: _position,
              format: _format,
              startAt: _startAt,
              fontSize: _fontSize,
              margin: _margin,
              color: _color,
              pages: pages,
            ),
          );
          return RunResult([
            OutputFile('${baseName(widget.input.name)}_numerado.pdf', out),
          ], summary: '${plural(count, 'página numerada', 'páginas numeradas')}.');
        }),
      ),
    );
  }
}

// ---------------------------------------------------------------------------
// Marca d'água
// ---------------------------------------------------------------------------

class WatermarkTool extends StatelessWidget {
  const WatermarkTool(this.tool, {super.key});
  final ToolDefinition tool;

  @override
  Widget build(BuildContext context) => SinglePdfTool(
    tool: tool,
    editor: (input, runner) => _WatermarkEditor(tool: tool, input: input, runner: runner),
  );
}

class _WatermarkEditor extends StatefulWidget {
  const _WatermarkEditor({required this.tool, required this.input, required this.runner});
  final ToolDefinition tool;
  final PdfInput input;
  final RunController runner;

  @override
  State<_WatermarkEditor> createState() => _WatermarkEditorState();
}

class _WatermarkEditorState extends State<_WatermarkEditor> {
  final _text = TextEditingController(text: 'CONFIDENCIAL');
  double _fontSize = 48;
  String _color = '#c4352d';
  double _opacity = 25;
  double _angle = 45;
  WatermarkLayout _layout = WatermarkLayout.center;
  bool _bold = true;
  final _scope = _Scope('1');

  @override
  void dispose() {
    _text.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final n = widget.input.pageCount;
    final (pages, rangeError) = _scope.resolve(n);
    final count = pages?.length ?? n;
    final text = _text.text;
    final textError = text.trim().isEmpty
        ? "Digite o texto da marca d'água."
        : !isStandardFontText(text)
        ? 'O texto contém caracteres não suportados (por exemplo, emojis).'
        : null;
    return PdfDocHolder(
      bytes: widget.input.bytes,
      builder: (context, doc) => Workspace(
        runner: widget.runner,
        actionLabel: widget.tool.actionLabel,
        disabledReason: textError ?? rangeError,
        main: Panel(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              const Text('Prévia aproximada (página 1)', style: TextStyle(fontWeight: FontWeight.w500)),
              const SizedBox(height: 12),
              Center(
                child: Container(
                  width: 320,
                  padding: const EdgeInsets.all(10),
                  decoration: BoxDecoration(color: c.surface2, borderRadius: BorderRadius.circular(12)),
                  child: Stack(
                    children: [
                      PageThumb(doc: doc, pageNumber: 1),
                      Positioned.fill(
                        child: ClipRect(
                          child: Center(
                            child: Transform.rotate(
                              angle: -_angle * math.pi / 180,
                              child: Opacity(
                                opacity: _opacity / 100,
                                child: Text(
                                  text,
                                  maxLines: 1,
                                  softWrap: false,
                                  style: TextStyle(
                                    color: hexToColor(_color),
                                    fontWeight: _bold ? FontWeight.w700 : FontWeight.w400,
                                    fontSize: math.max(8, _fontSize * 0.42),
                                  ),
                                ),
                              ),
                            ),
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ],
          ),
        ),
        options: [
          OptionGroup(
            title: 'Texto',
            children: [
              TextFieldBox(
                label: "Texto da marca d'água",
                controller: _text,
                maxLength: 120,
                hint: '${text.length}/120',
                error: text.trim().isEmpty ? null : textError,
                onChanged: (_) => setState(() {}),
              ),
              ColorField(label: 'Cor', value: _color, onChanged: (v) => setState(() => _color = v)),
              CheckRow(label: 'Negrito', value: _bold, onChanged: (v) => setState(() => _bold = v)),
              SliderField(
                label: 'Tamanho',
                value: _fontSize,
                min: 10,
                max: 160,
                onChanged: (v) => setState(() => _fontSize = v),
                format: (v) => '${v.round()} pt',
              ),
              SliderField(
                label: 'Opacidade',
                value: _opacity,
                min: 5,
                max: 100,
                onChanged: (v) => setState(() => _opacity = v),
                format: (v) => '${v.round()}%',
              ),
              SliderField(
                label: 'Ângulo',
                value: _angle,
                min: -90,
                max: 90,
                onChanged: (v) => setState(() => _angle = v),
                format: (v) => '${v.round()}°',
              ),
            ],
          ),
          OptionGroup(
            title: 'Disposição',
            children: [
              Segmented<WatermarkLayout>(
                label: 'Layout',
                value: _layout,
                onChanged: (v) => setState(() => _layout = v),
                options: const [
                  SegmentOption(WatermarkLayout.center, 'Centralizada'),
                  SegmentOption(WatermarkLayout.mosaic, 'Mosaico'),
                ],
              ),
              Segmented<bool>(
                label: 'Páginas',
                value: _scope.all,
                onChanged: (v) => setState(() => _scope.all = v),
                options: const [SegmentOption(true, 'Todas'), SegmentOption(false, 'Intervalo')],
              ),
              if (!_scope.all)
                TextFieldBox(
                  label: 'Páginas',
                  controller: _scope.ctrl,
                  hint: 'Ex.: 1-3, 5',
                  error: rangeError,
                  onChanged: (_) => setState(() {}),
                ),
            ],
          ),
        ],
        onAction: () => widget.runner.run((ctx) async {
          final out = await addWatermark(
            widget.input.bytes,
            WatermarkOptions(
              text: text,
              fontSize: _fontSize,
              color: _color,
              opacity: _opacity / 100,
              angle: _angle,
              layout: _layout,
              bold: _bold,
              pages: pages,
            ),
          );
          return RunResult([
            OutputFile('${baseName(widget.input.name)}_marca-dagua.pdf', out),
          ], summary: "Marca d'água aplicada em ${plural(count, 'página', 'páginas')}.");
        }),
      ),
    );
  }
}

// ---------------------------------------------------------------------------
// Metadados
// ---------------------------------------------------------------------------

enum _MetaMode { pdf, image }

/// Metadados de PDF (editar) ou de imagens (ver e remover).
class MetadataTool extends StatefulWidget {
  const MetadataTool(this.tool, {super.key});
  final ToolDefinition tool;

  @override
  State<MetadataTool> createState() => _MetadataToolState();
}

class _MetadataToolState extends State<MetadataTool> {
  var _mode = _MetaMode.pdf;

  @override
  Widget build(BuildContext context) {
    final picker = Align(
      alignment: Alignment.centerLeft,
      child: SegmentedButton<_MetaMode>(
        showSelectedIcon: false,
        segments: const [
          ButtonSegment(value: _MetaMode.pdf, label: Text('PDF'), icon: Icon(Icons.picture_as_pdf_outlined)),
          ButtonSegment(value: _MetaMode.image, label: Text('Fotos e imagens'), icon: Icon(Icons.image_outlined)),
        ],
        selected: {_mode},
        onSelectionChanged: (s) => setState(() => _mode = s.first),
      ),
    );
    if (_mode == _MetaMode.image) return ImageMetadataTool(key: const ValueKey('img'), header: picker);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        picker,
        const SizedBox(height: 16),
        SinglePdfTool(
          key: const ValueKey('pdf'),
          tool: widget.tool,
          editor: (input, runner) => _MetadataEditor(tool: widget.tool, input: input, runner: runner),
        ),
      ],
    );
  }
}

class _MetadataEditor extends StatefulWidget {
  const _MetadataEditor({required this.tool, required this.input, required this.runner});
  final ToolDefinition tool;
  final PdfInput input;
  final RunController runner;

  @override
  State<_MetadataEditor> createState() => _MetadataEditorState();
}

class _MetadataEditorState extends State<_MetadataEditor> {
  static const _fields = [
    ('title', 'Título', null),
    ('author', 'Autor', null),
    ('subject', 'Assunto', null),
    ('keywords', 'Palavras-chave', 'Separe por vírgulas.'),
    ('creator', 'Aplicativo criador', null),
  ];

  final _ctrls = {for (final f in _fields) f.$1: TextEditingController()};
  PdfMetadata? _meta;
  String? _loadError;

  @override
  void initState() {
    super.initState();
    readMetadata(widget.input.bytes).then(
      (m) {
        if (!mounted) return;
        _ctrls['title']!.text = m.title;
        _ctrls['author']!.text = m.author;
        _ctrls['subject']!.text = m.subject;
        _ctrls['keywords']!.text = m.keywords;
        _ctrls['creator']!.text = m.creator;
        setState(() => _meta = m);
      },
      onError: (_) {
        if (mounted) setState(() => _loadError = 'Não foi possível ler os metadados deste PDF.');
      },
    );
  }

  @override
  void dispose() {
    for (final c in _ctrls.values) {
      c.dispose();
    }
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    if (_loadError != null) return AppAlert.text(_loadError!, tone: Tone.danger);
    final meta = _meta;
    if (meta == null) return const CenteredSpinner(label: 'Lendo metadados…');
    return Workspace(
      runner: widget.runner,
      actionLabel: widget.tool.actionLabel,
      main: Panel(
        padding: const EdgeInsets.all(20),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: spaced([
            for (final f in _fields) TextFieldBox(label: f.$2, hint: f.$3, controller: _ctrls[f.$1]!, maxLength: 500),
            MutedText(
              'Produtor atual: ${meta.producer.isEmpty ? 'não informado' : meta.producer}. Ao salvar, o produtor passa a ser “PDFPAINEL”.',
              size: 12.5,
            ),
          ], 16),
        ),
      ),
      options: const [MutedText('Deixe um campo vazio para removê-lo do documento.')],
      onAction: () => widget.runner.run((ctx) async {
        final out = await writeMetadata(
          widget.input.bytes,
          meta.copyWith(
            title: _ctrls['title']!.text,
            author: _ctrls['author']!.text,
            subject: _ctrls['subject']!.text,
            keywords: _ctrls['keywords']!.text,
            creator: _ctrls['creator']!.text,
          ),
        );
        return RunResult([OutputFile('${baseName(widget.input.name)}.pdf', out)], summary: 'Metadados atualizados.');
      }),
    );
  }
}
