import 'package:flutter/material.dart';

/// Snappy, 120fps-tuned motion tokens inspired by native macOS & Linear.
abstract final class ClaudeMotion {
  static const micro = Duration(milliseconds: 65);
  static const fast = Duration(milliseconds: 105);
  static const medium = Duration(milliseconds: 155);
  static const panel = Duration(milliseconds: 175);
  static const entrance = Duration(milliseconds: 145);

  /// Fast initial snap with a crisp, zero-drag settle.
  static const springOut = Cubic(0.2, 0.9, 0.2, 1.0);
  static const smooth = Curves.easeOutCubic;
}

/// Exact layered color scale modeled after Claude's (`--bg-000`..`--bg-400`, `--text-100`..`--text-400`).
abstract final class ClaudePalette {
  // Light scale (warm parchment & alabaster)
  static const lightBg000 = Color(0xFFFFFFFF); // Composer, popovers, artifact canvas
  static const lightBg100 = Color(0xFFFAF9F5); // Main reading canvas
  static const lightBg200 = Color(0xFFF3F1E9); // Sidebar & secondary panels
  static const lightBg300 = Color(0xFFEBE8DE); // Hover & active sidebar pill
  static const lightBg400 = Color(0xFFDFDCD0); // Pressed & strong subtle
  static const lightUserPill = Color(0xFFF0EEE6);
  static const lightCodeBg = Color(0xFFF5F4EE);
  static const lightBorder100 = Color(0xFFE6E3D8);
  static const lightBorder200 = Color(0xFFD5D1C4);
  static const lightBorder300 = Color(0xFFBEB9AA);
  static const lightText100 = Color(0xFF141413);
  static const lightText200 = Color(0xFF3D3D3A);
  static const lightText300 = Color(0xFF6B6A63);
  static const lightText400 = Color(0xFF9A988F);

  // Dark scale (warm graphite & charcoal)
  static const darkBg000 = Color(0xFF2B2A27); // Composer, popovers, elevated cards
  static const darkBg100 = Color(0xFF21201D); // Main reading canvas
  static const darkBg200 = Color(0xFF181815); // Sidebar & artifact gutter
  static const darkBg300 = Color(0xFF32312D); // Hover & active sidebar pill
  static const darkBg400 = Color(0xFF3E3D38); // Pressed & strong subtle
  static const darkUserPill = Color(0xFF2F2E2A);
  static const darkCodeBg = Color(0xFF191816);
  static const darkBorder100 = Color(0xFF363530);
  static const darkBorder200 = Color(0xFF47453F);
  static const darkBorder300 = Color(0xFF5C5A52);
  static const darkText100 = Color(0xFFEEEEEE);
  static const darkText200 = Color(0xFFD5D3CB);
  static const darkText300 = Color(0xFF9E9B92);
  static const darkText400 = Color(0xFF706D65);

  // Accents
  static const terracotta = Color(0xFFC96442);
  static const terracottaHover = Color(0xFFB65535);
  static const terracottaDark = Color(0xFFD97757);
  static const terracottaDarkHover = Color(0xFFE3886A);
  static const thinkingBlue = Color(0xFF2E6FDB);
  static const thinkingBlueDark = Color(0xFF5D9DF5);
  static const green = Color(0xFF2A7E52);
  static const greenDark = Color(0xFF4CAF7D);
  static const danger = Color(0xFFC93B3B);
  static const dangerDark = Color(0xFFE56B6B);
}

@immutable
class ApsaraTokens extends ThemeExtension<ApsaraTokens> {
  const ApsaraTokens({
    required this.bg000,
    required this.canvas,
    required this.sidebar,
    required this.card,
    required this.codeBg,
    required this.subtle,
    required this.subtleStrong,
    required this.userBubble,
    required this.border,
    required this.borderStrong,
    required this.borderFocus,
    required this.ink,
    required this.inkSecondary,
    required this.inkMuted,
    required this.inkFaint,
    required this.accent,
    required this.accentHover,
    required this.thinkingAccent,
    required this.success,
    required this.danger,
  });

