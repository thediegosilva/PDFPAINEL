import 'package:flutter/foundation.dart';
import 'package:material_ui/material_ui.dart';

import '../theme.dart';
import 'page_grid.dart';

/// Grade reordenável: arraste um item (no celular, toque longo) e solte sobre outro.
/// Os botões de mover (◀ ▶) no item também permitem reordenar sem arrastar.
class SortableGrid<T> extends StatefulWidget {
  const SortableGrid({
    super.key,
    required this.items,
    required this.onReorder,
    required this.itemBuilder,
    this.extent = thumbExtent,
    this.aspectRatio = 0.62,
  });

  final List<T> items;
  final ValueChanged<List<T>> onReorder;
  final Widget Function(BuildContext context, T item, int index, bool dragging) itemBuilder;
  final double extent;
  final double aspectRatio;

  @override
  State<SortableGrid<T>> createState() => _SortableGridState<T>();
}

class _SortableGridState<T> extends State<SortableGrid<T>> {
  int? _dragging;
  int? _hover;

  bool get _touch => !kIsWeb && (defaultTargetPlatform == TargetPlatform.android || defaultTargetPlatform == TargetPlatform.iOS);

  void _move(int from, int to) {
    if (from == to) return;
    final list = [...widget.items];
    final item = list.removeAt(from);
    list.insert(to, item);
    widget.onReorder(list);
  }

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    return LayoutBuilder(builder: (context, box) {
      final cols = (box.maxWidth / widget.extent).ceil().clamp(1, 999);
      final w = (box.maxWidth - 32 - (cols - 1) * 12) / cols;
      return GridView.builder(
        shrinkWrap: true,
        physics: const NeverScrollableScrollPhysics(),
        padding: const EdgeInsets.all(16),
        gridDelegate: thumbGridDelegate(widget.extent, widget.aspectRatio),
        itemCount: widget.items.length,
        itemBuilder: (context, i) {
          final item = widget.items[i];
          final child = widget.itemBuilder(context, item, i, _dragging == i);
          final feedback = Material(
            color: Colors.transparent,
            child: SizedBox(
              width: w,
              height: w / widget.aspectRatio,
              child: Opacity(opacity: 0.9, child: widget.itemBuilder(context, item, i, true)),
            ),
          );
          final draggable = _touch
              ? LongPressDraggable<int>(
                  data: i,
                  feedback: feedback,
                  childWhenDragging: Opacity(opacity: 0.3, child: child),
                  onDragStarted: () => setState(() => _dragging = i),
                  onDragEnd: (_) => setState(() => _dragging = _hover = null),
                  child: child,
                )
              : Draggable<int>(
                  data: i,
                  feedback: feedback,
                  childWhenDragging: Opacity(opacity: 0.3, child: child),
                  onDragStarted: () => setState(() => _dragging = i),
                  onDragEnd: (_) => setState(() => _dragging = _hover = null),
                  child: MouseRegion(cursor: SystemMouseCursors.grab, child: child),
                );
          return DragTarget<int>(
            onWillAcceptWithDetails: (d) {
              setState(() => _hover = i);
              return d.data != i;
            },
            onLeave: (_) => setState(() => _hover = null),
            onAcceptWithDetails: (d) => _move(d.data, i),
            builder: (context, _, _) => DecoratedBox(
              position: DecorationPosition.foreground,
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(12),
                border: _hover == i && _dragging != i ? Border.all(color: c.brand, width: 2) : null,
              ),
              child: draggable,
            ),
          );
        },
      );
    });
  }
}

/// Botões compactos para mover um item uma posição para trás/frente.
class MoveButtons extends StatelessWidget {
  const MoveButtons({super.key, required this.index, required this.count, required this.onMove, required this.label});

  final int index;
  final int count;
  final void Function(int from, int to) onMove;
  final String label;

  @override
  Widget build(BuildContext context) => Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          _Small(
            icon: Icons.chevron_left,
            tooltip: 'Mover $label para trás',
            onPressed: index > 0 ? () => onMove(index, index - 1) : null,
          ),
          _Small(
            icon: Icons.chevron_right,
            tooltip: 'Mover $label para frente',
            onPressed: index < count - 1 ? () => onMove(index, index + 1) : null,
          ),
        ],
      );
}

class SmallIconButton extends StatelessWidget {
  const SmallIconButton({super.key, required this.icon, required this.tooltip, this.onPressed, this.danger = false});
  final IconData icon;
  final String tooltip;
  final VoidCallback? onPressed;
  final bool danger;

  @override
  Widget build(BuildContext context) => _Small(icon: icon, tooltip: tooltip, onPressed: onPressed, danger: danger);
}

class _Small extends StatelessWidget {
  const _Small({required this.icon, required this.tooltip, this.onPressed, this.danger = false});
  final IconData icon;
  final String tooltip;
  final VoidCallback? onPressed;
  final bool danger;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    return IconButton(
      tooltip: tooltip,
      onPressed: onPressed,
      icon: Icon(icon, size: 18),
      color: danger ? c.danger : c.muted,
      visualDensity: VisualDensity.compact,
      constraints: const BoxConstraints(minWidth: 30, minHeight: 30),
      padding: EdgeInsets.zero,
      style: IconButton.styleFrom(
        hoverColor: danger ? c.dangerSoft : c.surface3,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
      ),
    );
  }
}

List<T> moveItem<T>(List<T> list, int from, int to) {
  final out = [...list];
  out.insert(to, out.removeAt(from));
  return out;
}
