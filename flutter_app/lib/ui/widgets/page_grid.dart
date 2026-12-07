import 'package:material_ui/material_ui.dart';
import 'package:pdfrx/pdfrx.dart';

import '../../core/errors.dart';
import '../../core/format.dart';
import '../../core/ranges.dart';
import '../theme.dart';
import 'common.dart';
import 'page_thumb.dart';

const thumbExtent = 170.0;

SliverGridDelegate thumbGridDelegate([double extent = thumbExtent, double ratio = 0.68]) =>
    SliverGridDelegateWithMaxCrossAxisExtent(
      maxCrossAxisExtent: extent,
      mainAxisSpacing: 12,
      crossAxisSpacing: 12,
      childAspectRatio: ratio,
    );

/// Grade de miniaturas com seleção por toque e por intervalo digitado.
class PageGrid extends StatefulWidget {
  const PageGrid({
    super.key,
    required this.doc,
    required this.pageCount,
    required this.selected,
    required this.onChanged,
    required this.selectionLabel,
    this.danger = false,
    this.rotationFor,
  });

  final PdfDocument? doc;
  final int pageCount;
  final Set<int> selected;
  final ValueChanged<Set<int>> onChanged;
  final String selectionLabel;

  /// Seleção com significado de "remover" (vermelho).
  final bool danger;
  final int Function(int index)? rotationFor;

  @override
  State<PageGrid> createState() => _PageGridState();
}

class _PageGridState extends State<PageGrid> {
  final _ctrl = TextEditingController();
  final _focus = FocusNode();
  String? _error;
  bool _editing = false;

  @override
  void initState() {
    super.initState();
    _ctrl.text = formatRange(widget.selected);
    _focus.addListener(() {
      if (!_focus.hasFocus && _editing) _apply(_ctrl.text);
    });
  }

  @override
  void didUpdateWidget(PageGrid old) {
    super.didUpdateWidget(old);
    if (!_editing) _ctrl.text = formatRange(widget.selected);
  }

  @override
  void dispose() {
    _ctrl.dispose();
    _focus.dispose();
    super.dispose();
  }

  void _apply(String text) {
    _editing = false;
    if (text.trim().isEmpty) {
      setState(() => _error = null);
      widget.onChanged({});
      return;
    }
    try {
      final set = parseRangeSet(text, widget.pageCount).toSet();
      setState(() => _error = null);
      widget.onChanged(set);
    } on PdfError catch (e) {
      setState(() => _error = e.message);
    }
  }

  void _toggle(int i) {
    final next = {...widget.selected};
    if (!next.remove(i)) next.add(i);
    _editing = false;
    setState(() => _error = null);
    widget.onChanged(next);
  }

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final n = widget.pageCount;
    final accent = widget.danger ? c.danger : c.brand;
    final all = {for (var i = 0; i < n; i++) i};
    return Panel(
      padding: EdgeInsets.zero,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Padding(
            padding: const EdgeInsets.all(16),
            child: Wrap(
              crossAxisAlignment: WrapCrossAlignment.end,
              spacing: 8,
              runSpacing: 8,
              children: [
                ConstrainedBox(
                  constraints: const BoxConstraints(maxWidth: 420),
                  child: TextFieldBox(
                    label: widget.selectionLabel,
                    controller: _ctrl,
                    placeholder: 'Ex.: 1-3, 5, 8-10',
                    error: _error,
                    hint:
                        '${plural(widget.selected.length, 'página selecionada', 'páginas selecionadas')} de $n. Toque nas miniaturas ou digite um intervalo.',
                    onChanged: (_) => _editing = true,
                    onSubmitted: _apply,
                  ),
                ),
                Padding(
                  padding: const EdgeInsets.only(bottom: 22),
                  child: Wrap(spacing: 4, children: [
                    TextButton(onPressed: () => widget.onChanged(all), child: const Text('Todas')),
                    TextButton(
                      onPressed: () => widget.onChanged(all.difference(widget.selected)),
                      child: const Text('Inverter'),
                    ),
                    TextButton(onPressed: () => widget.onChanged({}), child: const Text('Limpar')),
                  ]),
                ),
              ],
            ),
          ),
          Divider(height: 1, color: c.border),
          GridView.builder(
            shrinkWrap: true,
            physics: const NeverScrollableScrollPhysics(),
            padding: const EdgeInsets.all(16),
            gridDelegate: thumbGridDelegate(),
            itemCount: n,
            itemBuilder: (context, i) {
              final on = widget.selected.contains(i);
              return Semantics(
                button: true,
                selected: on,
                label: 'Página ${i + 1}${on ? ' (selecionada)' : ''}',
                excludeSemantics: true,
                child: Material(
                  color: c.surface2,
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(12),
                    side: BorderSide(color: on ? accent : Colors.transparent, width: 2),
                  ),
                  clipBehavior: Clip.antiAlias,
                  child: InkWell(
                    onTap: () => _toggle(i),
                    child: Padding(
                      padding: const EdgeInsets.all(8),
                      child: Stack(
                        children: [
                          Column(
                            children: [
                              Expanded(
                                child: PageThumb(
                                  doc: widget.doc,
                                  pageNumber: i + 1,
                                  rotation: widget.rotationFor?.call(i) ?? 0,
                                  dim: on && widget.danger,
                                ),
                              ),
                              const SizedBox(height: 6),
                              Text('${i + 1}', style: TextStyle(fontSize: 12, color: c.muted, fontWeight: FontWeight.w500)),
                            ],
                          ),
                          Positioned(
                            right: 0,
                            top: 0,
                            child: AnimatedContainer(
                              duration: const Duration(milliseconds: 150),
                              width: 24,
                              height: 24,
                              decoration: BoxDecoration(
                                shape: BoxShape.circle,
                                color: on ? accent : c.surface,
                                border: Border.all(color: on ? Colors.transparent : c.borderStrong, width: 2),
                              ),
                              child: on ? Icon(Icons.check, size: 15, color: widget.danger ? Colors.white : c.onBrand) : null,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
              );
            },
          ),
        ],
      ),
    );
  }
}
