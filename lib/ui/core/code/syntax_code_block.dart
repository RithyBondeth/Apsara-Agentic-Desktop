import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../features/settings/view_models/preferences_view_model.dart';
import '../theme/app_theme.dart';
import '../widgets/apsara_widgets.dart';
import 'code_theme.dart';
import 'syntax_highlighter.dart';

/// Syntax-highlighted code / diff block that automatically reacts to the user's
/// chosen [CodeThemeId], font size, line numbers, and word-wrap preferences.
class SyntaxCodeBlock extends StatelessWidget {
  const SyntaxCodeBlock({
    super.key,
    required this.code,
    this.language = '',
    this.showHeader = true,
    this.borderless = false,
    this.overrideTheme,
  });

  final String code;
  final String language;
  final bool showHeader;
  final bool borderless;
  final CodeThemeId? overrideTheme;

  @override
  Widget build(BuildContext context) {
    final (codeTheme, fontSize, showNumbers, wrapLines) = context.select<
        PreferencesViewModel,
        (CodeThemeId, double, bool, bool)>(
      (p) => (p.codeTheme, p.codeFontSize, p.showLineNumbers, p.wrapCodeLines),
    );
    final brightness = Theme.of(context).brightness;
    final themeId = overrideTheme ?? codeTheme;
    final palette = CodeThemePalette.resolve(themeId, brightness);
    final lines = code.split('\n');

    final highlightedSpan = SyntaxHighlighter.highlight(
      code: code,
      palette: palette,
      language: language,
      fontSize: fontSize,
      height: 1.58,
    );

    final codeWidget = SelectableText.rich(highlightedSpan);

    Widget bodyContent;
    if (showNumbers && !wrapLines) {
      bodyContent = SingleChildScrollView(
        scrollDirection: Axis.horizontal,
        padding: const EdgeInsets.all(14),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Column(
              crossAxisAlignment: CrossAxisAlignment.end,
              children: [
                for (var i = 0; i < lines.length; i++)
                  Text(
                    '${i + 1}',
                    style: AppTheme.monoStyle(
                      size: fontSize - 0.5,
                      wght: 400,
                      color: palette.gutterText,
                      height: 1.58,
                    ),
                  ),
              ],
            ),
            const SizedBox(width: 16),
            codeWidget,
          ],
        ),
      );
    } else if (wrapLines) {
      bodyContent = Padding(
        padding: const EdgeInsets.all(14),
        child: codeWidget,
      );
    } else {
      bodyContent = SingleChildScrollView(
        scrollDirection: Axis.horizontal,
        padding: const EdgeInsets.all(14),
        child: codeWidget,
      );
    }

    if (borderless) {
      return AnimatedContainer(
        duration: ClaudeMotion.fast,
        color: palette.background,
        width: double.infinity,
        child: bodyContent,
      );
    }

    return AnimatedContainer(
      duration: ClaudeMotion.fast,
      width: double.infinity,
      margin: const EdgeInsets.symmetric(vertical: 4),
      decoration: BoxDecoration(
        color: palette.background,
        borderRadius: BorderRadius.circular(8),
        border: Border.all(color: palette.border),
      ),
      clipBehavior: Clip.antiAlias,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          if (showHeader)
            Container(
              padding: const EdgeInsets.fromLTRB(14, 6, 8, 6),
              decoration: BoxDecoration(
                color: palette.headerBg,
                border: Border(bottom: BorderSide(color: palette.border)),
              ),
              child: Row(
                children: [
                  Text(
                    language.isEmpty ? 'code' : language,
                    style: AppTheme.sansStyle(size: 11.5, wght: 510, color: palette.gutterText),
                  ),
                  const Spacer(),
                  CopyIconButton(textToCopy: code, label: 'Copy', size: 13.5),
                ],
              ),
            ),
          bodyContent,
        ],
      ),
    );
  }
}
