import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/tools.dart';
import '../theme.dart';

const toolIcons = <String, IconData>{
  'combine': Icons.merge_type,
  'scissors': Icons.content_cut,
  'file-minus': Icons.playlist_remove,
  'file-output': Icons.output,
  'layout-grid': Icons.grid_view,
  'minimize-2': Icons.compress,
  'image': Icons.image_outlined,
  'file-image': Icons.photo_library_outlined,
  'file-text': Icons.text_snippet_outlined,
  'file-input': Icons.description_outlined,
  'rotate-cw': Icons.rotate_right,
  'hash': Icons.tag,
  'stamp': Icons.approval_outlined,
  'signature': Icons.draw_outlined,
  'lock': Icons.lock_outline,
  'lock-open': Icons.lock_open,
  'tags': Icons.label_outline,
  'book-open': Icons.menu_book_outlined,
  'scan-qr': Icons.qr_code_scanner,
};

/// Ícone da ferramenta sobre fundo com a cor da categoria.
class ToolIconBox extends StatelessWidget {
  const ToolIconBox(this.tool, {super.key, this.size = 44});

  final ToolDefinition tool;
  final double size;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    return Container(
      width: size,
      height: size,
      decoration: BoxDecoration(
        color: c.categorySoft[tool.category],
        borderRadius: BorderRadius.circular(size * 0.27),
      ),
      child: Icon(toolIcons[tool.icon], size: size * 0.48, color: c.category[tool.category]),
    );
  }
}

/// Cartão com borda (equivalente a `rounded-2xl border bg-surface shadow-sm`).
class Panel extends StatelessWidget {
  const Panel({super.key, required this.child, this.padding = const EdgeInsets.all(16), this.color});

  final Widget child;
  final EdgeInsetsGeometry padding;
  final Color? color;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    // Material (e não DecoratedBox) para que ListTile/InkWell desenhem o efeito de toque.
    return Material(
      color: color ?? c.surface,
      elevation: 0.5,
      shadowColor: Colors.black.withValues(alpha: 0.3),
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(18), side: BorderSide(color: c.border)),
      clipBehavior: Clip.antiAlias,
      child: Padding(padding: padding, child: child),
    );
  }
}

enum Tone { info, success, warning, danger }

class AppAlert extends StatelessWidget {
  const AppAlert({super.key, this.tone = Tone.info, this.title, required this.child, this.action});

  final Tone tone;
  final String? title;
  final Widget child;
  final Widget? action;

  factory AppAlert.text(String text, {Tone tone = Tone.info, String? title, Widget? action}) =>
      AppAlert(tone: tone, title: title, action: action, child: Text(text));

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final (fg, bg, icon) = switch (tone) {
      Tone.info => (c.info, c.infoSoft, Icons.info_outline),
      Tone.success => (c.success, c.successSoft, Icons.check_circle_outline),
      Tone.warning => (c.warning, c.warningSoft, Icons.warning_amber_rounded),
      Tone.danger => (c.danger, c.dangerSoft, Icons.error_outline),
    };
    return Semantics(
      liveRegion: tone == Tone.danger,
      child: Container(
        padding: const EdgeInsets.all(14),
        decoration: BoxDecoration(
          color: bg,
          borderRadius: BorderRadius.circular(12),
          border: Border.all(color: fg.withValues(alpha: 0.25)),
        ),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Icon(icon, size: 20, color: fg),
            const SizedBox(width: 10),
            Expanded(
              child: DefaultTextStyle.merge(
                style: TextStyle(color: c.text, fontSize: 14, height: 1.4),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    if (title != null)
                      Padding(
                        padding: const EdgeInsets.only(bottom: 4),
                        child: Text(title!, style: const TextStyle(fontWeight: FontWeight.w600)),
                      ),
                    child,
                    if (action != null) Padding(padding: const EdgeInsets.only(top: 10), child: action),
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class OptionGroup extends StatelessWidget {
  const OptionGroup({super.key, required this.title, required this.children});

  final String title;
  final List<Widget> children;

  @override
  Widget build(BuildContext context) => Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(
            title.toUpperCase(),
            style: TextStyle(fontSize: 11.5, fontWeight: FontWeight.w600, letterSpacing: 1.1, color: context.colors.subtle),
          ),
          const SizedBox(height: 12),
          ...spaced(children, 14),
        ],
      );
}

List<Widget> spaced(List<Widget> children, double gap) => [
      for (var i = 0; i < children.length; i++) ...[if (i > 0) SizedBox(height: gap, width: gap), children[i]],
    ];

class FieldLabel extends StatelessWidget {
  const FieldLabel(this.text, {super.key});
  final String text;

  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.only(bottom: 6),
        child: Text(text, style: const TextStyle(fontSize: 14, fontWeight: FontWeight.w500)),
      );
}

class SegmentOption<T> {
  const SegmentOption(this.value, this.label, {this.description, this.icon});
  final T value;
  final String label;
  final String? description;
  final IconData? icon;
}

/// Grupo de opções exclusivas (como o `Segmented` do site).
class Segmented<T> extends StatelessWidget {
  const Segmented({
    super.key,
    required this.label,
    required this.value,
    required this.options,
    required this.onChanged,
    this.vertical = false,
  });

  final String label;
  final T value;
  final List<SegmentOption<T>> options;
  final ValueChanged<T> onChanged;

  /// Uma opção por linha (com descrição).
  final bool vertical;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    Widget item(SegmentOption<T> o) {
      final on = o.value == value;
      return Semantics(
        inMutuallyExclusiveGroup: true,
        checked: on,
        button: true,
        label: o.label,
        excludeSemantics: true,
        child: Material(
          color: on ? c.brandSoft : c.surface,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(10),
            side: BorderSide(color: on ? c.brand : c.borderStrong, width: on ? 1.6 : 1),
          ),
          child: InkWell(
            borderRadius: BorderRadius.circular(10),
            onTap: () => onChanged(o.value),
            child: Padding(
              padding: EdgeInsets.symmetric(horizontal: 10, vertical: vertical ? 12 : 10),
              child: vertical
                  ? Row(
                      children: [
                        Icon(on ? Icons.radio_button_checked : Icons.radio_button_off,
                            size: 18, color: on ? c.brand : c.subtle),
                        const SizedBox(width: 10),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(o.label, style: const TextStyle(fontWeight: FontWeight.w600, fontSize: 14)),
                              if (o.description != null)
                                Text(o.description!, style: TextStyle(color: c.muted, fontSize: 12.5)),
                            ],
                          ),
                        ),
                      ],
                    )
                  : Row(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        if (o.icon != null) ...[Icon(o.icon, size: 16, color: on ? c.brand : c.muted), const SizedBox(width: 4)],
                        Flexible(
                          child: Text(
                            o.label,
                            textAlign: TextAlign.center,
                            style: TextStyle(
                              fontWeight: FontWeight.w600,
                              fontSize: 13.5,
                              color: on ? c.brand : c.text,
                            ),
                          ),
                        ),
                      ],
                    ),
            ),
          ),
        ),
      );
    }

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        FieldLabel(label),
        if (vertical)
          ...spaced([for (final o in options) item(o)], 8)
        else
          Row(children: spaced([for (final o in options) Expanded(child: item(o))], 8)),
      ],
    );
  }
}

