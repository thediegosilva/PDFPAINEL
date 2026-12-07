import 'dart:typed_data';

import 'package:cross_file/cross_file.dart';
import 'package:flutter/foundation.dart' show compute;
import 'package:material_ui/material_ui.dart';

import '../../core/errors.dart';
import '../../core/files.dart';
import '../../core/format.dart';
import '../../core/image_metadata.dart';
import '../../core/tools.dart';
import '../../pdf/images.dart';
import '../../pdf/pdf_ops.dart';
import '../../services/file_io.dart';
import '../app_scope.dart';
import '../theme.dart';
import '../widgets/common.dart';
import '../widgets/dropzone.dart';
import '../widgets/page_thumb.dart';
import '../widgets/result_view.dart';
import '../widgets/runner.dart';
import '../widgets/server_gate.dart';
import '../widgets/single_pdf_tool.dart';
import '../widgets/sortable_grid.dart';
import '../widgets/workspace.dart';

class _Item<T> {
  _Item(this.file, this.data);
  final InputFile file;
  final T data;
}

/// Lista de arquivos com validação individual (erros não impedem os demais).
mixin _FileCollection<W extends StatefulWidget, T> on State<W> {
  List<_Item<T>> items = [];
  List<String> errors = [];
  bool loading = false;
  int get maxMb => localMaxMb;
  int get maxFiles => 300;

  Future<T> load(InputFile file);

  Future<void> addFiles(List<XFile> files) async {
    setState(() {
      loading = true;
      errors = [];
    });
    final added = <_Item<T>>[];
    final errs = <String>[];
    for (final f in files) {
      if (items.length + added.length >= maxFiles) {
        errs.add('Limite de $maxFiles arquivos atingido.');
        break;
      }
      try {
        final len = await f.length();
        if (len > maxMb * 1024 * 1024) {
          errs.add('“${f.name}”: o limite é $maxMb MB por arquivo.');
          continue;
        }
        final input = await readInput(f);
        added.add(_Item(input, await load(input)));
      } catch (e) {
        final msg = toUserMessage(e);
        errs.add('“${f.name}”: ${msg[0].toLowerCase()}${msg.substring(1)}');
      }
    }
    if (!mounted) return;
    setState(() {
      items = [...items, ...added];
      errors = errs;
      loading = false;
    });
  }

  void clear() => setState(() {
    items = [];
    errors = [];
  });
}

Widget _errorsAlert(List<String> errors, String title) => AppAlert(
  tone: Tone.danger,
  title: title,
  child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [for (final e in errors) Text('• $e')]),
);

Widget _itemCard(
  BuildContext context, {
  required Widget preview,
  required String name,
  required String meta,
  required int index,
  required int count,
  required bool dragging,
  required VoidCallback onRemove,
  required void Function(int, int) onMove,
}) {
  final c = context.colors;
  return Container(
    padding: const EdgeInsets.all(6),
    decoration: BoxDecoration(
      color: c.surface2,
      borderRadius: BorderRadius.circular(12),
      border: Border.all(color: dragging ? c.brand : Colors.transparent),
    ),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Row(
          children: [
            MoveButtons(index: index, count: count, label: name, onMove: onMove),
            const Spacer(),
            Text(
              '${index + 1}',
              style: TextStyle(fontSize: 12, fontWeight: FontWeight.w600, color: c.muted),
            ),
            const Spacer(),
            SmallIconButton(icon: Icons.delete_outline, tooltip: 'Remover $name', danger: true, onPressed: onRemove),
          ],
        ),
        Expanded(child: preview),
        const SizedBox(height: 6),
        Text(
          name,
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: const TextStyle(fontSize: 12.5, fontWeight: FontWeight.w500),
        ),
        Text(meta, style: TextStyle(fontSize: 11.5, color: c.muted)),
      ],
    ),
  );
}

// ---------------------------------------------------------------------------
// Juntar
// ---------------------------------------------------------------------------

class MergeTool extends StatefulWidget {
  const MergeTool(this.tool, {super.key});
  final ToolDefinition tool;

  @override
  State<MergeTool> createState() => _MergeToolState();
}

class _MergeToolState extends State<MergeTool> with _FileCollection<MergeTool, int> {
  final _runner = RunController();

