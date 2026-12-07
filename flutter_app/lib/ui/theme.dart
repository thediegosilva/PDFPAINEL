import 'package:material_ui/material_ui.dart';

import '../core/tools.dart';

/// Tokens de design do PDFPAINEL (os mesmos de `src/app/globals.css`).
@immutable
class AppColors extends ThemeExtension<AppColors> {
  const AppColors({
    required this.bg,
    required this.surface,
    required this.surface2,
    required this.surface3,
    required this.border,
    required this.borderStrong,
    required this.text,
    required this.muted,
    required this.subtle,
    required this.brand,
    required this.brandHover,
    required this.brandSoft,
    required this.onBrand,
    required this.danger,
    required this.dangerSoft,
    required this.success,
    required this.successSoft,
    required this.warning,
    required this.warningSoft,
    required this.info,
    required this.infoSoft,
    required this.category,
    required this.categorySoft,
  });

  final Color bg, surface, surface2, surface3, border, borderStrong, text, muted, subtle;
  final Color brand, brandHover, brandSoft, onBrand;
  final Color danger, dangerSoft, success, successSoft, warning, warningSoft, info, infoSoft;
  final Map<CategoryId, Color> category;
  final Map<CategoryId, Color> categorySoft;

  static const light = AppColors(
    bg: Color(0xFFF6F7F9),
    surface: Color(0xFFFFFFFF),
    surface2: Color(0xFFF0F2F5),
    surface3: Color(0xFFE7EAEF),
    border: Color(0xFFE2E6EB),
    borderStrong: Color(0xFFC9D0D9),
    text: Color(0xFF0D1624),
    muted: Color(0xFF566173),
    subtle: Color(0xFF848FA0),
    brand: Color(0xFF0C7A64),
    brandHover: Color(0xFF09664F),
    brandSoft: Color(0xFFE3F3EE),
    onBrand: Color(0xFFFFFFFF),
    danger: Color(0xFFC4352D),
    dangerSoft: Color(0xFFFDECEA),
    success: Color(0xFF157F3C),
    successSoft: Color(0xFFE6F6EC),
    warning: Color(0xFFA95406),
    warningSoft: Color(0xFFFDF1E1),
    info: Color(0xFF1F5FC4),
    infoSoft: Color(0xFFE8F0FD),
    category: {
      CategoryId.organizar: Color(0xFF2860D8),
      CategoryId.otimizar: Color(0xFF0C7A64),
      CategoryId.converter: Color(0xFFC46A05),
      CategoryId.editar: Color(0xFF7340D6),
      CategoryId.seguranca: Color(0xFFC92F6D),
      CategoryId.leitura: Color(0xFF0E7490),
    },
    categorySoft: {
      CategoryId.organizar: Color(0xFFE9F0FD),
      CategoryId.otimizar: Color(0xFFE3F3EE),
      CategoryId.converter: Color(0xFFFDF1E1),
      CategoryId.editar: Color(0xFFF1EBFD),
      CategoryId.seguranca: Color(0xFFFCEAF1),
      CategoryId.leitura: Color(0xFFE0F2F7),
    },
  );

  static const dark = AppColors(
    bg: Color(0xFF0A0F17),
    surface: Color(0xFF111824),
    surface2: Color(0xFF172031),
    surface3: Color(0xFF1E293C),
    border: Color(0xFF222D40),
    borderStrong: Color(0xFF33415A),
    text: Color(0xFFE8EDF4),
    muted: Color(0xFF9BA7B9),
    subtle: Color(0xFF6D798C),
    brand: Color(0xFF2FB895),
    brandHover: Color(0xFF45CBA8),
    brandSoft: Color(0xFF0E2C26),
    onBrand: Color(0xFF03140F),
    danger: Color(0xFFF0726A),
    dangerSoft: Color(0xFF3A1714),
    success: Color(0xFF4CCB7A),
    successSoft: Color(0xFF11291A),
    warning: Color(0xFFF2A54A),
    warningSoft: Color(0xFF33220C),
    info: Color(0xFF6EA2F5),
    infoSoft: Color(0xFF132440),
    category: {
      CategoryId.organizar: Color(0xFF6E9CF5),
      CategoryId.otimizar: Color(0xFF2FB895),
      CategoryId.converter: Color(0xFFF2A54A),
      CategoryId.editar: Color(0xFFA98AF2),
      CategoryId.seguranca: Color(0xFFEE7AA7),
      CategoryId.leitura: Color(0xFF22D3EE),
    },
    categorySoft: {
      CategoryId.organizar: Color(0xFF142440),
      CategoryId.otimizar: Color(0xFF0E2C26),
      CategoryId.converter: Color(0xFF33220C),
      CategoryId.editar: Color(0xFF241A3D),
      CategoryId.seguranca: Color(0xFF3A1528),
      CategoryId.leitura: Color(0xFF0B2E36),
    },
  );

