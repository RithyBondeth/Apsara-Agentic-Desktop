import 'package:flutter/material.dart';

import '../theme/app_theme.dart';
import 'code_theme.dart';

/// Fast, deterministic lexical syntax highlighter producing rich [TextSpan] trees
/// for Dart, Python, TypeScript/JS, Rust, Go, Shell, JSON/YAML, and Unified Diffs.
abstract final class SyntaxHighlighter {
  static const _keywords = {
    // Dart / TS / JS / Java / C-like
    'abstract', 'as', 'assert', 'async', 'await', 'break', 'case', 'catch', 'class',
    'const', 'continue', 'covariant', 'default', 'deferred', 'do', 'else', 'enum',
    'export', 'extends', 'extension', 'external', 'factory', 'false', 'final',
    'finally', 'for', 'From', 'function', 'get', 'hide', 'if', 'implements',
    'import', 'in', 'interface', 'is', 'late', 'let', 'library', 'mixin', 'new',
    'null', 'of', 'on', 'operator', 'part', 'rethrow', 'return', 'sealed', 'set',
    'show', 'static', 'super', 'switch', 'sync', 'this', 'throw', 'true', 'try',
    'type', 'typedef', 'var', 'void', 'when', 'while', 'with', 'yield', 'required',
    // Python / Rust / Go / Shell
    'and', 'def', 'del', 'elif', 'except', 'fn', 'from', 'global', 'impl', 'lambda',
    'match', 'mod', 'mut', 'None', 'nonlocal', 'not', 'or', 'pass', 'pub', 'raise',
    'self', 'Self', 'struct', 'trait', 'True', 'False', 'use', 'where', ' async',
    'package', 'func', 'go', 'defer', 'chan', 'select', 'echo', 'then', 'fi', 'done',
  };

  static final _tokenRegex = RegExp(
    r'(//[^\n]*|#[^\n]*|/\*[\s\S]*?\*/)' // 1: comments
    r'|("""[\s\S]*?"""|' "'''" r'[\s\S]*?' "'''" r'|"(?:\\.|[^"\\])*"|' "'" r'(?:\\.|[^' "'" r'\\])*' "'" r'|`(?:\\.|[^`\\])*`)' // 2: strings
    r'|(@[a-zA-Z_][a-zA-Z0-9_]*)' // 3: annotations / decorators
    r'|(\b0x[0-9a-fA-F_]+\b|\b\d+(?:\.\d+)?\b)' // 4: numbers
    r'|(\b[A-Z][a-zA-Z0-9_]*\b)' // 5: PascalCase types
    r'|(\b[a-zA-Z_][a-zA-Z0-9_]*\b)(?=\s*\()' // 6: function calls / declarations
    r'|(\b[a-zA-Z_][a-zA-Z0-9_]*\b)' // 7: identifiers / keywords
    r'|([{}()\[\].,:;=>+\-*/%&|^!~?<>]+)', // 8: punctuation / operators
    multiLine: true,
  );

  static const _maxCacheEntries = 64;
  static final Map<(int, int, String, int, double, double), TextSpan> _cache = {};

  static TextSpan highlight({
    required String code,
    required CodeThemePalette palette,
    String language = '',
    double fontSize = 12.6,
    double height = 1.58,
  }) {
    final lang = language.trim().toLowerCase();
    final key = (
      code.hashCode,
      code.length,
      lang,
      palette.background.toARGB32() ^ (palette.keyword.toARGB32() << 1),
      fontSize,
      height,
    );
    final cached = _cache.remove(key);
    if (cached != null) {
      // Refresh LRU recency
      _cache[key] = cached;
      return cached;
    }

    final baseStyle = AppTheme.monoStyle(size: fontSize, wght: 420, color: palette.plain, height: height);

    final TextSpan result;
    if (lang == 'diff' || lang == 'patch' || _looksLikeDiff(code)) {
      result = _highlightDiff(code, palette, baseStyle);
    } else {
      result = _highlightCode(code, palette, baseStyle);
    }

    if (_cache.length >= _maxCacheEntries) {
      _cache.remove(_cache.keys.first);
    }
    _cache[key] = result;
    return result;
  }

  static TextSpan _highlightCode(String code, CodeThemePalette palette, TextStyle baseStyle) {
    final spans = <TextSpan>[];
    var cursor = 0;

    for (final match in _tokenRegex.allMatches(code)) {
      if (match.start > cursor) {
        spans.add(TextSpan(text: code.substring(cursor, match.start), style: baseStyle));
      }
      final lexeme = match.group(0)!;
      final TextStyle tokenStyle;

      if (match.group(1) != null) {
        tokenStyle = baseStyle.copyWith(color: palette.comment, fontStyle: FontStyle.italic);
      } else if (match.group(2) != null) {
        tokenStyle = baseStyle.copyWith(color: palette.string);
      } else if (match.group(3) != null) {
        tokenStyle = baseStyle.copyWith(color: palette.annotation);
      } else if (match.group(4) != null) {
        tokenStyle = baseStyle.copyWith(color: palette.number);
      } else if (match.group(5) != null) {
        if (_keywords.contains(lexeme)) {
          tokenStyle = baseStyle.copyWith(
            color: palette.keyword,
            fontVariations: const [FontVariation('wght', 520)],
          );
        } else {
          tokenStyle = baseStyle.copyWith(color: palette.type);
        }
      } else if (match.group(6) != null) {
        if (_keywords.contains(lexeme)) {
          tokenStyle = baseStyle.copyWith(
            color: palette.keyword,
            fontVariations: const [FontVariation('wght', 520)],
          );
        } else {
          tokenStyle = baseStyle.copyWith(color: palette.function);
        }
      } else if (match.group(7) != null) {
        if (_keywords.contains(lexeme)) {
          tokenStyle = baseStyle.copyWith(
            color: palette.keyword,
            fontVariations: const [FontVariation('wght', 520)],
          );
        } else {
          tokenStyle = baseStyle;
        }
      } else {
        tokenStyle = baseStyle.copyWith(color: palette.punctuation);
      }

      spans.add(TextSpan(text: lexeme, style: tokenStyle));
      cursor = match.end;
    }

    if (cursor < code.length) {
      spans.add(TextSpan(text: code.substring(cursor), style: baseStyle));
    }

    return TextSpan(style: baseStyle, children: spans);
  }

  static bool _looksLikeDiff(String code) {
    final lines = code.split('\n');
    if (lines.length < 2) return false;
    return lines.any((l) => l.startsWith('@@ ')) ||
        (lines.any((l) => l.startsWith('+')) && lines.any((l) => l.startsWith('-')));
  }

  static TextSpan _highlightDiff(String code, CodeThemePalette palette, TextStyle baseStyle) {
    final lines = code.split('\n');
    final children = <TextSpan>[];
    for (var i = 0; i < lines.length; i++) {
      final line = lines[i];
      final suffix = i == lines.length - 1 ? '' : '\n';
      final TextStyle style;
      if (line.startsWith('@@')) {
        style = baseStyle.copyWith(color: palette.diffHunk);
      } else if (line.startsWith('+')) {
        style = baseStyle.copyWith(
          color: palette.diffAddText,
          backgroundColor: palette.diffAddBg,
        );
      } else if (line.startsWith('-')) {
        style = baseStyle.copyWith(
          color: palette.diffDelText,
          backgroundColor: palette.diffDelBg,
        );
      } else {
        style = baseStyle.copyWith(color: palette.plain.withValues(alpha: 0.85));
      }
      children.add(TextSpan(text: '$line$suffix', style: style));
    }
    return TextSpan(style: baseStyle, children: children);
  }
}