  @override
  Future<int> load(InputFile file) async {
    if (sniffBytes(file.bytes, file.name) != SniffedKind.pdf) {
      throw const PdfError(PdfErrorCode.invalidPdf, 'Não é um PDF válido.');
    }
    return getPageCount(file.bytes);
  }

  @override
  void dispose() {
    _runner.dispose();
    super.dispose();
  }

  void _restart() {
    _runner.reset();
    clear();
  }

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final totalPages = items.fold<int>(0, (s, i) => s + i.data);
    return ListenableBuilder(
      listenable: _runner,
      builder: (context, _) {
        final result = _runner.result;
        if (result != null) {
          return ResultView(
            tool: widget.tool,
            files: result.files,
            summary: result.summary,
            onRestart: _restart,
            onBack: _runner.clearResult,
          );
        }
        if (items.isEmpty) {
          return Dropzone(
            accept: AcceptKind.pdf,
            multiple: true,
            maxMb: localMaxMb,
            loading: loading,
            error: errors.isEmpty ? null : errors.join(' '),
            onFiles: addFiles,
            title: 'Selecionar PDFs',
          );
        }
        return Workspace(
          runner: _runner,
          actionLabel: widget.tool.actionLabel,
          disabledReason: items.length < 2 ? 'Adicione pelo menos dois PDFs.' : null,
          options: const [
            MutedText(
              'Arraste os arquivos (no celular, toque e segure) ou use as setas para definir a ordem. O primeiro da lista vem primeiro no PDF final.',
            ),
          ],
          main: Panel(
            padding: EdgeInsets.zero,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Padding(
                  padding: const EdgeInsets.all(12),
                  child: Wrap(
                    spacing: 8,
                    runSpacing: 8,
                    crossAxisAlignment: WrapCrossAlignment.center,
                    children: [
                      Text(
                        '${plural(items.length, 'arquivo', 'arquivos')} · ${plural(totalPages, 'página', 'páginas')}',
                        style: const TextStyle(fontWeight: FontWeight.w500),
                      ),
                      TextButton.icon(
                        onPressed: () =>
                            setState(() => items = [...items]..sort((a, b) => _natural(a.file.name, b.file.name))),
                        icon: const Icon(Icons.sort_by_alpha, size: 18),
                        label: const Text('Ordenar A–Z'),
                      ),
                      AddFilesButton(accept: AcceptKind.pdf, onFiles: addFiles, label: 'Adicionar PDFs'),
                    ],
                  ),
                ),
                if (loading)
                  const Padding(padding: EdgeInsets.symmetric(horizontal: 16), child: MutedText('Lendo arquivos…')),
                if (errors.isNotEmpty)
                  Padding(
                    padding: const EdgeInsets.all(16),
                    child: _errorsAlert(errors, 'Alguns arquivos não foram adicionados'),
                  ),
                LargeFileNotice(bytes: items.fold(0, (s, i) => s + i.file.size)),
                Divider(height: 1, color: c.border),
                SortableGrid<_Item<int>>(
                  items: items,
                  onReorder: (l) => setState(() => items = l),
                  aspectRatio: 0.56,
                  itemBuilder: (context, item, i, dragging) => _itemCard(
                    context,
                    preview: PdfDocHolder(
                      bytes: item.file.bytes,
                      builder: (context, doc) => PageThumb(doc: doc, pageNumber: 1),
                    ),
                    name: item.file.name,
                    meta: '${plural(item.data, 'pág.', 'págs.')} · ${formatBytes(item.file.size)}',
                    index: i,
                    count: items.length,
                    dragging: dragging,
                    onRemove: () => setState(() => items = [...items]..removeAt(i)),
                    onMove: (a, b) => setState(() => items = moveItem(items, a, b)),
                  ),
                ),
              ],
            ),
          ),
          onAction: () => _runner.run((ctx) async {
            final out = await mergePdfs([for (final i in items) i.file.bytes]);
            return RunResult(
              [OutputFile('${baseName(items.first.file.name)}_combinado.pdf', out)],
              summary:
                  '${plural(items.length, 'arquivo combinado', 'arquivos combinados')} em um PDF de ${plural(totalPages, 'página', 'páginas')}.',
            );
          }),
        );
      },
    );
  }
}

