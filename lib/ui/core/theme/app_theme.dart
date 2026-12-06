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

/// Architectural border-radius scale shared across cards, controls, badges, and dialogs.
abstract final class ApsaraRadius {
  static const xs = 4.0;
  static const sm = 6.0;
  static const md = 8.0;
  static const lg = 10.0;
  static const pill = 999.0;
}

/// Layered Apsara Agentic architectural palette aligned with the pixel mascot:
/// Angkor Sandstone parchment (Light), Khmer Dusk obsidian (Dark),
/// Temple Gold primary accent, and Celestial Sash Azure secondary accent.
abstract final class ClaudePalette {
  // Light scale (warm Angkor sandstone & parchment)
  static const lightBg000 = Color(0xFFFCFAF2); // Composer, popovers, artifact canvas
  static const lightBg100 = Color(0xFFF4F2EA); // Main reading canvas
  static const lightBg200 = Color(0xFFEBE8DE); // Sidebar & secondary panels
  static const lightBg300 = Color(0xFFE1DDD0); // Hover & active sidebar item
  static const lightBg400 = Color(0xFFD5D0C1); // Pressed & strong subtle
  static const lightUserPill = Color(0xFFEBE7DA);
  static const lightCodeBg = Color(0xFFF0EDE3);
  static const lightBorder100 = Color(0xFFDAD6C9);
  static const lightBorder200 = Color(0xFFC2BDB0);
  static const lightBorder300 = Color(0xFFA6701C);
  static const lightText100 = Color(0xFF1A202C);
  static const lightText200 = Color(0xFF333C4E);
  static const lightText300 = Color(0xFF535C6B);
  static const lightText400 = Color(0xFF7D8594);

  // Dark scale (Khmer dusk obsidian slate)
  static const darkBg000 = Color(0xFF1C2332); // Composer, popovers, elevated cards
  static const darkBg100 = Color(0xFF12151E); // Main reading canvas
  static const darkBg200 = Color(0xFF0E1119); // Sidebar & artifact gutter
  static const darkBg300 = Color(0xFF232B3D); // Hover & active sidebar item
  static const darkBg400 = Color(0xFF2D364C); // Pressed & strong subtle
  static const darkUserPill = Color(0xFF1A202E);
  static const darkCodeBg = Color(0xFF0F131C);
  static const darkBorder100 = Color(0xFF293246);
  static const darkBorder200 = Color(0xFF3A4660);
  static const darkBorder300 = Color(0xFFEDC78B);
  static const darkText100 = Color(0xFFF3EFE7);
  static const darkText200 = Color(0xFFD5DAE5);
  static const darkText300 = Color(0xFF9BA5B9);
  static const darkText400 = Color(0xFF6B768C);

  // Apsara main brand colors (Temple Gold + Celestial Sash Azure)
  static const terracotta = Color(0xFFA66E1B); // Temple Gold (light primary)
  static const terracottaHover = Color(0xFF8C5B12);
  static const terracottaDark = Color(0xFFEDC78B); // Luminous Crown Gold (dark primary)
  static const terracottaDarkHover = Color(0xFFF7D8A5);
  static const accentInkLight = Color(0xFFFCFAF2);
  static const accentInkDark = Color(0xFF18150E);
  static const thinkingBlue = Color(0xFF2E6FD8); // Celestial Sash Azure (light)
  static const thinkingBlueDark = Color(0xFF61A4FF); // Celestial Sash Azure (dark)
  static const green = Color(0xFF2A7E52);
  static const greenDark = Color(0xFF54C488);
  static const danger = Color(0xFFC9433B);
  static const dangerDark = Color(0xFFEF6C62);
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
    required this.accentInk,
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
  final Color accentInk;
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
    accentInk: ClaudePalette.accentInkLight,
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
    accentInk: ClaudePalette.accentInkDark,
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
      accentInk: l(accentInk, other.accentInk),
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
      onPrimary: t.accentInk,
      secondary: t.thinkingAccent,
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
      textSelectionTheme: TextSelectionThemeData(
        cursorColor: t.accent,
        selectionColor: t.accent.withValues(alpha: brightness == Brightness.dark ? 0.28 : 0.20),
        selectionHandleColor: t.accent,
      ),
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
          borderRadius: BorderRadius.circular(8),
          side: BorderSide(color: t.borderStrong),
        ),
      ),
      popupMenuTheme: PopupMenuThemeData(
        color: t.card,
        surfaceTintColor: Colors.transparent,
        elevation: 10,
        shadowColor: Colors.black.withValues(alpha: brightness == Brightness.dark ? 0.45 : 0.12),
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(6),
          side: BorderSide(color: t.borderStrong),
        ),
      ),
      filledButtonTheme: FilledButtonThemeData(
        style: FilledButton.styleFrom(
          backgroundColor: t.accent,
          foregroundColor: t.accentInk,
          elevation: 0,
          textStyle: sansStyle(size: 13.5, wght: 560),
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 11),
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(5)),
        ),
      ),
      outlinedButtonTheme: OutlinedButtonThemeData(
        style: OutlinedButton.styleFrom(
          foregroundColor: t.ink,
          side: BorderSide(color: t.borderStrong),
          textStyle: sansStyle(size: 13.5, wght: 500),
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 11),
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(5)),
        ),
      ),
      textButtonTheme: TextButtonThemeData(
        style: TextButton.styleFrom(
          foregroundColor: t.inkMuted,
          textStyle: sansStyle(size: 13.5, wght: 500),
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(5)),
        ),
      ),
      inputDecorationTheme: InputDecorationTheme(
        filled: true,
        fillColor: t.canvas,
        hintStyle: sansStyle(size: 14, wght: 410, color: t.inkFaint),
        contentPadding: const EdgeInsets.symmetric(horizontal: 12, vertical: 11),
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(4),
          borderSide: BorderSide(color: t.border),
        ),
        enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(4),
          borderSide: BorderSide(color: t.border),
        ),
        focusedBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(4),
          borderSide: BorderSide(color: t.borderFocus, width: 1.25),
        ),
      ),
      tooltipTheme: TooltipThemeData(
        waitDuration: const Duration(milliseconds: 380),
        decoration: BoxDecoration(
          color: const Color(0xFF141824),
          borderRadius: BorderRadius.circular(4),
          border: Border.all(color: const Color(0xFF3A4660)),
        ),
        textStyle: monoStyle(size: 11, wght: 480, color: const Color(0xFFF3EFE7)),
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