class SliderField extends StatelessWidget {
  const SliderField({
    super.key,
    required this.label,
    required this.value,
    required this.min,
    required this.max,
    required this.onChanged,
    required this.format,
    this.divisions,
  });

  final String label;
  final double value;
  final double min;
  final double max;
  final int? divisions;
  final ValueChanged<double> onChanged;
  final String Function(double) format;

  @override
  Widget build(BuildContext context) => Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Expanded(child: Text(label, style: const TextStyle(fontSize: 14, fontWeight: FontWeight.w500))),
              Text(format(value), style: TextStyle(color: context.colors.muted, fontFeatures: const [FontFeature.tabularFigures()])),
            ],
          ),
          Slider(
            value: value.clamp(min, max),
            min: min,
            max: max,
            divisions: divisions ?? (max - min).round(),
            label: format(value),
            onChanged: (v) => onChanged(v.roundToDouble()),
          ),
        ],
      );
}

/// Campo de texto com rótulo, dica e erro.
class TextFieldBox extends StatelessWidget {
  const TextFieldBox({
    super.key,
    required this.label,
    required this.controller,
    this.hint,
    this.error,
    this.onChanged,
    this.onSubmitted,
    this.placeholder,
    this.maxLength,
    this.keyboardType,
    this.inputFormatters,
    this.obscure = false,
    this.suffix,
    this.enabled = true,
  });

  final String label;
  final TextEditingController controller;
  final String? hint;
  final String? error;
  final String? placeholder;
  final ValueChanged<String>? onChanged;
  final ValueChanged<String>? onSubmitted;
  final int? maxLength;
  final TextInputType? keyboardType;
  final List<TextInputFormatter>? inputFormatters;
  final bool obscure;
  final Widget? suffix;
  final bool enabled;

  @override
  Widget build(BuildContext context) => Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          FieldLabel(label),
          TextField(
            controller: controller,
            enabled: enabled,
            onChanged: onChanged,
            onSubmitted: onSubmitted,
            obscureText: obscure,
            keyboardType: keyboardType,
            inputFormatters: [
              if (maxLength != null) LengthLimitingTextInputFormatter(maxLength),
              ...?inputFormatters,
            ],
            decoration: InputDecoration(
              hintText: placeholder,
              helperText: error == null ? hint : null,
              errorText: error,
              suffixIcon: suffix,
            ),
          ),
        ],
      );
}

class NumberField extends StatefulWidget {
  const NumberField({super.key, required this.label, required this.value, required this.onChanged, this.min = 0, this.max});

  final String label;
  final int value;
  final int min;
  final int? max;
  final ValueChanged<int> onChanged;

  @override
  State<NumberField> createState() => _NumberFieldState();
}

class _NumberFieldState extends State<NumberField> {
  late final _ctrl = TextEditingController(text: '${widget.value}');