/// Ordenação "natural" (arquivo2 antes de arquivo10), sem diferenciar maiúsculas.
int _natural(String a, String b) {
  final re = RegExp(r'(\d+)|(\D+)');
  final pa = re.allMatches(a.toLowerCase()).map((m) => m.group(0)!).toList();
  final pb = re.allMatches(b.toLowerCase()).map((m) => m.group(0)!).toList();
  for (var i = 0; i < pa.length && i < pb.length; i++) {
    final na = int.tryParse(pa[i]), nb = int.tryParse(pb[i]);
    final r = na != null && nb != null ? na.compareTo(nb) : pa[i].compareTo(pb[i]);
    if (r != 0) return r;
  }
  return pa.length.compareTo(pb.length);
}

// ---------------------------------------------------------------------------
// Imagens → PDF
// ---------------------------------------------------------------------------

class ImagesToPdfTool extends StatefulWidget {
  const ImagesToPdfTool(this.tool, {super.key});
  final ToolDefinition tool;

  @override
  State<ImagesToPdfTool> createState() => _ImagesToPdfToolState();
}

class _ImagesToPdfToolState extends State<ImagesToPdfTool> with _FileCollection<ImagesToPdfTool, SniffedKind> {
  final _runner = RunController();
  PageSizeOption _size = PageSizeOption.a4;
  OrientationOption _orientation = OrientationOption.auto;
  double _margin = 20;

  @override
  Future<SniffedKind> load(InputFile file) async {
    final kind = sniffBytes(file.bytes, file.name);
    if (!kindMatches(AcceptKind.image, kind)) {
      throw const PdfError(PdfErrorCode.invalidImage, 'Formato de imagem não suportado.');
    }
    return kind;
  }

  @override
  void dispose() {
    _runner.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    return ListenableBuilder(
      listenable: _runner,
      builder: (context, _) {
        final result = _runner.result;
        if (result != null) {
          return ResultView(
            tool: widget.tool,
            files: result.files,
            summary: result.summary,
            onRestart: () {
              _runner.reset();
              clear();
            },
            onBack: _runner.clearResult,
          );
        }
        if (items.isEmpty) {
          return Dropzone(
            accept: AcceptKind.image,
            multiple: true,
            maxMb: localMaxMb,
            loading: loading,
            error: errors.isEmpty ? null : errors.join(' '),
            onFiles: addFiles,
            title: 'Selecionar imagens',
          );
        }
        return Workspace(
          runner: _runner,
          actionLabel: widget.tool.actionLabel,
          cancellable: true,
          main: Panel(
            padding: EdgeInsets.zero,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Padding(
                  padding: const EdgeInsets.all(12),
                  child: Row(
                    children: [
                      Expanded(
                        child: Text(
                          plural(items.length, 'imagem', 'imagens'),
                          style: const TextStyle(fontWeight: FontWeight.w500),
                        ),
                      ),
                      AddFilesButton(accept: AcceptKind.image, onFiles: addFiles, label: 'Adicionar imagens'),
                    ],
                  ),
                ),
                if (errors.isNotEmpty)
                  Padding(
                    padding: const EdgeInsets.all(16),
                    child: _errorsAlert(errors, 'Algumas imagens não foram adicionadas'),
                  ),
                LargeFileNotice(bytes: items.fold(0, (s, i) => s + i.file.size)),
                Divider(height: 1, color: c.border),
                SortableGrid<_Item<SniffedKind>>(
                  items: items,
                  onReorder: (l) => setState(() => items = l),
                  aspectRatio: 0.62,
                  itemBuilder: (context, item, i, dragging) => _itemCard(
                    context,
                    preview: Container(
                      decoration: BoxDecoration(color: c.surface, borderRadius: BorderRadius.circular(8)),
                      padding: const EdgeInsets.all(4),
                      child: Image.memory(
                        item.file.bytes,
                        fit: BoxFit.contain,
                        cacheWidth: 300,
                        errorBuilder: (_, _, _) => Icon(Icons.image_not_supported_outlined, color: c.subtle),
                      ),
                    ),
                    name: item.file.name,
                    meta: formatBytes(item.file.size),
                    index: i,
                    count: items.length,
                    dragging: dragging,
                    onRemove: () => setState(() => items = [...items]..removeAt(i)),
                    onMove: (a, b) => setState(() => items = moveItem(items, a, b)),
                  ),
                ),
              ],
            ),
          ),
          options: [
            OptionGroup(
              title: 'Página',
              children: [
                Segmented<PageSizeOption>(
                  label: 'Tamanho',
                  value: _size,
                  onChanged: (v) => setState(() => _size = v),
                  options: const [
                    SegmentOption(PageSizeOption.a4, 'A4'),
                    SegmentOption(PageSizeOption.letter, 'Carta'),
                    SegmentOption(PageSizeOption.fit, 'Ajustar'),
                  ],
                ),
                if (_size != PageSizeOption.fit)
                  Segmented<OrientationOption>(
                    label: 'Orientação',
                    value: _orientation,
                    onChanged: (v) => setState(() => _orientation = v),
                    options: const [
                      SegmentOption(OrientationOption.auto, 'Auto'),
                      SegmentOption(OrientationOption.portrait, 'Retrato'),
                      SegmentOption(OrientationOption.landscape, 'Paisagem'),
                    ],
                  ),
                Segmented<double>(
                  label: 'Margem',
                  value: _margin,
                  onChanged: (v) => setState(() => _margin = v),
                  options: const [
                    SegmentOption(0.0, 'Nenhuma'),
                    SegmentOption(20.0, 'Pequena'),
                    SegmentOption(48.0, 'Grande'),
                  ],
                ),
                const MutedText(
                  '“Ajustar” cria cada página do tamanho exato da imagem. Fotos com rotação EXIF são corrigidas automaticamente.',
                  size: 12.5,
                ),
              ],
            ),
          ],
          onAction: () => _runner.run((ctx) async {
            final inputs = <ImageInput>[];
            for (var k = 0; k < items.length; k++) {
              ctx.throwIfCancelled();
              ctx.setProgress(k / items.length, 'Preparando imagem ${k + 1} de ${items.length}…');
              inputs.add(await prepareImage(items[k].file.bytes, items[k].data));
            }
            ctx.setProgress(null, 'Gerando PDF…');
            final out = await imagesToPdf(
              inputs,
              ImagesToPdfOptions(pageSize: _size, orientation: _orientation, margin: _margin),
            );
            final name = items.length == 1 ? baseName(items.first.file.name) : 'imagens';
            return RunResult([
              OutputFile('$name.pdf', out),
            ], summary: 'PDF criado com ${plural(items.length, 'página', 'páginas')}.');
          }),
        );
      },
    );
  }
}

