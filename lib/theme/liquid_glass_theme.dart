import 'package:material_ui/material_ui.dart';

/// Design tokens for PrismDM's Adaptive Light & Dark Liquid Glass language.
///
/// Inspired by iOS/macOS 26 Liquid Glass optics: translucent refractive fills,
/// directional Fresnel specular rims, inner lens highlights, and dynamic caustics.
@immutable
class LiquidGlassTokens extends ThemeExtension<LiquidGlassTokens> {
  const LiquidGlassTokens({
    required this.isDark,
    required this.canvasBase,
    required this.causticPrimary,
    required this.causticSecondary,
    required this.causticTertiary,
    required this.glassFill,
    required this.glassFillElevated,
    required this.glassFillSubtle,
    required this.glassPillFill,
    required this.specularTopLeft,
    required this.specularMid,
    required this.specularBottomRight,
    required this.innerHighlightTop,
    required this.ambientShadow,
    required this.textPrimary,
    required this.textSecondary,
    required this.textTertiary,
    required this.accent,
    required this.accentCyan,
    required this.success,
    required this.warning,
    required this.danger,
    required this.violet,
    required this.divider,
    required this.blurSigma,
    required this.blurSigmaHeavy,
  });

  final bool isDark;
  final Color canvasBase;
  final Color causticPrimary;
  final Color causticSecondary;
  final Color causticTertiary;
  final Color glassFill;
  final Color glassFillElevated;
  final Color glassFillSubtle;
  final Color glassPillFill;
  final Color specularTopLeft;
  final Color specularMid;
  final Color specularBottomRight;
  final Color innerHighlightTop;
  final Color ambientShadow;
  final Color textPrimary;
  final Color textSecondary;
  final Color textTertiary;
  final Color accent;
  final Color accentCyan;
  final Color success;
  final Color warning;
  final Color danger;
  final Color violet;
  final Color divider;
  final double blurSigma;
  final double blurSigmaHeavy;

  static const light = LiquidGlassTokens(
    isDark: false,
    canvasBase: Color(0xFFEEF3FA),
    causticPrimary: Color(0xFF7CC6FF),
    causticSecondary: Color(0xFFB5A3FF),
    causticTertiary: Color(0xFF7CE8D8),
    glassFill: Color(0x9EFFFFFF),
    glassFillElevated: Color(0xC9FFFFFF),
    glassFillSubtle: Color(0x66FFFFFF),
    glassPillFill: Color(0xB8FFFFFF),
    specularTopLeft: Color(0xFAFFFFFF),
    specularMid: Color(0x52FFFFFF),
    specularBottomRight: Color(0x90B9D8FF),
    innerHighlightTop: Color(0xA6FFFFFF),
    ambientShadow: Color(0x1714294D),
    textPrimary: Color(0xFF0C1526),
    textSecondary: Color(0xFF475569),
    textTertiary: Color(0xFF7C8AA0),
    accent: Color(0xFF007AFF),
    accentCyan: Color(0xFF00A8E8),
    success: Color(0xFF1FBF65),
    warning: Color(0xFFF59E0B),
    danger: Color(0xFFE53935),
    violet: Color(0xFF7C5CFF),
    divider: Color(0x220F172A),
    blurSigma: 22.0,
    blurSigmaHeavy: 32.0,
  );

  static const dark = LiquidGlassTokens(
    isDark: true,
    canvasBase: Color(0xFF060A14),
    causticPrimary: Color(0xFF0E6FFF),
    causticSecondary: Color(0xFF5D2BFF),
    causticTertiary: Color(0xFF00B8D9),
    glassFill: Color(0x1CFFFFFF),
    glassFillElevated: Color(0x2BFFFFFF),
    glassFillSubtle: Color(0x10FFFFFF),
    glassPillFill: Color(0x26152238),
    specularTopLeft: Color(0x70FFFFFF),
    specularMid: Color(0x12FFFFFF),
    specularBottomRight: Color(0x4764D2FF),
    innerHighlightTop: Color(0x28FFFFFF),
    ambientShadow: Color(0x66000000),
    textPrimary: Color(0xFFF5F8FF),
    textSecondary: Color(0xFFA0AEC6),
    textTertiary: Color(0xFF6B7A94),
    accent: Color(0xFF2997FF),
    accentCyan: Color(0xFF40D8FF),
    success: Color(0xFF32D76D),
    warning: Color(0xFFFFB340),
    danger: Color(0xFFFF5A5F),
    violet: Color(0xFFA78BFA),
    divider: Color(0x22FFFFFF),
    blurSigma: 24.0,
    blurSigmaHeavy: 36.0,
  );

  static LiquidGlassTokens of(BuildContext context) {
    return Theme.of(context).extension<LiquidGlassTokens>() ?? dark;
  }