  @override
  AppColors copyWith() => this;

  @override
  AppColors lerp(AppColors? other, double t) => t < 0.5 || other == null ? this : other;
}

extension AppColorsX on BuildContext {
  AppColors get colors => Theme.of(this).extension<AppColors>()!;
}

const signatureFont = 'Caveat';

ThemeData buildTheme(Brightness brightness) {
  final c = brightness == Brightness.dark ? AppColors.dark : AppColors.light;
  final scheme = ColorScheme.fromSeed(seedColor: c.brand, brightness: brightness).copyWith(
    primary: c.brand,
    onPrimary: c.onBrand,
    surface: c.surface,
    onSurface: c.text,
    error: c.danger,
    outline: c.borderStrong,
    outlineVariant: c.border,
  );
  OutlineInputBorder border(Color color, [double w = 1]) => OutlineInputBorder(
        borderRadius: BorderRadius.circular(10),
        borderSide: BorderSide(color: color, width: w),
      );
  return ThemeData(
    brightness: brightness,
    colorScheme: scheme,
    scaffoldBackgroundColor: c.bg,
    extensions: [c],
    dividerColor: c.border,
    visualDensity: VisualDensity.standard,
    textTheme: Typography.material2021(platform: TargetPlatform.android)
        .englishLike
        .merge(brightness == Brightness.dark ? Typography.whiteMountainView : Typography.blackMountainView)
        .apply(bodyColor: c.text, displayColor: c.text),
    inputDecorationTheme: InputDecorationTheme(
      isDense: true,
      filled: true,
      fillColor: c.surface,
      contentPadding: const EdgeInsets.symmetric(horizontal: 12, vertical: 12),
      border: border(c.borderStrong),
      enabledBorder: border(c.borderStrong),
      focusedBorder: border(c.brand, 2),
      errorBorder: border(c.danger),
      focusedErrorBorder: border(c.danger, 2),
      hintStyle: TextStyle(color: c.subtle),
      helperStyle: TextStyle(color: c.muted, fontSize: 12),
      helperMaxLines: 3,
      errorMaxLines: 3,
    ),
    filledButtonTheme: FilledButtonThemeData(
      style: FilledButton.styleFrom(
        backgroundColor: c.brand,
        foregroundColor: c.onBrand,
        disabledBackgroundColor: c.surface3,
        disabledForegroundColor: c.subtle,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
        padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 16),
        textStyle: const TextStyle(fontWeight: FontWeight.w600, fontSize: 15),
      ),
    ),
    outlinedButtonTheme: OutlinedButtonThemeData(
      style: OutlinedButton.styleFrom(
        foregroundColor: c.text,
        side: BorderSide(color: c.borderStrong),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
        padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 14),
        textStyle: const TextStyle(fontWeight: FontWeight.w600),
      ),
    ),
    textButtonTheme: TextButtonThemeData(
      style: TextButton.styleFrom(
        foregroundColor: c.muted,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
        textStyle: const TextStyle(fontWeight: FontWeight.w500),
      ),
    ),
    sliderTheme: SliderThemeData(activeTrackColor: c.brand, thumbColor: c.brand, inactiveTrackColor: c.surface3),
    checkboxTheme: CheckboxThemeData(
      fillColor: WidgetStateProperty.resolveWith((s) => s.contains(WidgetState.selected) ? c.brand : null),
      checkColor: WidgetStatePropertyAll(c.onBrand),
    ),
    progressIndicatorTheme: ProgressIndicatorThemeData(color: c.brand, linearTrackColor: c.surface3),
    tooltipTheme: TooltipThemeData(waitDuration: const Duration(milliseconds: 400)),
    snackBarTheme: const SnackBarThemeData(behavior: SnackBarBehavior.floating),
  );
}