// ---------------------------------------------------------------------------
// Ferramentas de servidor
// ---------------------------------------------------------------------------

enum _Level { extrema, recomendada, baixa }

class CompressTool extends StatelessWidget {
  const CompressTool(this.tool, {super.key});
  final ToolDefinition tool;

  @override
  Widget build(BuildContext context) => ServerGate(
    tool: tool,
    builder: (context, health) => SinglePdfTool(
      tool: tool,
      maxMb: health.maxUploadMb,
      resultTitle: 'Compressão concluída',
      editor: (input, runner) => _CompressEditor(tool: tool, input: input, runner: runner),
    ),
  );
}

class _CompressEditor extends StatefulWidget {
  const _CompressEditor({required this.tool, required this.input, required this.runner});
  final ToolDefinition tool;
  final PdfInput input;
  final RunController runner;

  @override
  State<_CompressEditor> createState() => _CompressEditorState();
}

class _CompressEditorState extends State<_CompressEditor> {
  _Level _level = _Level.recomendada;

  @override
  Widget build(BuildContext context) => Workspace(
    runner: widget.runner,
    actionLabel: widget.tool.actionLabel,
    cancellable: true,
    main: Panel(
      padding: const EdgeInsets.all(20),
      child: Segmented<_Level>(
        label: 'Nível de compressão',
        vertical: true,
        value: _level,
        onChanged: (v) => setState(() => _level = v),
        options: const [
          SegmentOption(
            _Level.extrema,
            'Compressão extrema',
            description: 'Menor tamanho possível; imagens com qualidade reduzida (~72 DPI).',
          ),
          SegmentOption(
            _Level.recomendada,
            'Recomendada',
            description: 'Bom equilíbrio entre tamanho e qualidade (~150 DPI).',
          ),
          SegmentOption(
            _Level.baixa,
            'Baixa compressão',
            description: 'Alta qualidade, adequada para impressão (~300 DPI).',
          ),
        ],
      ),
    ),
    options: const [
      MutedText(
        'O PDF é enviado ao servidor configurado, reescrito com Ghostscript e apagado em seguida. Formulários interativos e assinaturas digitais podem não ser preservados. Se o resultado ficar maior, você recebe o arquivo original.',
      ),
    ],
    onAction: () => widget.runner.run((ctx) async {
      final res = await uploadWithProgress(context, ctx, '/api/pdf/compress', widget.input.bytes, widget.input.name, {
        'level': _level.name,
      });
      final before = int.tryParse(res.headers['x-original-size'] ?? '') ?? widget.input.size;
      final after = res.bytes.length;
      final noGain = res.headers['x-no-gain'] == '1';
      return RunResult(
        [OutputFile('${baseName(widget.input.name)}_comprimido.pdf', res.bytes)],
        summary: noGain
            ? 'Este PDF já está otimizado: a compressão não reduziria o tamanho (${formatBytes(before)}). Você pode salvar o arquivo original.'
            : 'De ${formatBytes(before)} para ${formatBytes(after)} — redução de ${((1 - after / before) * 100).round()}%.',
      );
    }),
  );
}