  final Color bg000;
  final Color canvas;
  final Color sidebar;
  final Color card;
  final Color codeBg;
  final Color subtle;
  final Color subtleStrong;
  final Color userBubble;
  final Color border;
  final Color borderStrong;
  final Color borderFocus;
  final Color ink;
  final Color inkSecondary;
  final Color inkMuted;
  final Color inkFaint;
  final Color accent;
  final Color accentHover;
  final Color thinkingAccent;
  final Color success;
  final Color danger;

  static const light = ApsaraTokens(
    bg000: ClaudePalette.lightBg000,
    canvas: ClaudePalette.lightBg100,
    sidebar: ClaudePalette.lightBg200,
    card: ClaudePalette.lightBg000,
    codeBg: ClaudePalette.lightCodeBg,
    subtle: ClaudePalette.lightBg300,
    subtleStrong: ClaudePalette.lightBg400,
    userBubble: ClaudePalette.lightUserPill,
    border: ClaudePalette.lightBorder100,
    borderStrong: ClaudePalette.lightBorder200,
    borderFocus: ClaudePalette.lightBorder300,
    ink: ClaudePalette.lightText100,
    inkSecondary: ClaudePalette.lightText200,
    inkMuted: ClaudePalette.lightText300,
    inkFaint: ClaudePalette.lightText400,
    accent: ClaudePalette.terracotta,
    accentHover: ClaudePalette.terracottaHover,
    thinkingAccent: ClaudePalette.thinkingBlue,
    success: ClaudePalette.green,
    danger: ClaudePalette.danger,
  );

  static const dark = ApsaraTokens(
    bg000: ClaudePalette.darkBg000,
    canvas: ClaudePalette.darkBg100,
    sidebar: ClaudePalette.darkBg200,
    card: ClaudePalette.darkBg000,
    codeBg: ClaudePalette.darkCodeBg,
    subtle: ClaudePalette.darkBg300,
    subtleStrong: ClaudePalette.darkBg400,
    userBubble: ClaudePalette.darkUserPill,
    border: ClaudePalette.darkBorder100,
    borderStrong: ClaudePalette.darkBorder200,
    borderFocus: ClaudePalette.darkBorder300,
    ink: ClaudePalette.darkText100,
    inkSecondary: ClaudePalette.darkText200,
    inkMuted: ClaudePalette.darkText300,
    inkFaint: ClaudePalette.darkText400,
    accent: ClaudePalette.terracottaDark,
    accentHover: ClaudePalette.terracottaDarkHover,
    thinkingAccent: ClaudePalette.thinkingBlueDark,
    success: ClaudePalette.greenDark,
    danger: ClaudePalette.dangerDark,
  );

  @override
  ApsaraTokens copyWith() => this;

  @override
  ApsaraTokens lerp(ApsaraTokens? other, double t) {
    if (other == null) return this;
    Color l(Color a, Color b) => Color.lerp(a, b, t)!;
    return ApsaraTokens(
      bg000: l(bg000, other.bg000),
      canvas: l(canvas, other.canvas),
      sidebar: l(sidebar, other.sidebar),
      card: l(card, other.card),
      codeBg: l(codeBg, other.codeBg),
      subtle: l(subtle, other.subtle),
      subtleStrong: l(subtleStrong, other.subtleStrong),
      userBubble: l(userBubble, other.userBubble),
      border: l(border, other.border),
      borderStrong: l(borderStrong, other.borderStrong),
      borderFocus: l(borderFocus, other.borderFocus),
      ink: l(ink, other.ink),
      inkSecondary: l(inkSecondary, other.inkSecondary),
      inkMuted: l(inkMuted, other.inkMuted),
      inkFaint: l(inkFaint, other.inkFaint),
      accent: l(accent, other.accent),
      accentHover: l(accentHover, other.accentHover),
      thinkingAccent: l(thinkingAccent, other.thinkingAccent),
      success: l(success, other.success),
      danger: l(danger, other.danger),
    );
  }
}

extension ApsaraThemeX on BuildContext {
  ApsaraTokens get tokens => Theme.of(this).extension<ApsaraTokens>()!;
}

enum AppFontStyle {
  ubuntu('Ubuntu'),
  editorial('Editorial Serif'),
  inter('Inter Sans');

  const AppFontStyle(this.label);
  final String label;

  static AppFontStyle fromName(String? raw) =>
      AppFontStyle.values.firstWhere((e) => e.name == raw, orElse: () => AppFontStyle.ubuntu);
}

