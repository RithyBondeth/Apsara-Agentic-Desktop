enum ArtifactKind { code, markdown, html, diff }

/// A standalone document, code snippet, or diff generated during a chat turn,
/// viewable in Claude Desktop's right-hand split-pane Artifacts inspector.
class ArtifactItem {
  const ArtifactItem({
    required this.id,
    required this.title,
    required this.language,
    required this.kind,
    required this.content,
    this.version = 1,
  });

  final String id;
  final String title;
  final String language;
  final ArtifactKind kind;
  final String content;
  final int version;

  String get subtitle => switch (kind) {
        ArtifactKind.diff => 'Diff · Patch',
        ArtifactKind.markdown => 'Document · Markdown',
        ArtifactKind.html => 'Interactive · HTML Preview',
        ArtifactKind.code => language.isEmpty ? 'Code' : 'Code · ${_capitalize(language)}',
      };

  int get lineCount => content.isEmpty ? 0 : content.split('\n').length;

  static String _capitalize(String s) => s.isEmpty ? s : '${s[0].toUpperCase()}${s.substring(1)}';

  static final _fencePattern = RegExp(r'```([a-zA-Z0-9_+-]*)\n([\s\S]*?)```');

  /// Extracts fenced blocks with >= 2 lines (or explicit filename comments) as Artifacts.
  static List<ArtifactItem> extractFromMarkdown(String messageId, String markdown) {
    final items = <ArtifactItem>[];
    var index = 0;
    for (final match in _fencePattern.allMatches(markdown)) {
      final lang = (match.group(1) ?? '').trim().toLowerCase();
      final body = (match.group(2) ?? '').trimRight();
      if (body.isEmpty) continue;
      final lines = body.split('\n');
      // Only elevate multi-line blocks or diffs/documents into the Artifacts panel.
      if (lines.length < 2 && lang != 'diff' && lang != 'markdown' && lang != 'md') continue;

      final kind = switch (lang) {
        'diff' || 'patch' => ArtifactKind.diff,
        'md' || 'markdown' => ArtifactKind.markdown,
        'html' || 'htm' || 'svg' => ArtifactKind.html,
        _ => ArtifactKind.code,
      };
      final title = _inferTitle(lines, lang, index + 1);
      items.add(ArtifactItem(
        id: '$messageId-art-${index++}',
        title: title,
        language: lang,
        kind: kind,
        content: body,
      ));
    }
    return items;
  }

  static String _inferTitle(List<String> lines, String lang, int ordinal) {
    final first = lines.first.trim();
    for (final prefix in ['// ', '# ', '-- ', '/* ']) {
      if (first.startsWith(prefix) && first.length < 48) {
        final candidate = first.substring(prefix.length).replaceAll('*/', '').trim();
        if (candidate.contains('.') || candidate.contains('/')) return candidate;
      }
    }
    return switch (lang) {
      'dart' => 'snippet_$ordinal.dart',
      'python' || 'py' => 'script_$ordinal.py',
      'bash' || 'sh' || 'zsh' => 'Terminal command',
      'json' => 'config_$ordinal.json',
      'diff' || 'patch' => 'Workspace changes',
      'md' || 'markdown' => 'Document draft',
      '' => 'Artifact $ordinal',
      _ => 'Snippet ($lang)',
    };
  }
}