class OfficeToPdfTool extends StatelessWidget {
  const OfficeToPdfTool(this.tool, {super.key});
  final ToolDefinition tool;

  @override
  Widget build(BuildContext context) => ServerGate(
    tool: tool,
    builder: (context, health) => _OfficeInner(tool: tool, maxMb: health.maxUploadMb),
  );
}

class _OfficeInner extends StatefulWidget {
  const _OfficeInner({required this.tool, required this.maxMb});
  final ToolDefinition tool;
  final int maxMb;

  @override
  State<_OfficeInner> createState() => _OfficeInnerState();
}

class _OfficeInnerState extends State<_OfficeInner> with _FileCollection<_OfficeInner, bool> {
  final _runner = RunController();

  @override
  int get maxMb => widget.maxMb;

  @override
  int get maxFiles => 1;

  @override
  Future<bool> load(InputFile file) async {
    if (sniffBytes(file.bytes, file.name) != SniffedKind.office) {
      throw const PdfError(
        PdfErrorCode.invalidPdf,
        'Formato não suportado. Envie DOC, DOCX, ODT, RTF, XLS, XLSX, ODS, PPT, PPTX ou ODP.',
      );
    }
    return true;
  }

  @override
  void dispose() {
    _runner.dispose();
    super.dispose();
  }

  void _restart() {
    _runner.reset();
    clear();
  }

  @override
  Widget build(BuildContext context) => ListenableBuilder(
    listenable: _runner,
    builder: (context, _) {
      final result = _runner.result;
      if (result != null) {
        return ResultView(
          tool: widget.tool,
          files: result.files,
          summary: result.summary,
          onRestart: _restart,
          onBack: _runner.clearResult,
        );
      }
      if (items.isEmpty) {
        return Dropzone(
          accept: AcceptKind.office,
          multiple: false,
          maxMb: widget.maxMb,
          loading: loading,
          error: errors.isEmpty ? null : errors.join(' '),
          onFiles: addFiles,
        );
      }
      final item = items.first.file;
      return Workspace(
        runner: _runner,
        actionLabel: widget.tool.actionLabel,
        cancellable: true,
        main: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            FileHeader(name: item.name, size: item.size, onChange: _restart, icon: Icons.description_outlined),
            LargeFileNotice(bytes: item.size, local: false),
          ],
        ),
        options: const [
          MutedText(
            'A conversão usa o LibreOffice do servidor configurado. Documentos com fontes incomuns podem ter pequenas diferenças de layout.',
          ),
        ],
        onAction: () => _runner.run((ctx) async {
          final res = await uploadWithProgress(context, ctx, '/api/convert/office', item.bytes, item.name, const {});
          return RunResult([
            OutputFile('${baseName(item.name)}.pdf', res.bytes),
          ], summary: 'Documento convertido para PDF.');
        }),
      );
    },
  );
}