  @override
  void dispose() {
    _ctrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => TextFieldBox(
        label: widget.label,
        controller: _ctrl,
        keyboardType: TextInputType.number,
        inputFormatters: [FilteringTextInputFormatter.digitsOnly],
        maxLength: 5,
        onChanged: (s) {
          var v = int.tryParse(s) ?? widget.min;
          if (v < widget.min) v = widget.min;
          if (widget.max != null && v > widget.max!) v = widget.max!;
          widget.onChanged(v);
        },
      );
}

class PasswordField extends StatefulWidget {
  const PasswordField({super.key, required this.label, required this.controller, this.hint, this.error, this.onChanged, this.enabled = true});

  final String label;
  final TextEditingController controller;
  final String? hint;
  final String? error;
  final ValueChanged<String>? onChanged;
  final bool enabled;

  @override
  State<PasswordField> createState() => _PasswordFieldState();
}

class _PasswordFieldState extends State<PasswordField> {
  bool _show = false;

  @override
  Widget build(BuildContext context) => TextFieldBox(
        label: widget.label,
        controller: widget.controller,
        hint: widget.hint,
        error: widget.error,
        enabled: widget.enabled,
        onChanged: widget.onChanged,
        obscure: !_show,
        maxLength: 64,
        suffix: IconButton(
          tooltip: _show ? 'Ocultar senha' : 'Mostrar senha',
          icon: Icon(_show ? Icons.visibility_off_outlined : Icons.visibility_outlined, size: 20),
          onPressed: () => setState(() => _show = !_show),
        ),
      );
}

/// Seletor de cor: amostras prontas + campo hexadecimal.
class ColorField extends StatelessWidget {
  const ColorField({super.key, required this.label, required this.value, required this.onChanged});

  final String label;
  final String value;
  final ValueChanged<String> onChanged;

  static const swatches = ['#1f2937', '#000000', '#c4352d', '#1d4ed8', '#0c7a64', '#7340d6', '#c46a05', '#6b7280'];

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        FieldLabel(label),
        Wrap(
          spacing: 8,
          runSpacing: 8,
          children: [
            for (final s in swatches)
              Tooltip(
                message: s,
                child: InkWell(
                  customBorder: const CircleBorder(),
                  onTap: () => onChanged(s),
                  child: Container(
                    width: 28,
                    height: 28,
                    decoration: BoxDecoration(
                      color: hexToColor(s),
                      shape: BoxShape.circle,
                      border: Border.all(color: s == value.toLowerCase() ? c.brand : c.border, width: s == value.toLowerCase() ? 3 : 1),
                    ),
                  ),
                ),
              ),
          ],
        ),
      ],
    );
  }
}

Color hexToColor(String hex) {
  final m = RegExp(r'^#?([0-9a-fA-F]{6})$').firstMatch(hex.trim());
  return m == null ? Colors.black : Color(0xFF000000 | int.parse(m.group(1)!, radix: 16));
}

class CheckRow extends StatelessWidget {
  const CheckRow({super.key, required this.label, required this.value, required this.onChanged, this.description});

  final String label;
  final String? description;
  final bool value;
  final ValueChanged<bool> onChanged;

  @override
  Widget build(BuildContext context) => InkWell(
        borderRadius: BorderRadius.circular(8),
        onTap: () => onChanged(!value),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Checkbox(value: value, onChanged: (v) => onChanged(v ?? false)),
            Expanded(
              child: Padding(
                padding: const EdgeInsets.only(top: 12),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(label, style: const TextStyle(fontWeight: FontWeight.w500)),
                    if (description != null) Text(description!, style: TextStyle(color: context.colors.muted, fontSize: 12.5)),
                  ],
                ),
              ),
            ),
          ],
        ),
      );
}

class MutedText extends StatelessWidget {
  const MutedText(this.text, {super.key, this.size = 14, this.align});
  final String text;
  final double size;
  final TextAlign? align;

  @override
  Widget build(BuildContext context) =>
      Text(text, textAlign: align, style: TextStyle(color: context.colors.muted, fontSize: size, height: 1.45));
}

class CenteredSpinner extends StatelessWidget {
  const CenteredSpinner({super.key, this.label, this.minHeight = 160});
  final String? label;
  final double minHeight;

  @override
  Widget build(BuildContext context) => ConstrainedBox(
        constraints: BoxConstraints(minHeight: minHeight),
        child: Center(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              const SizedBox(width: 26, height: 26, child: CircularProgressIndicator(strokeWidth: 2.5)),
              if (label != null) ...[const SizedBox(height: 12), MutedText(label!)],
            ],
          ),
        ),
      );
}

/// Largura máxima do conteúdo, centralizado.
class Constrained extends StatelessWidget {
  const Constrained({super.key, required this.child, this.maxWidth = 1180, this.padding});
  final Widget child;
  final double maxWidth;
  final EdgeInsetsGeometry? padding;

  @override
  Widget build(BuildContext context) => Center(
        child: ConstrainedBox(
          constraints: BoxConstraints(maxWidth: maxWidth),
          child: Padding(padding: padding ?? const EdgeInsets.symmetric(horizontal: 20), child: child),
        ),
      );
}
