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
  });

  final String path;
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