  @override
  LiquidGlassTokens copyWith({
    bool? isDark,
    Color? canvasBase,
    Color? causticPrimary,
    Color? causticSecondary,
    Color? causticTertiary,
    Color? glassFill,
    Color? glassFillElevated,
    Color? glassFillSubtle,
    Color? glassPillFill,
    Color? specularTopLeft,
    Color? specularMid,
    Color? specularBottomRight,
    Color? innerHighlightTop,
    Color? ambientShadow,
    Color? textPrimary,
    Color? textSecondary,
    Color? textTertiary,
    Color? accent,
    Color? accentCyan,
    Color? success,
    Color? warning,
    Color? danger,
    Color? violet,
    Color? divider,
    double? blurSigma,
    double? blurSigmaHeavy,
  }) {
    return LiquidGlassTokens(
      isDark: isDark ?? this.isDark,
      canvasBase: canvasBase ?? this.canvasBase,
      causticPrimary: causticPrimary ?? this.causticPrimary,
      causticSecondary: causticSecondary ?? this.causticSecondary,
      causticTertiary: causticTertiary ?? this.causticTertiary,
      glassFill: glassFill ?? this.glassFill,
      glassFillElevated: glassFillElevated ?? this.glassFillElevated,
      glassFillSubtle: glassFillSubtle ?? this.glassFillSubtle,
      glassPillFill: glassPillFill ?? this.glassPillFill,
      specularTopLeft: specularTopLeft ?? this.specularTopLeft,
      specularMid: specularMid ?? this.specularMid,
      specularBottomRight: specularBottomRight ?? this.specularBottomRight,
      innerHighlightTop: innerHighlightTop ?? this.innerHighlightTop,
      ambientShadow: ambientShadow ?? this.ambientShadow,
      textPrimary: textPrimary ?? this.textPrimary,
      textSecondary: textSecondary ?? this.textSecondary,
      textTertiary: textTertiary ?? this.textTertiary,
      accent: accent ?? this.accent,
      accentCyan: accentCyan ?? this.accentCyan,
      success: success ?? this.success,
      warning: warning ?? this.warning,
      danger: danger ?? this.danger,
      violet: violet ?? this.violet,
      divider: divider ?? this.divider,
      blurSigma: blurSigma ?? this.blurSigma,
      blurSigmaHeavy: blurSigmaHeavy ?? this.blurSigmaHeavy,
    );
  }

  @override
  LiquidGlassTokens lerp(ThemeExtension<LiquidGlassTokens>? other, double t) {
    if (other is! LiquidGlassTokens) return this;
    return LiquidGlassTokens(
      isDark: t < 0.5 ? isDark : other.isDark,
      canvasBase: Color.lerp(canvasBase, other.canvasBase, t)!,
      causticPrimary: Color.lerp(causticPrimary, other.causticPrimary, t)!,
      causticSecondary:
          Color.lerp(causticSecondary, other.causticSecondary, t)!,
      causticTertiary: Color.lerp(causticTertiary, other.causticTertiary, t)!,
      glassFill: Color.lerp(glassFill, other.glassFill, t)!,
      glassFillElevated:
          Color.lerp(glassFillElevated, other.glassFillElevated, t)!,
      glassFillSubtle: Color.lerp(glassFillSubtle, other.glassFillSubtle, t)!,
      glassPillFill: Color.lerp(glassPillFill, other.glassPillFill, t)!,
      specularTopLeft: Color.lerp(specularTopLeft, other.specularTopLeft, t)!,
      specularMid: Color.lerp(specularMid, other.specularMid, t)!,
      specularBottomRight:
          Color.lerp(specularBottomRight, other.specularBottomRight, t)!,
      innerHighlightTop:
          Color.lerp(innerHighlightTop, other.innerHighlightTop, t)!,
      ambientShadow: Color.lerp(ambientShadow, other.ambientShadow, t)!,
      textPrimary: Color.lerp(textPrimary, other.textPrimary, t)!,
      textSecondary: Color.lerp(textSecondary, other.textSecondary, t)!,
      textTertiary: Color.lerp(textTertiary, other.textTertiary, t)!,
      accent: Color.lerp(accent, other.accent, t)!,
      accentCyan: Color.lerp(accentCyan, other.accentCyan, t)!,
      success: Color.lerp(success, other.success, t)!,
      warning: Color.lerp(warning, other.warning, t)!,
      danger: Color.lerp(danger, other.danger, t)!,
      violet: Color.lerp(violet, other.violet, t)!,
      divider: Color.lerp(divider, other.divider, t)!,
      blurSigma: blurSigma + (other.blurSigma - blurSigma) * t,
      blurSigmaHeavy:
          blurSigmaHeavy + (other.blurSigmaHeavy - blurSigmaHeavy) * t,
    );
  }
}