abstract final class AppTheme {
  static const ubuntu = 'Ubuntu';
  static const serif = 'ClaudeSerif';
  static const sans = 'ClaudeSans';
  static const mono = 'ClaudeMono';
  static const _fallback = ['NotoSansKhmer'];

  /// Active app-wide typography style (defaults to Ubuntu).
  static AppFontStyle activeFontStyle = AppFontStyle.ubuntu;

  static FontWeight _approxWeight(double wght) {
    final stepped = ((wght.clamp(100, 900) / 100).round() * 100).clamp(100, 900);
    return FontWeight.values[(stepped ~/ 100) - 1];
  }

  static FontWeight _ubuntuWeight(double wght) => wght >= 540 ? FontWeight.w700 : FontWeight.w400;

  /// Display & editorial headings/prose — renders in Ubuntu when `AppFontStyle.ubuntu` is active,
  /// or variable `Source Serif 4` in Editorial mode.
  static TextStyle serifStyle({
    double size = 16.5,
    double wght = 405,
    double? opsz,
    Color? color,
    double height = 1.66,
    double letterSpacing = -0.08,
    FontStyle fontStyle = FontStyle.normal,
  }) {
    if (activeFontStyle == AppFontStyle.ubuntu) {
      return TextStyle(
        fontFamily: ubuntu,
        fontFamilyFallback: _fallback,
        fontSize: size,
        fontWeight: _ubuntuWeight(wght),
        fontStyle: fontStyle,
        color: color,
        height: height,
        letterSpacing: letterSpacing,
      );
    }
    if (activeFontStyle == AppFontStyle.inter) {
      return sansStyle(
        size: size,
        wght: wght,
        opsz: opsz,
        color: color,
        height: height,
        letterSpacing: letterSpacing,
      ).copyWith(fontStyle: fontStyle);
    }
    final optical = (opsz ?? size).clamp(8.0, 60.0);
    return TextStyle(
      fontFamily: serif,
      fontFamilyFallback: _fallback,
      fontSize: size,
      fontWeight: _approxWeight(wght),
      fontStyle: fontStyle,
      fontVariations: [
        FontVariation('wght', wght),
        FontVariation('opsz', optical),
      ],
      color: color,
      height: height,
      letterSpacing: letterSpacing,
    );
  }

  /// UI labels, body text & controls — renders in Ubuntu when `AppFontStyle.ubuntu` is active,
  /// or variable `Inter` otherwise.
  static TextStyle sansStyle({
    double size = 14,
    double wght = 430,
    double? opsz,
    Color? color,
    double height = 1.45,
    double letterSpacing = -0.12,
  }) {
    if (activeFontStyle == AppFontStyle.ubuntu) {
      return TextStyle(
        fontFamily: ubuntu,
        fontFamilyFallback: _fallback,
        fontSize: size,
        fontWeight: _ubuntuWeight(wght),
        color: color,
        height: height,
        letterSpacing: letterSpacing,
      );
    }
    final optical = (opsz ?? size).clamp(14.0, 32.0);
    return TextStyle(
      fontFamily: sans,
      fontFamilyFallback: _fallback,
      fontSize: size,
      fontWeight: _approxWeight(wght),
      fontVariations: [
        FontVariation('wght', wght),
        FontVariation('opsz', optical),
      ],
      color: color,
      height: height,
      letterSpacing: letterSpacing,
    );
  }

  /// Variable developer monospace (`JetBrains Mono`) with continuous `wght` (100..800).
  static TextStyle monoStyle({
    double size = 12.5,
    double wght = 420,
    Color? color,
    double height = 1.55,
    double letterSpacing = 0,
  }) =>
      TextStyle(
        fontFamily: mono,
        fontFamilyFallback: _fallback,
        fontSize: size,
        fontWeight: _approxWeight(wght),
        fontVariations: [FontVariation('wght', wght)],
        fontFeatures: const [FontFeature.disable('liga'), FontFeature.tabularFigures()],
        color: color,
        height: height,
        letterSpacing: letterSpacing,
      );

  static ThemeData light() => _build(Brightness.light, ApsaraTokens.light);
  static ThemeData dark() => _build(Brightness.dark, ApsaraTokens.dark);

