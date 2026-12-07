import 'package:material_ui/material_ui.dart';

import '../theme.dart';
import 'common.dart';
import 'runner.dart';

const desktopBreakpoint = 1000.0;

/// Barra de ação fixa no rodapé da página (telas estreitas). A página da
/// ferramenta fornece o espaço; o [Workspace] visível o preenche.
class BottomActionSlot extends InheritedWidget {
  const BottomActionSlot({super.key, required this.slot, required super.child});

  final ValueNotifier<Widget?> slot;

  static ValueNotifier<Widget?>? of(BuildContext context) =>
      context.dependOnInheritedWidgetOfExactType<BottomActionSlot>()?.slot;

  @override
  bool updateShouldNotify(BottomActionSlot old) => old.slot != slot;
}

/// Layout padrão de configuração: conteúdo principal + painel de opções.
/// Em telas estreitas, a ação principal fica numa barra fixa no rodapé.
class Workspace extends StatefulWidget {
  const Workspace({
    super.key,
    required this.main,
    this.options = const [],
    required this.actionLabel,
    required this.onAction,
    required this.runner,
    this.disabledReason,
    this.cancellable = false,
  });

  final Widget main;
  final List<Widget> options;
  final String actionLabel;
  final VoidCallback onAction;
  final RunController runner;

  /// Quando definido, desabilita a ação e explica o motivo.
  final String? disabledReason;
  final bool cancellable;

  @override
  State<Workspace> createState() => _WorkspaceState();
}

class _WorkspaceState extends State<Workspace> {
  ValueNotifier<Widget?>? _slot;
  Widget? _posted;

  Widget _action() => _ActionBlock(
        label: widget.actionLabel,
        onAction: widget.onAction,
        runner: widget.runner,
        disabledReason: widget.disabledReason,
        cancellable: widget.cancellable,
      );

  /// Publica (ou retira) a barra de ação no espaço da página, após o frame atual.
  void _post(Widget? w) {
    final slot = _slot;
    if (slot == null) return;
    _posted = w;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (w == null) {
        if (identical(slot.value, _lastPosted)) slot.value = null;
        _lastPosted = null;
      } else if (mounted) {
        slot.value = w;
        _lastPosted = w;
      }
    });
  }

  Widget? _lastPosted;

  @override
  void dispose() {
    final slot = _slot;
    if (slot != null && identical(slot.value, _lastPosted)) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (identical(slot.value, _lastPosted)) slot.value = null;
      });
    }
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final wide = MediaQuery.sizeOf(context).width >= desktopBreakpoint;
    _slot = BottomActionSlot.of(context);
    final visible = TickerMode.of(context);
    final useSlot = !wide && _slot != null;
    final runner = widget.runner;
    if (useSlot && visible) {
      _post(_BottomBar(runner: runner, child: _action()));
    } else if (_posted != null) {
      _post(null);
    }
    final options = widget.options;
    final main = widget.main;
    return ListenableBuilder(
      listenable: runner,
      builder: (context, _) {
        final action = _action();
        final error = runner.error == null ? null : AppAlert.text(runner.error!, tone: Tone.danger);
        if (wide) {
          return Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Expanded(child: main),
              const SizedBox(width: 24),
              SizedBox(
                width: 340,
                child: Panel(
                  padding: const EdgeInsets.all(20),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: spaced([...options, ?error, action], 20),
                  ),
                ),
              ),
            ],
          );
        }
        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            main,
            if (options.isNotEmpty) ...[
              const SizedBox(height: 16),
              Panel(
                padding: const EdgeInsets.all(20),
                child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: spaced(options, 20)),
              ),
            ],
            if (!useSlot) ...[
              const SizedBox(height: 16),
              if (error != null) ...[error, const SizedBox(height: 12)],
              action,
            ],
          ],
        );
      },
    );
  }
}

/// Barra inferior com erro + ação (telas estreitas).
class _BottomBar extends StatelessWidget {
  const _BottomBar({required this.runner, required this.child});
  final RunController runner;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    return ListenableBuilder(
      listenable: runner,
      builder: (context, _) => Container(
        decoration: BoxDecoration(
          color: c.surface.withValues(alpha: 0.97),
          border: Border(top: BorderSide(color: c.border)),
          boxShadow: [BoxShadow(color: Colors.black.withValues(alpha: 0.12), blurRadius: 16, offset: const Offset(0, -4))],
        ),
        padding: const EdgeInsets.fromLTRB(16, 12, 16, 12),
        child: SafeArea(
          top: false,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              if (runner.error != null)
                ConstrainedBox(
                  constraints: const BoxConstraints(maxHeight: 112),
                  child: SingleChildScrollView(child: AppAlert.text(runner.error!, tone: Tone.danger)),
                ),
              if (runner.error != null) const SizedBox(height: 8),
              child,
            ],
          ),
        ),
      ),
    );
  }
}

class _ActionBlock extends StatelessWidget {
  const _ActionBlock({
    required this.label,
    required this.onAction,
    required this.runner,
    required this.disabledReason,
    required this.cancellable,
  });

  final String label;
  final VoidCallback onAction;
  final RunController runner;
  final String? disabledReason;
  final bool cancellable;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final busy = runner.busy;
    final p = runner.progress;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        FilledButton(
          onPressed: busy || disabledReason != null ? null : onAction,
          child: Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              if (busy) ...[
                SizedBox(width: 18, height: 18, child: CircularProgressIndicator(strokeWidth: 2, color: c.subtle)),
                const SizedBox(width: 10),
              ],
              Flexible(child: Text(busy ? p?.label ?? 'Processando…' : label, overflow: TextOverflow.ellipsis)),
            ],
          ),
        ),
        if (disabledReason != null && !busy)
          Padding(
            padding: const EdgeInsets.only(top: 8),
            child: MutedText(disabledReason!, size: 12.5, align: TextAlign.center),
          ),
        if (busy) ...[
          const SizedBox(height: 10),
          ClipRRect(
            borderRadius: BorderRadius.circular(4),
            child: LinearProgressIndicator(value: p?.value, minHeight: 6),
          ),
          if (cancellable)
            TextButton(onPressed: runner.cancel, child: const Text('Cancelar')),
        ],
      ],
    );
  }
}
