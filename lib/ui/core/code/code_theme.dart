import 'package:flutter/material.dart';

enum CodeThemeId {
  claudeWarm('Claude Editorial', 'Adapts to light parchment & warm espresso'),
  catppuccinMocha('Catppuccin Mocha', 'Velvety pastel dark syntax'),
  tokyoNight('Tokyo Night', 'Deep indigo night with crisp cyan & violet'),
  githubClean('GitHub Clean', 'High-clarity light/dark developer classic'),
  rosePine('Rosé Pine', 'Muted Soho pine, warm gold, and soft rose'),
  oneDarkPro('One Dark Pro', 'Balanced atom charcoal with vivid tokens');

  const CodeThemeId(this.label, this.subtitle);
  final String label;
  final String subtitle;

  static CodeThemeId fromName(String? raw) =>
      CodeThemeId.values.firstWhere((e) => e.name == raw, orElse: () => CodeThemeId.claudeWarm);
}

/// Token colors & container surfaces for fenced code blocks, Artifacts, and Diffs.
@immutable
class CodeThemePalette {
  const CodeThemePalette({
    required this.background,
    required this.headerBg,
    required this.border,
    required this.gutterText,
    required this.plain,
    required this.keyword,
    required this.type,
    required this.function,
    required this.string,
    required this.number,
    required this.comment,
    required this.punctuation,
    required this.annotation,
    required this.diffAddBg,
    required this.diffAddText,
    required this.diffDelBg,
    required this.diffDelText,
    required this.diffHunk,
  });

  final Color background;
  final Color headerBg;
  final Color border;
  final Color gutterText;
  final Color plain;
  final Color keyword;
  final Color type;
  final Color function;
  final Color string;
  final Color number;
  final Color comment;
  final Color punctuation;
  final Color annotation;
  final Color diffAddBg;
  final Color diffAddText;
  final Color diffDelBg;
  final Color diffDelText;
  final Color diffHunk;

  static CodeThemePalette resolve(CodeThemeId id, Brightness appBrightness) {
    return switch (id) {
      CodeThemeId.claudeWarm =>
        appBrightness == Brightness.dark ? _claudeEspressoDark : _claudeParchmentLight,
      CodeThemeId.githubClean =>
        appBrightness == Brightness.dark ? _githubDark : _githubLight,
      CodeThemeId.catppuccinMocha => _catppuccinMocha,
      CodeThemeId.tokyoNight => _tokyoNight,
      CodeThemeId.rosePine => _rosePine,
      CodeThemeId.oneDarkPro => _oneDarkPro,
    };
  }

  static const _claudeParchmentLight = CodeThemePalette(
    background: Color(0xFFF5F3EC),
    headerBg: Color(0xFFEDEAE0),
    border: Color(0xFFE2DFD3),
    gutterText: Color(0xFFA39F93),
    plain: Color(0xFF1F1E1C),
    keyword: Color(0xFFB3472A),
    type: Color(0xFF1F6A73),
    function: Color(0xFF7D4E1D),
    string: Color(0xFF2E6B40),
    number: Color(0xFF944C7E),
    comment: Color(0xFF8B877B),
    punctuation: Color(0xFF636058),
    annotation: Color(0xFF8C5332),
    diffAddBg: Color(0x1F2A7E52),
    diffAddText: Color(0xFF1E6840),
    diffDelBg: Color(0x1FC93B3B),
    diffDelText: Color(0xFFB32D2D),
    diffHunk: Color(0xFF2E6FDB),
  );

  static const _claudeEspressoDark = CodeThemePalette(
    background: Color(0xFF191816),
    headerBg: Color(0xFF22211E),
    border: Color(0xFF35342F),
    gutterText: Color(0xFF67645C),
    plain: Color(0xFFEAE7DF),
    keyword: Color(0xFFE58665),
    type: Color(0xFF78C2C4),
    function: Color(0xFFE6BC79),
    string: Color(0xFF93C788),
    number: Color(0xFFD394C5),
    comment: Color(0xFF7A776E),
    punctuation: Color(0xFFA4A096),
    annotation: Color(0xFFDF9E76),
    diffAddBg: Color(0x244CAF7D),
    diffAddText: Color(0xFF6FD09C),
    diffDelBg: Color(0x24E56B6B),
    diffDelText: Color(0xFFF08686),
    diffHunk: Color(0xFF6DA6F8),
  );

  static const _catppuccinMocha = CodeThemePalette(
    background: Color(0xFF1E1E2E),
    headerBg: Color(0xFF181825),
    border: Color(0xFF313244),
    gutterText: Color(0xFF585B70),
    plain: Color(0xFFCDD6F4),
    keyword: Color(0xFFCBA6F7),
    type: Color(0xFFF9E2AF),
    function: Color(0xFF89B4FA),
    string: Color(0xFFA6E3A1),
    number: Color(0xFFFAB387),
    comment: Color(0xFF6C7086),
    punctuation: Color(0xFF9399B2),
    annotation: Color(0xFFF5C2E7),
    diffAddBg: Color(0x24A6E3A1),
    diffAddText: Color(0xFFA6E3A1),
    diffDelBg: Color(0x24F38BA8),
    diffDelText: Color(0xFFF38BA8),
    diffHunk: Color(0xFF89DCEB),
  );

