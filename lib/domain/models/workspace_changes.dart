import 'package:path/path.dart' as p;

/// A local file or screenshot attached to a user prompt via drag-and-drop or file picker.
class PromptAttachment {
  const PromptAttachment({
    required this.path,
    this.byteSize,
  });

  final String path;
  final int? byteSize;

  String get name => p.basename(path);

  String get extension => p.extension(path).replaceFirst('.', '').toLowerCase();

  bool get isImage => const {'png', 'jpg', 'jpeg', 'webp', 'gif', 'bmp'}.contains(extension);

  String get sizeLabel {
    final b = byteSize;
    if (b == null) return extension.isEmpty ? 'file' : extension.toUpperCase();
    if (b < 1024) return '${b}B';
    if (b < 1024 * 1024) return '${(b / 1024).toStringAsFixed(1)}KB';
    return '${(b / (1024 * 1024)).toStringAsFixed(1)}MB';
  }
}

enum GitChangeKind {
  modified('M', 'Modified'),
  added('A', 'Added'),
  deleted('D', 'Deleted'),
  untracked('U', 'Untracked');

  const GitChangeKind(this.badge, this.label);
  final String badge;
  final String label;
}

/// A staged, unstaged, or untracked file modification inside the active workspace.
class WorkspaceFileChange {
  const WorkspaceFileChange({
    required this.path,
    required this.kind,
    required this.additions,
    required this.deletions,
    required this.diff,
    this.previousPath,
    this.conflicted = false,
  });

  final String path;

  /// Where a renamed file came from.
  final String? previousPath;

  /// Has unresolved merge conflicts.
  final bool conflicted;
  final GitChangeKind kind;
  final int additions;
  final int deletions;
  final String diff;
}

/// A reversible snapshot created before an agent turn mutates workspace files.
class TurnCheckpointSnapshot {
  const TurnCheckpointSnapshot({
    required this.turnId,
    required this.title,
    required this.timestampLabel,
    required this.files,
    required this.diffPreview,
    this.reverted = false,
  });

  factory TurnCheckpointSnapshot.fromJson(Map<String, Object?> json) {
    final files = [for (final f in json['files'] as List<Object?>? ?? const []) '$f'];
    final created = DateTime.tryParse(json['createdAt'] as String? ?? '')?.toLocal();
    final title = (json['title'] as String? ?? '').trim().split('\n').first;
    return TurnCheckpointSnapshot(
      turnId: json['turnId'] as String? ?? '',
      title: title.isEmpty ? 'Agent turn' : title,
      timestampLabel: created == null ? '' : _ageLabel(DateTime.now().difference(created)),
      files: files,
      diffPreview: files.length == 1 ? '1 path changed' : '${files.length} paths changed',
      reverted: json['reverted'] as bool? ?? false,
    );
  }

  static String _ageLabel(Duration age) {
    if (age.inMinutes < 1) return 'just now';
    if (age.inHours < 1) return '${age.inMinutes}m ago';
    if (age.inDays < 1) return '${age.inHours}h ago';
    return '${age.inDays}d ago';
  }

  final String turnId;
  final String title;
  final String timestampLabel;
  final List<String> files;
  final String diffPreview;
  final bool reverted;

  TurnCheckpointSnapshot copyWith({bool? reverted}) => TurnCheckpointSnapshot(
        turnId: turnId,
        title: title,
        timestampLabel: timestampLabel,
        files: files,
        diffPreview: diffPreview,
        reverted: reverted ?? this.reverted,
      );
}