class LiquidGlassTheme {
  static ThemeData light() => _build(LiquidGlassTokens.light);
  static ThemeData dark() => _build(LiquidGlassTokens.dark);

  static ThemeData _build(LiquidGlassTokens tokens) {
    final brightness = tokens.isDark ? Brightness.dark : Brightness.light;
    final colorScheme = ColorScheme(
      brightness: brightness,
      primary: tokens.accent,
      onPrimary: Colors.white,
      secondary: tokens.accentCyan,
      onSecondary: Colors.white,
      error: tokens.danger,
      onError: Colors.white,
      surface: tokens.canvasBase,
      onSurface: tokens.textPrimary,
    );

    return ThemeData(
      useMaterial3: true,
      brightness: brightness,
      colorScheme: colorScheme,
      scaffoldBackgroundColor: Colors.transparent,
      canvasColor: tokens.canvasBase,
      dividerColor: tokens.divider,
      splashFactory: InkRipple.splashFactory,
      extensions: [tokens],
      textTheme: TextTheme(
        displaySmall: TextStyle(
          fontSize: 30,
          fontWeight: FontWeight.w700,
          letterSpacing: -0.9,
          color: tokens.textPrimary,
          height: 1.15,
        ),
        headlineSmall: TextStyle(
          fontSize: 22,
          fontWeight: FontWeight.w700,
          letterSpacing: -0.5,
          color: tokens.textPrimary,
        ),
        titleMedium: TextStyle(
          fontSize: 16,
          fontWeight: FontWeight.w600,
          letterSpacing: -0.25,
          color: tokens.textPrimary,
        ),
        titleSmall: TextStyle(
          fontSize: 14,
          fontWeight: FontWeight.w600,
          letterSpacing: -0.1,
          color: tokens.textPrimary,
        ),
        bodyMedium: TextStyle(
          fontSize: 14,
          fontWeight: FontWeight.w400,
          color: tokens.textPrimary,
          height: 1.38,
        ),
        bodySmall: TextStyle(
          fontSize: 12,
          fontWeight: FontWeight.w500,
          color: tokens.textSecondary,
        ),
        labelSmall: TextStyle(
          fontSize: 11,
          fontWeight: FontWeight.w600,
          letterSpacing: 0.25,
          color: tokens.textSecondary,
        ),
      ),
      inputDecorationTheme: InputDecorationTheme(
        filled: true,
        fillColor: tokens.glassFillSubtle,
        hintStyle: TextStyle(color: tokens.textTertiary, fontSize: 14),
        contentPadding:
            const EdgeInsets.symmetric(horizontal: 16, vertical: 13),
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(18),
          borderSide: BorderSide(color: tokens.specularTopLeft.withAlpha(90)),
        ),
        enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(18),
          borderSide: BorderSide(color: tokens.divider),
        ),
        focusedBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(18),
          borderSide: BorderSide(color: tokens.accent, width: 1.5),
        ),
      ),
      switchTheme: SwitchThemeData(
        thumbColor: WidgetStateProperty.resolveWith((states) {
          return Colors.white;
        }),
        trackColor: WidgetStateProperty.resolveWith((states) {
          if (states.contains(WidgetState.selected)) return tokens.accent;
          return tokens.divider;
        }),
        trackOutlineColor: WidgetStateProperty.all(Colors.transparent),
      ),
      sliderTheme: SliderThemeData(
        activeTrackColor: tokens.accent,
        inactiveTrackColor: tokens.divider,
        thumbColor: Colors.white,
        overlayColor: tokens.accent.withAlpha(45),
        trackHeight: 4,
      ),
    );
  }
}

/// Formats bytes into human-readable units (e.g., 128.4 MB).
String formatBytes(int bytes, {int decimals = 1}) {
  if (bytes <= 0) return '0 B';
  const suffixes = ['B', 'KB', 'MB', 'GB', 'TB'];
  var value = bytes.toDouble();
  var idx = 0;
  while (value >= 1024 && idx < suffixes.length - 1) {
    value /= 1024;
    idx++;
  }
  return '${value.toStringAsFixed(idx == 0 ? 0 : decimals)} ${suffixes[idx]}';
}

/// Formats speed in bytes/sec (e.g., 14.8 MB/s).
String formatSpeed(double bytesPerSec) {
  if (bytesPerSec <= 0) return '0 B/s';
  return '${formatBytes(bytesPerSec.round())}/s';
}

/// Formats ETA duration concisely (e.g., 2m 14s).
String formatEta(Duration? duration) {
  if (duration == null || duration.isNegative) return '—';
  final secs = duration.inSeconds;
  if (secs < 60) return '${secs}s';
  final mins = secs ~/ 60;
  final remSecs = secs % 60;
  if (mins < 60) return '${mins}m ${remSecs}s';
  final hours = mins ~/ 60;
  final remMins = mins % 60;
  return '${hours}h ${remMins}m';
}