  static const _tokyoNight = CodeThemePalette(
    background: Color(0xFF1A1B26),
    headerBg: Color(0xFF16161E),
    border: Color(0xFF292E42),
    gutterText: Color(0xFF565F89),
    plain: Color(0xFFC0CAF5),
    keyword: Color(0xFFBB9AF7),
    type: Color(0xFF2AC3DE),
    function: Color(0xFF7AA2F7),
    string: Color(0xFF9ECE6A),
    number: Color(0xFFFF9E64),
    comment: Color(0xFF565F89),
    punctuation: Color(0xFF89DDFF),
    annotation: Color(0xFFE0AF68),
    diffAddBg: Color(0x249ECE6A),
    diffAddText: Color(0xFF9ECE6A),
    diffDelBg: Color(0x24F7768E),
    diffDelText: Color(0xFFF7768E),
    diffHunk: Color(0xFF7DCFFF),
  );

  static const _githubLight = CodeThemePalette(
    background: Color(0xFFF6F8FA),
    headerBg: Color(0xFFEEF1F5),
    border: Color(0xFFD0D7DE),
    gutterText: Color(0xFF8C959F),
    plain: Color(0xFF1F2328),
    keyword: Color(0xFFCF222E),
    type: Color(0xFF953800),
    function: Color(0xFF8250DF),
    string: Color(0xFF0A3069),
    number: Color(0xFF0550AE),
    comment: Color(0xFF6E7781),
    punctuation: Color(0xFF57606A),
    annotation: Color(0xFF116329),
    diffAddBg: Color(0x221A7F37),
    diffAddText: Color(0xFF1A7F37),
    diffDelBg: Color(0x22CF222E),
    diffDelText: Color(0xFFCF222E),
    diffHunk: Color(0xFF0969DA),
  );

  static const _githubDark = CodeThemePalette(
    background: Color(0xFF0D1117),
    headerBg: Color(0xFF161B22),
    border: Color(0xFF30363D),
    gutterText: Color(0xFF6E7681),
    plain: Color(0xFFE6EDF3),
    keyword: Color(0xFFFF7B72),
    type: Color(0xFFFFA657),
    function: Color(0xFFD2A8FF),
    string: Color(0xFFA5D6FF),
    number: Color(0xFF79C0FF),
    comment: Color(0xFF8B949E),
    punctuation: Color(0xFF8B949E),
    annotation: Color(0xFF7EE787),
    diffAddBg: Color(0x263FB950),
    diffAddText: Color(0xFF56D364),
    diffDelBg: Color(0x26F85149),
    diffDelText: Color(0xFFFF7B72),
    diffHunk: Color(0xFF58A6FF),
  );

  static const _rosePine = CodeThemePalette(
    background: Color(0xFF191724),
    headerBg: Color(0xFF1F1D2E),
    border: Color(0xFF26233A),
    gutterText: Color(0xFF6E6A86),
    plain: Color(0xFFE0DEF4),
    keyword: Color(0xFF31748F),
    type: Color(0xFF9CCFD8),
    function: Color(0xFFEBBCBA),
    string: Color(0xFFF6C177),
    number: Color(0xFFC4A7E7),
    comment: Color(0xFF6E6A86),
    punctuation: Color(0xFF908CAA),
    annotation: Color(0xFFEB6F92),
    diffAddBg: Color(0x249CCFD8),
    diffAddText: Color(0xFF9CCFD8),
    diffDelBg: Color(0x24EB6F92),
    diffDelText: Color(0xFFEB6F92),
    diffHunk: Color(0xFFC4A7E7),
  );

  static const _oneDarkPro = CodeThemePalette(
    background: Color(0xFF282C34),
    headerBg: Color(0xFF21252B),
    border: Color(0xFF3A3F4B),
    gutterText: Color(0xFF636D83),
    plain: Color(0xFFABB2BF),
    keyword: Color(0xFFC678DD),
    type: Color(0xFFE5C07B),
    function: Color(0xFF61AFEF),
    string: Color(0xFF98C379),
    number: Color(0xFFD19A66),
    comment: Color(0xFF5C6370),
    punctuation: Color(0xFFABB2BF),
    annotation: Color(0xFF56B6C2),
    diffAddBg: Color(0x2498C379),
    diffAddText: Color(0xFF98C379),
    diffDelBg: Color(0x24E06C75),
    diffDelText: Color(0xFFE06C75),
    diffHunk: Color(0xFF61AFEF),
  );
}