Future<({Uint8List bytes, Map<String, String> headers})> uploadWithProgress(
  BuildContext context,
  RunContext ctx,
  String path,
  Uint8List bytes,
  String filename,
  Map<String, String> fields,
) async {
  final api = AppScope.apiOf(context);
  ctx.setProgress(0, 'Enviando… 0%');
  final res = await api.upload(
    path,
    bytes: bytes,
    filename: filename,
    fields: fields,
    isCancelled: () => ctx.cancelled,
    onUploadProgress: (f) => f >= 1
        ? ctx.setProgress(null, 'Processando no servidor…')
        : ctx.setProgress(f, 'Enviando… ${(f * 100).round()}%'),
  );
  return (bytes: res.bytes, headers: res.headers);
}

// ---------------------------------------------------------------------------
// Remover metadados de imagens
// ---------------------------------------------------------------------------

typedef _ImgMeta = (SniffedKind, ImageMetaReport);

ImageMetaReport _inspect((Uint8List, SniffedKind) a) => inspectImageMetadata(a.$1, a.$2);
CleanResult _strip((Uint8List, SniffedKind) a) => stripImageMetadata(a.$1, a.$2);

/// Mostra o que cada foto revela (GPS, aparelho, data…) e gera cópias limpas,
/// sem perder qualidade.
class ImageMetadataTool extends StatefulWidget {
  const ImageMetadataTool({super.key, this.header});

  /// Fica acima do conteúdo (ex.: a escolha PDF/Imagens).
  final Widget? header;

  @override
  State<ImageMetadataTool> createState() => _ImageMetadataToolState();
}

class _ImageMetadataToolState extends State<ImageMetadataTool> with _FileCollection<ImageMetadataTool, _ImgMeta> {
  final _runner = RunController();

  @override
  Future<_ImgMeta> load(InputFile file) async {
    final kind = sniffBytes(file.bytes, file.name);
    if (!kindMatches(AcceptKind.image, kind)) {
      throw const PdfError(PdfErrorCode.invalidImage, 'Formato de imagem não suportado.');
    }
    return (kind, await compute(_inspect, (file.bytes, kind)));
  }

  @override
  void dispose() {
    _runner.dispose();
    super.dispose();
  }

  Widget _withHeader(Widget child) => widget.header == null
      ? child
      : Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [widget.header!, const SizedBox(height: 16), child],
        );

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    return ListenableBuilder(
      listenable: _runner,
      builder: (context, _) {
        final result = _runner.result;
        if (result != null) {
          return ResultView(
            tool: getTool('editar-metadados')!,
            files: result.files,
            summary: result.summary,
            onRestart: () {
              _runner.reset();
              clear();
            },
            onBack: _runner.clearResult,
          );
        }
        if (items.isEmpty) {
          return _withHeader(
            Dropzone(
              accept: AcceptKind.image,
              multiple: true,
              maxMb: localMaxMb,
              loading: loading,
              error: errors.isEmpty ? null : errors.join(' '),
              onFiles: addFiles,
              title: 'Selecionar fotos',
            ),
          );
        }
        final withData = items.where((i) => !i.data.$2.isClean).length;
        final withGps = items.where((i) => i.data.$2.hasLocation).length;
        return _withHeader(
          Workspace(
            runner: _runner,
            actionLabel: 'Remover metadados',
            cancellable: true,
            disabledReason: withData == 0 ? 'Nenhuma das imagens tem metadados para remover.' : null,
            main: Panel(
              padding: EdgeInsets.zero,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Padding(
                    padding: const EdgeInsets.all(12),
                    child: Row(
                      children: [
                        Expanded(
                          child: Text(
                            '${plural(items.length, 'imagem', 'imagens')} · ${withData == 0 ? 'nenhuma com metadados' : '$withData com metadados'}',
                            style: const TextStyle(fontWeight: FontWeight.w500),
                          ),
                        ),
                        AddFilesButton(accept: AcceptKind.image, onFiles: addFiles, label: 'Adicionar'),
                      ],
                    ),
                  ),
                  if (withGps > 0)
                    Padding(
                      padding: const EdgeInsets.fromLTRB(12, 0, 12, 12),
                      child: AppAlert.text(
                        withGps == 1
                            ? 'Uma foto guarda o local exato onde foi tirada. Quem receber o arquivo consegue ver no mapa.'
                            : '$withGps fotos guardam o local exato onde foram tiradas. Quem receber os arquivos consegue ver no mapa.',
                        tone: Tone.warning,
                        title: 'Localização encontrada',
                      ),
                    ),
                  if (errors.isNotEmpty)
                    Padding(
                      padding: const EdgeInsets.all(12),
                      child: _errorsAlert(errors, 'Algumas imagens não foram adicionadas'),
                    ),
                  Divider(height: 1, color: c.border),
                  for (var i = 0; i < items.length; i++) ...[
                    if (i > 0) Divider(height: 1, color: c.border),
                    _ImageMetaRow(item: items[i], onRemove: () => setState(() => items = [...items]..removeAt(i))),
                  ],
                ],
              ),
            ),
            options: const [
              MutedText(
                'Saem: localização (GPS), aparelho, data, autor, software, comentários, XMP, IPTC e miniaturas. '
                'A foto não é recomprimida: a qualidade fica idêntica. O perfil de cor é mantido.',
                size: 12.5,
              ),
            ],
            onAction: () => _runner.run((ctx) async {
              final out = <OutputFile>[];
              var rotated = 0;
              for (var k = 0; k < items.length; k++) {
                ctx.throwIfCancelled();
                ctx.setProgress(k / items.length, 'Limpando imagem ${k + 1} de ${items.length}…');
                final it = items[k];
                final res = await compute(_strip, (it.file.bytes, it.data.$1));
                if (res.reencoded) rotated++;
                out.add(OutputFile(it.file.name, res.bytes));
              }
              final saved = items.fold<int>(0, (s, i) => s + i.data.$2.metadataBytes);
              return RunResult(
                out,
                summary: [
                  '${plural(items.length, 'imagem limpa', 'imagens limpas')}: sem localização, aparelho, data ou autor.',
                  if (saved > 1024) '${formatBytes(saved)} de metadados removidos.',
                  if (rotated > 0) '${plural(rotated, 'foto girada', 'fotos giradas')} para manter a posição correta.',
                ].join(' '),
              );
            }),
          ),
        );
      },
    );
  }
}