  static ThemeData _build(Brightness brightness, ApsaraTokens t) {
    final scheme = ColorScheme.fromSeed(
      seedColor: t.accent,
      brightness: brightness,
    ).copyWith(
      primary: t.accent,
      onPrimary: Colors.white,
      secondary: t.accent,
      surface: t.card,
      onSurface: t.ink,
      error: t.danger,
      outline: t.border,
      outlineVariant: t.borderStrong,
    );

    final primaryFamily = activeFontStyle == AppFontStyle.ubuntu ? ubuntu : sans;
    final base = ThemeData(
      useMaterial3: true,
      brightness: brightness,
      colorScheme: scheme,
      fontFamily: primaryFamily,
    );

    return base.copyWith(
      scaffoldBackgroundColor: t.canvas,
      textTheme: base.textTheme.apply(
        fontFamily: primaryFamily,
        bodyColor: t.ink,
        displayColor: t.ink,
        fontFamilyFallback: _fallback,
      ),
      dividerTheme: DividerThemeData(color: t.border, thickness: 1, space: 1),
      dialogTheme: DialogThemeData(
        backgroundColor: t.card,
        surfaceTintColor: Colors.transparent,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(18),
          side: BorderSide(color: t.border),
        ),
      ),
      popupMenuTheme: PopupMenuThemeData(
        color: t.card,
        surfaceTintColor: Colors.transparent,
        elevation: 10,
        shadowColor: Colors.black.withValues(alpha: brightness == Brightness.dark ? 0.45 : 0.12),
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(14),
          side: BorderSide(color: t.border),
        ),
      ),
      filledButtonTheme: FilledButtonThemeData(
        style: FilledButton.styleFrom(
          backgroundColor: t.accent,
          foregroundColor: Colors.white,
          elevation: 0,
          textStyle: sansStyle(size: 13.5, wght: 520),
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 11),
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
        ),
      ),
      outlinedButtonTheme: OutlinedButtonThemeData(
        style: OutlinedButton.styleFrom(
          foregroundColor: t.ink,
          side: BorderSide(color: t.borderStrong),
          textStyle: sansStyle(size: 13.5, wght: 500),
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 11),
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
        ),
      ),
      textButtonTheme: TextButtonThemeData(
        style: TextButton.styleFrom(
          foregroundColor: t.inkMuted,
          textStyle: sansStyle(size: 13.5, wght: 500),
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
        ),
      ),
      inputDecorationTheme: InputDecorationTheme(
        filled: true,
        fillColor: t.canvas,
        hintStyle: sansStyle(size: 14, wght: 410, color: t.inkFaint),
        contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(10),
          borderSide: BorderSide(color: t.border),
        ),
        enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(10),
          borderSide: BorderSide(color: t.border),
        ),
        focusedBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(10),
          borderSide: BorderSide(color: t.borderFocus, width: 1.2),
        ),
      ),
      tooltipTheme: TooltipThemeData(
        waitDuration: const Duration(milliseconds: 380),
        decoration: BoxDecoration(
          color: const Color(0xFF1F1E1C),
          borderRadius: BorderRadius.circular(7),
          border: Border.all(color: Colors.white.withValues(alpha: 0.08)),
        ),
        textStyle: sansStyle(size: 11.5, wght: 460, color: const Color(0xFFF5F4EF)),
      ),
      scrollbarTheme: ScrollbarThemeData(
        thickness: WidgetStateProperty.resolveWith((states) {
          if (states.contains(WidgetState.hovered) || states.contains(WidgetState.dragged)) {
            return 7.0;
          }
          return 5.0;
        }),
        radius: const Radius.circular(999),
        crossAxisMargin: 3,
        mainAxisMargin: 6,
        thumbColor: WidgetStateProperty.resolveWith((states) {
          final isDark = brightness == Brightness.dark;
          if (states.contains(WidgetState.dragged)) {
            return t.inkMuted.withValues(alpha: isDark ? 0.55 : 0.45);
          }
          if (states.contains(WidgetState.hovered)) {
            return t.inkMuted.withValues(alpha: isDark ? 0.40 : 0.32);
          }
          return t.inkFaint.withValues(alpha: isDark ? 0.24 : 0.20);
        }),
        trackColor: WidgetStateProperty.all(Colors.transparent),
        trackBorderColor: WidgetStateProperty.all(Colors.transparent),
      ),
      extensions: [t],
    );
  }
}