class _ImageMetaRow extends StatelessWidget {
  const _ImageMetaRow({required this.item, required this.onRemove});
  final _Item<_ImgMeta> item;
  final VoidCallback onRemove;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final report = item.data.$2;
    return Padding(
      padding: const EdgeInsets.all(12),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          ClipRRect(
            borderRadius: BorderRadius.circular(8),
            child: Container(
              width: 64,
              height: 64,
              color: c.surface2,
              child: Image.memory(
                item.file.bytes,
                fit: BoxFit.cover,
                cacheWidth: 160,
                errorBuilder: (_, _, _) => Icon(Icons.image_not_supported_outlined, color: c.subtle),
              ),
            ),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  item.file.name,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(fontWeight: FontWeight.w600),
                ),
                Text(formatBytes(item.file.size), style: TextStyle(fontSize: 12, color: c.muted)),
                const SizedBox(height: 6),
                if (report.isClean)
                  Row(
                    children: [
                      Icon(Icons.verified_outlined, size: 16, color: c.brand),
                      const SizedBox(width: 6),
                      Expanded(
                        child: Text('Sem metadados: já está limpa.', style: TextStyle(fontSize: 13, color: c.brand)),
                      ),
                    ],
                  )
                else
                  for (final m in report.items)
                    Padding(
                      padding: const EdgeInsets.only(top: 3),
                      child: Row(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Icon(
                            m.label == 'Localização (GPS)'
                                ? Icons.location_on_outlined
                                : m.sensitive
                                ? Icons.visibility_outlined
                                : Icons.info_outline,
                            size: 15,
                            color: m.sensitive ? Theme.of(context).colorScheme.error : c.subtle,
                          ),
                          const SizedBox(width: 6),
                          Expanded(
                            child: Text.rich(
                              TextSpan(
                                children: [
                                  TextSpan(
                                    text: '${m.label}: ',
                                    style: const TextStyle(fontWeight: FontWeight.w600),
                                  ),
                                  TextSpan(
                                    text: m.value,
                                    style: TextStyle(color: c.muted),
                                  ),
                                ],
                              ),
                              style: const TextStyle(fontSize: 13, height: 1.35),
                            ),
                          ),
                        ],
                      ),
                    ),
              ],
            ),
          ),
          SmallIconButton(
            icon: Icons.delete_outline,
            tooltip: 'Remover ${item.file.name}',
            danger: true,
            onPressed: onRemove,
          ),
        ],
      ),
    );
  }
}
