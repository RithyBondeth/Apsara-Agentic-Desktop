import 'package:flutter/material.dart';
import 'package:path/path.dart' as p;
import 'package:provider/provider.dart';

import '../../../../domain/models/workspace_changes.dart';
import '../../../core/code/code_theme.dart';
import '../../../core/code/syntax_code_block.dart';
import '../../../core/i18n/app_strings.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/widgets/apsara_widgets.dart';
import '../../../core/widgets/smooth_transitions.dart';
import '../../chat/view_models/chat_view_model.dart';
import '../../settings/view_models/preferences_view_model.dart';
import '../view_models/workspace_changes_view_model.dart';

/// Right-hand split-pane inspector for Working-Tree Git Diffs & Turn Checkpoints (`⌘⇧D`).
class WorkspaceChangesPanel extends StatelessWidget {
  const WorkspaceChangesPanel({
    super.key,
    required this.changesVm,
    required this.chat,
    required this.workspacePath,
  });

  final WorkspaceChangesViewModel changesVm;
  final ChatViewModel chat;
  final String? workspacePath;

  static Future<bool> _confirm(
    BuildContext context, {
    required String title,
    required String body,
    required String action,
  }) async =>
      await showDialog<bool>(
        context: context,
        builder: (ctx) => AlertDialog(
          title: Text(title, style: AppTheme.serifStyle(size: 19, wght: 510, color: ctx.tokens.ink)),
          content: SizedBox(
            width: 380,
            child: Text(body, style: AppTheme.sansStyle(size: 13, wght: 420, color: ctx.tokens.inkMuted)),
          ),
          actions: [
            TextButton(onPressed: () => Navigator.of(ctx).pop(false), child: const Text('Cancel')),
            FilledButton(onPressed: () => Navigator.of(ctx).pop(true), child: Text(action)),
          ],
        ),
      ) ??
      false;

  static void _report(BuildContext context, (bool, String) result) => ApsaraToast.show(
        context,
        result.$2,
        icon: result.$1 ? Icons.check_circle_outline_rounded : Icons.error_outline_rounded,
      );

  Future<void> _discard(BuildContext context, String path) async {
    final isNew = changesVm.changes.any(
      (c) => c.path == path && (c.kind == GitChangeKind.untracked || c.kind == GitChangeKind.added),
    );
    if (!changesVm.isDemo &&
        !await _confirm(
          context,
          title: 'Discard changes?',
          body: isNew
              ? '`$path` is new and will be deleted. This cannot be undone.'
              : '`$path` will return to its last committed version. This cannot be undone.',
          action: 'Discard',
        )) {
      return;
    }
    final result = await changesVm.discardFileChange(path);
    if (context.mounted) _report(context, result);
  }

  Future<void> _undoTurn(BuildContext context, String turnId) async {
    if (!changesVm.isDemo) {
      if (chat.isRunning) return _report(context, (false, 'Stop the running turn first.'));
      final ok = await _confirm(
        context,
        title: 'Undo this turn?',
        body: 'Files this turn changed go back to how they were before it. '
            'Files edited since then are left alone.',
        action: 'Undo turn',
      );
      if (!ok) return;
    }
    final result = await changesVm.undoTurnCheckpoint(turnId);
    if (context.mounted) _report(context, result);
  }

  @override
  Widget build(BuildContext context) {
    final t = context.tokens;

    return ListenableBuilder(
      listenable: changesVm,
      builder: (context, _) {
        final selected = changesVm.selectedChange;

        return Container(
          margin: const EdgeInsets.fromLTRB(0, 10, 10, 10),
          decoration: BoxDecoration(
            color: t.card,
            borderRadius: BorderRadius.circular(8),
            border: Border.all(color: t.borderStrong),
            boxShadow: [
              BoxShadow(
                color: Colors.black.withValues(alpha: 0.06),
                blurRadius: 20,
                offset: const Offset(-2, 4),
              ),
            ],
          ),
          clipBehavior: Clip.antiAlias,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              // Header bar
              LayoutBuilder(
                builder: (context, headerConstraints) {
                  final showBranchInHeader = headerConstraints.maxWidth >= 460 && changesVm.branch != null;
                  return Container(
                    height: 50,
                    padding: const EdgeInsets.symmetric(horizontal: 12),
                    decoration: BoxDecoration(
                      color: t.sidebar.withValues(alpha: 0.6),
                      border: Border(bottom: BorderSide(color: t.border)),
                    ),
                    child: Row(
                      children: [
                        Expanded(
                          child: SingleChildScrollView(
                            scrollDirection: Axis.horizontal,
                            child: SlidingPillSegmented<ChangesInspectorTab>(
                              items: ChangesInspectorTab.values,
                              selected: changesVm.tab,
                              compact: true,
                              labelBuilder: (tab) => switch (tab) {
                                ChangesInspectorTab.changes => 'Changes (${changesVm.changes.length})',
                                ChangesInspectorTab.checkpoints => 'Checkpoints (${changesVm.checkpoints.length})',
                              },
                              onChanged: changesVm.setTab,
                            ),
                          ),
                        ),
                        const SizedBox(width: 6),
                        if (showBranchInHeader) ...[
                          Container(
                            padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                            decoration: BoxDecoration(
                              color: t.subtle,
                              borderRadius: BorderRadius.circular(6),
                            ),
                            child: Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                Icon(Icons.account_tree_outlined, size: 12, color: t.inkMuted),
                                const SizedBox(width: 5),
                                ConstrainedBox(
                                  constraints: const BoxConstraints(maxWidth: 100),
                                  child: Text(
                                    changesVm.branch!,
                                    overflow: TextOverflow.ellipsis,
                                    style: AppTheme.monoStyle(size: 11, wght: 500, color: t.inkSecondary),
                                  ),
                                ),
                              ],
                            ),
                          ),
                          const SizedBox(width: 4),
                        ],
                        ChromeIconButton(
                          icon: Icons.refresh_rounded,
                          size: 16,
                          tooltip: 'Refresh git status',
                          onPressed: () => changesVm.refresh(workspacePath),
                        ),
                        ChromeIconButton(
                          icon: Icons.close_rounded,
                          size: 17,
                          tooltip: 'Close changes pane',
                          onPressed: () => changesVm.togglePane(open: false),
                        ),
                      ],
                    ),
                  );
                },
              ),
              // Body
              Expanded(
                child: AnimatedSwitcher(
                  duration: ClaudeMotion.fast,
                  child: changesVm.tab == ChangesInspectorTab.checkpoints
                      ? _CheckpointsList(
                          key: const ValueKey('checkpoints'),
                          checkpoints: changesVm.checkpoints,
                          canRestore: changesVm.isDemo,
                          onUndo: (turnId) => _undoTurn(context, turnId),
                        )
                      : _WorkingTreeDiffBody(
                          key: const ValueKey('changes'),
                          changes: changesVm.changes,
                          selected: selected,
                          stagedPaths: changesVm.stagedPaths,
                          committing: changesVm.committing,
                          onSelect: changesVm.selectFile,
                          onToggleStage: changesVm.toggleStage,
                          onCommit: (msg) async {
                            final (ok, feedback) = await changesVm.commitChanges(msg);
                            if (!context.mounted) return false;
                            ApsaraToast.show(
                              context,
                              feedback,
                              icon: ok ? Icons.check_circle_outline_rounded : Icons.error_outline_rounded,
                            );
                            return ok;
                          },
                          onDiscard: (path) => _discard(context, path),
                          onReviewInChat: selected == null
                              ? null
                              : () => chat.send(
                                    'Review my uncommitted changes in `@${selected.path}` and check for edge cases.',
                                  ),
                        ),
                ),
              ),
              // Footer summary
              Container(
                height: 34,
                padding: const EdgeInsets.symmetric(horizontal: 14),
                decoration: BoxDecoration(
                  color: t.sidebar.withValues(alpha: 0.45),
                  border: Border(top: BorderSide(color: t.border)),
                ),
                child: Row(
                  children: [
                    Text(
                      '+${changesVm.totalAdditions}',
                      style: AppTheme.monoStyle(size: 11.5, wght: 600, color: t.success),
                    ),
                    const SizedBox(width: 8),
                    Text(
                      '-${changesVm.totalDeletions}',
                      style: AppTheme.monoStyle(size: 11.5, wght: 600, color: t.danger),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Text(
                        '${changesVm.changes.length} modified file(s)',
                        overflow: TextOverflow.ellipsis,
                        style: AppTheme.sansStyle(size: 11.5, color: t.inkFaint),
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        );
      },
    );
  }
}

enum _DiffDisplayMode {
  unified('Unified'),
  split('Split');

  const _DiffDisplayMode(this.label);
  final String label;
}

class _WorkingTreeDiffBody extends StatefulWidget {
  const _WorkingTreeDiffBody({
    super.key,
    required this.changes,
    required this.selected,
    required this.stagedPaths,
    required this.committing,
    required this.onSelect,
    required this.onToggleStage,
    required this.onCommit,
    required this.onDiscard,
    required this.onReviewInChat,
  });

  final List<WorkspaceFileChange> changes;
  final WorkspaceFileChange? selected;
  final Set<String> stagedPaths;
  final bool committing;
  final ValueChanged<String> onSelect;
  final ValueChanged<String> onToggleStage;
  final Future<bool> Function(String message) onCommit;
  final ValueChanged<String> onDiscard;
  final VoidCallback? onReviewInChat;

  @override
  State<_WorkingTreeDiffBody> createState() => _WorkingTreeDiffBodyState();
}

class _WorkingTreeDiffBodyState extends State<_WorkingTreeDiffBody> {
  final _filterController = TextEditingController();
  final _commitController = TextEditingController();
  _DiffDisplayMode _diffMode = _DiffDisplayMode.unified;

  @override
  void initState() {
    super.initState();
    _filterController.addListener(() => setState(() {}));
    _commitController.addListener(() => setState(() {}));
  }

  @override
  void dispose() {
    _filterController.dispose();
    _commitController.dispose();
    super.dispose();
  }

  Future<void> _submitCommit() async {
    final msg = _commitController.text.trim();
    if (msg.isEmpty || widget.committing) return;
    final ok = await widget.onCommit(msg);
    if (ok && mounted) {
      _commitController.clear();
    }
  }

  @override
  Widget build(BuildContext context) {
    final t = context.tokens;
    if (widget.changes.isEmpty) {
      return Center(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const ApsaraMascot(state: ApsaraMascotState.success, height: 56, interactive: false),
            const SizedBox(height: 10),
            Text(
              'Working tree clean',
              style: AppTheme.serifStyle(size: 18, wght: 510, color: t.ink),
            ),
            const SizedBox(height: 4),
            Text(
              'No uncommitted modifications detected in this workspace.',
              style: AppTheme.sansStyle(size: 12.5, color: t.inkFaint),
            ),
          ],
        ),
      );
    }

    final query = _filterController.text.trim().toLowerCase();
    final filtered = query.isEmpty
        ? widget.changes
        : [
            for (final c in widget.changes)
              if (c.path.toLowerCase().contains(query)) c,
          ];
    final selected = widget.selected;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (widget.changes.length > 1)
          Padding(
            padding: const EdgeInsets.fromLTRB(8, 8, 8, 2),
            child: Container(
              height: 30,
              padding: const EdgeInsets.symmetric(horizontal: 9),
              decoration: BoxDecoration(
                color: t.canvas,
                borderRadius: BorderRadius.circular(ApsaraRadius.sm),
                border: Border.all(color: t.border),
              ),
              child: Row(
                children: [
                  Icon(Icons.filter_list_rounded, size: 13.5, color: t.inkFaint),
                  const SizedBox(width: 7),
                  Expanded(
                    child: TextField(
                      controller: _filterController,
                      style: AppTheme.sansStyle(size: 12, wght: 430, color: t.ink),
                      decoration: InputDecoration(
                        filled: false,
                        border: InputBorder.none,
                        enabledBorder: InputBorder.none,
                        focusedBorder: InputBorder.none,
                        isDense: true,
                        contentPadding: EdgeInsets.zero,
                        hintText: 'Filter ${widget.changes.length} changed files…',
                        hintStyle: AppTheme.sansStyle(size: 12, wght: 410, color: t.inkFaint),
                      ),
                    ),
                  ),
                  if (query.isNotEmpty)
                    GestureDetector(
                      onTap: _filterController.clear,
                      child: MouseRegion(
                        cursor: SystemMouseCursors.click,
                        child: Icon(Icons.close_rounded, size: 13.5, color: t.inkFaint),
                      ),
                    ),
                ],
              ),
            ),
          ),
        // Changed files list
        ConstrainedBox(
          constraints: const BoxConstraints(maxHeight: 160),
          child: filtered.isEmpty
              ? Padding(
                  padding: const EdgeInsets.symmetric(vertical: 18, horizontal: 12),
                  child: Text(
                    'No modified files match "$query".',
                    textAlign: TextAlign.center,
                    style: AppTheme.sansStyle(size: 12, color: t.inkFaint),
                  ),
                )
              : ListView.builder(
                  shrinkWrap: true,
                  padding: const EdgeInsets.all(8),
                  itemCount: filtered.length,
                  itemBuilder: (context, i) {
                    final item = filtered[i];
                    final isSelected = item.path == selected?.path;
                    final badgeColor = switch (item.kind) {
                      GitChangeKind.added => t.success,
                      GitChangeKind.deleted => t.danger,
                      GitChangeKind.modified => t.accent,
                      GitChangeKind.untracked => t.thinkingAccent,
                    };

                    return GestureDetector(
                      onTap: () => widget.onSelect(item.path),
                      child: MouseRegion(
                        cursor: SystemMouseCursors.click,
                        child: Container(
                          margin: const EdgeInsets.only(bottom: 2),
                          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6.5),
                          decoration: BoxDecoration(
                            color: isSelected ? t.subtle : Colors.transparent,
                            borderRadius: BorderRadius.circular(ApsaraRadius.sm),
                          ),
                          child: Row(
                            children: [
                              Tooltip(
                                message: widget.stagedPaths.contains(item.path) ? 'Unstage file' : 'Stage file',
                                child: GestureDetector(
                                  onTap: () => widget.onToggleStage(item.path),
                                  child: Icon(
                                    widget.stagedPaths.contains(item.path)
                                        ? Icons.check_box_rounded
                                        : Icons.check_box_outline_blank_rounded,
                                    size: 16,
                                    color: widget.stagedPaths.contains(item.path) ? t.accent : t.inkFaint,
                                  ),
                                ),
                              ),
                              const SizedBox(width: 7),
                              Container(
                                width: 19,
                                height: 19,
                                decoration: BoxDecoration(
                                  color: badgeColor.withValues(alpha: 0.14),
                                  borderRadius: BorderRadius.circular(ApsaraRadius.xs),
                                ),
                                alignment: Alignment.center,
                                child: Text(
                                  item.kind.badge,
                                  style: AppTheme.monoStyle(size: 10.5, wght: 650, color: badgeColor),
                                ),
                              ),
                              const SizedBox(width: 9),
                              Expanded(
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Text(
                                      p.basename(item.path),
                                      overflow: TextOverflow.ellipsis,
                                      style: AppTheme.sansStyle(
                                        size: 12.5,
                                        wght: isSelected ? 550 : 450,
                                        color: t.ink,
                                        height: 1.2,
                                      ),
                                    ),
                                    Text(
                                      item.path,
                                      overflow: TextOverflow.ellipsis,
                                      style: AppTheme.monoStyle(size: 10.5, color: t.inkFaint, height: 1.2),
                                    ),
                                  ],
                                ),
                              ),
                              Text(
                                '+${item.additions}',
                                style: AppTheme.monoStyle(size: 11, wght: 550, color: t.success),
                              ),
                              const SizedBox(width: 5),
                              Text(
                                '-${item.deletions}',
                                style: AppTheme.monoStyle(size: 11, wght: 550, color: t.danger),
                              ),
                              const SizedBox(width: 4),
                              ChromeIconButton(
                                icon: Icons.undo_rounded,
                                size: 14.5,
                                tooltip: 'Discard file changes',
                                onPressed: () => widget.onDiscard(item.path),
                              ),
                            ],
                          ),
                        ),
                      ),
                    );
                  },
                ),
        ),
        Divider(color: t.border, height: 1),
        if (selected != null) ...[
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
            color: t.sidebar.withValues(alpha: 0.5),
            child: Row(
              children: [
                Expanded(
                  child: Text(
                    selected.path,
                    overflow: TextOverflow.ellipsis,
                    style: AppTheme.monoStyle(size: 11.5, wght: 500, color: t.inkSecondary),
                  ),
                ),
                const SizedBox(width: 6),
                SlidingPillSegmented<_DiffDisplayMode>(
                  items: _DiffDisplayMode.values,
                  selected: _diffMode,
                  compact: true,
                  labelBuilder: (m) => m.label,
                  onChanged: (m) => setState(() => _diffMode = m),
                ),
                const SizedBox(width: 6),
                TextButton.icon(
                  style: TextButton.styleFrom(
                    padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 3),
                    minimumSize: Size.zero,
                    foregroundColor: t.accent,
                  ),
                  onPressed: widget.onReviewInChat,
                  icon: const Icon(Icons.chat_outlined, size: 13),
                  label: const Text('Review'),
                ),
                CopyIconButton(textToCopy: selected.diff, size: 13.5),
              ],
            ),
          ),
          Divider(color: t.border, height: 1),
          Expanded(
            child: _diffMode == _DiffDisplayMode.split
                ? _SideBySideDiffView(diff: selected.diff)
                : SingleChildScrollView(
                    child: SyntaxCodeBlock(
                      code: selected.diff,
                      language: 'diff',
                      showHeader: false,
                      borderless: true,
                    ),
                  ),
          ),
        ],
        Divider(color: t.border, height: 1),
        Container(
          padding: const EdgeInsets.fromLTRB(10, 7, 10, 7),
          color: t.sidebar.withValues(alpha: 0.35),
          child: Row(
            children: [
              Expanded(
                child: Container(
                  height: 30,
                  padding: const EdgeInsets.symmetric(horizontal: 9),
                  decoration: BoxDecoration(
                    color: t.canvas,
                    borderRadius: BorderRadius.circular(ApsaraRadius.sm),
                    border: Border.all(color: t.border),
                  ),
                  alignment: Alignment.centerLeft,
                  child: TextField(
                    controller: _commitController,
                    onSubmitted: (_) => _submitCommit(),
                    style: AppTheme.sansStyle(size: 12, wght: 430, color: t.ink),
                    decoration: InputDecoration(
                      filled: false,
                      border: InputBorder.none,
                      enabledBorder: InputBorder.none,
                      focusedBorder: InputBorder.none,
                      isDense: true,
                      contentPadding: EdgeInsets.zero,
                      hintText: context.l10n.commitPlaceholder,
                      hintStyle: AppTheme.sansStyle(size: 12, wght: 410, color: t.inkFaint),
                    ),
                  ),
                ),
              ),
              const SizedBox(width: 8),
              FilledButton(
                style: FilledButton.styleFrom(
                  padding: const EdgeInsets.symmetric(horizontal: 11, vertical: 7),
                  minimumSize: const Size(0, 30),
                  textStyle: AppTheme.sansStyle(size: 11.8, wght: 560),
                ),
                onPressed: _commitController.text.trim().isEmpty || widget.committing
                    ? null
                    : _submitCommit,
                child: Text(
                  widget.committing
                      ? 'Committing…'
                      : widget.stagedPaths.isNotEmpty
                          ? 'Commit (${widget.stagedPaths.length})'
                          : context.l10n.stageAllAndCommit,
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }
}

class _SplitDiffRow {
  const _SplitDiffRow({
    this.oldLine,
    this.oldText,
    this.newLine,
    this.newText,
    this.isHunk = false,
    this.hunkHeader,
    this.isDeletion = false,
    this.isAddition = false,
  });

  final int? oldLine;
  final String? oldText;
  final int? newLine;
  final String? newText;
  final bool isHunk;
  final String? hunkHeader;
  final bool isDeletion;
  final bool isAddition;
}

/// Clean 2-column side-by-side unified diff viewer synchronized to the user's [CodeThemePalette].
class _SideBySideDiffView extends StatelessWidget {
  const _SideBySideDiffView({required this.diff});

  final String diff;

  static final _hunkRegex = RegExp(r'^@@ -(\d+)(?:,\d+)? \+(\d+)(?:,\d+)? @@');

  static List<_SplitDiffRow> _parseDiff(String raw) {
    final lines = raw.split('\n');
    final rows = <_SplitDiffRow>[];
    var oldNum = 1;
    var newNum = 1;

    var i = 0;
    while (i < lines.length) {
      final line = lines[i];
      if (line.startsWith('diff ') ||
          line.startsWith('index ') ||
          line.startsWith('--- ') ||
          line.startsWith('+++ ')) {
        i++;
        continue;
      }
      final hunk = _hunkRegex.firstMatch(line);
      if (hunk != null) {
        oldNum = int.tryParse(hunk.group(1) ?? '1') ?? 1;
        newNum = int.tryParse(hunk.group(2) ?? '1') ?? 1;
        rows.add(_SplitDiffRow(isHunk: true, hunkHeader: line));
        i++;
        continue;
      }

      // Pair consecutive `-` and `+` blocks side-by-side for crisp visual alignment
      if (line.startsWith('-') || line.startsWith('+')) {
        final dels = <String>[];
        final adds = <String>[];
        while (i < lines.length && lines[i].startsWith('-') && !lines[i].startsWith('---')) {
          dels.add(lines[i].substring(1));
          i++;
        }
        while (i < lines.length && lines[i].startsWith('+') && !lines[i].startsWith('+++')) {
          adds.add(lines[i].substring(1));
          i++;
        }
        final count = dels.length > adds.length ? dels.length : adds.length;
        for (var k = 0; k < count; k++) {
          final hasDel = k < dels.length;
          final hasAdd = k < adds.length;
          rows.add(_SplitDiffRow(
            oldLine: hasDel ? oldNum++ : null,
            oldText: hasDel ? dels[k] : null,
            newLine: hasAdd ? newNum++ : null,
            newText: hasAdd ? adds[k] : null,
            isDeletion: hasDel,
            isAddition: hasAdd,
          ));
        }
        continue;
      }

      final content = line.startsWith(' ') ? line.substring(1) : line;
      rows.add(_SplitDiffRow(
        oldLine: oldNum++,
        oldText: content,
        newLine: newNum++,
        newText: content,
      ));
      i++;
    }
    return rows;
  }

  @override
  Widget build(BuildContext context) {
    final (codeTheme, fontSize) = context.select<PreferencesViewModel, (CodeThemeId, double)>(
      (p) => (p.codeTheme, p.codeFontSize),
    );
    final palette = CodeThemePalette.resolve(codeTheme, Theme.of(context).brightness);
    final rows = _parseDiff(diff);
    final codeStyle = AppTheme.monoStyle(size: fontSize - 0.6, wght: 420, color: palette.plain, height: 1.52);
    final numStyle = AppTheme.monoStyle(size: fontSize - 1.4, wght: 420, color: palette.gutterText, height: 1.52);

    return Container(
      color: palette.background,
      child: ListView.builder(
        padding: const EdgeInsets.symmetric(vertical: 6),
        itemCount: rows.length,
        itemBuilder: (context, index) {
          final row = rows[index];
          if (row.isHunk) {
            return Container(
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 3),
              color: palette.headerBg,
              child: Text(
                row.hunkHeader ?? '@@',
                style: AppTheme.monoStyle(size: fontSize - 1.0, wght: 520, color: palette.diffHunk),
              ),
            );
          }

          return IntrinsicHeight(
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                // Left pane (old / deletions)
                Expanded(
                  child: Container(
                    color: row.isDeletion ? palette.diffDelBg : Colors.transparent,
                    padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 1),
                    child: Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        SizedBox(
                          width: 28,
                          child: Text(
                            row.oldLine != null ? '${row.oldLine}' : '',
                            textAlign: TextAlign.right,
                            style: numStyle,
                          ),
                        ),
                        const SizedBox(width: 8),
                        Expanded(
                          child: Text(
                            row.oldText ?? '',
                            style: row.isDeletion
                                ? codeStyle.copyWith(color: palette.diffDelText)
                                : codeStyle.copyWith(color: palette.plain.withValues(alpha: 0.85)),
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
                Container(width: 1, color: palette.border),
                // Right pane (new / additions)
                Expanded(
                  child: Container(
                    color: row.isAddition ? palette.diffAddBg : Colors.transparent,
                    padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 1),
                    child: Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        SizedBox(
                          width: 28,
                          child: Text(
                            row.newLine != null ? '${row.newLine}' : '',
                            textAlign: TextAlign.right,
                            style: numStyle,
                          ),
                        ),
                        const SizedBox(width: 8),
                        Expanded(
                          child: Text(
                            row.newText ?? '',
                            style: row.isAddition
                                ? codeStyle.copyWith(color: palette.diffAddText)
                                : codeStyle.copyWith(color: palette.plain.withValues(alpha: 0.85)),
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ],
            ),
          );
        },
      ),
    );
  }
}

class _CheckpointsList extends StatelessWidget {
  const _CheckpointsList({
    super.key,
    required this.checkpoints,
    required this.canRestore,
    required this.onUndo,
  });

  final List<TurnCheckpointSnapshot> checkpoints;

  /// Only showcase turns can be re-applied; a real undo is one-way.
  final bool canRestore;
  final ValueChanged<String> onUndo;

  @override
  Widget build(BuildContext context) {
    final t = context.tokens;
    if (checkpoints.isEmpty) {
      return Center(
        child: Text(
          'Turn checkpoints appear here before Apsara modifies files.',
          style: AppTheme.sansStyle(size: 13, color: t.inkFaint),
        ),
      );
    }

    return ListView.builder(
      padding: const EdgeInsets.all(14),
      itemCount: checkpoints.length,
      itemBuilder: (context, i) {
        final cp = checkpoints[i];
        return Padding(
          padding: const EdgeInsets.only(bottom: 12),
          child: HoverLiftCard(
            padding: const EdgeInsets.all(15),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Icon(
                      cp.reverted ? Icons.history_toggle_off_rounded : Icons.restore_rounded,
                      size: 16,
                      color: cp.reverted ? t.inkFaint : t.accent,
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Text(
                        cp.title,
                        style: AppTheme.sansStyle(
                          size: 13.5,
                          wght: 550,
                          color: cp.reverted ? t.inkMuted : t.ink,
                        ),
                      ),
                    ),
                    if (cp.reverted) ...[
                      Container(
                        padding: const EdgeInsets.symmetric(horizontal: 6.5, vertical: 2),
                        decoration: BoxDecoration(
                          color: t.danger.withValues(alpha: 0.12),
                          borderRadius: BorderRadius.circular(5),
                        ),
                        child: Text(
                          'REVERTED',
                          style: AppTheme.monoStyle(size: 10, wght: 650, color: t.danger),
                        ),
                      ),
                      const SizedBox(width: 8),
                    ],
                    Text(
                      cp.timestampLabel,
                      style: AppTheme.sansStyle(size: 11.5, color: t.inkFaint),
                    ),
                  ],
                ),
                const SizedBox(height: 6),
                Text(
                  cp.diffPreview,
                  style: AppTheme.sansStyle(size: 12, color: t.inkMuted),
                ),
                const SizedBox(height: 10),
                Wrap(
                  spacing: 6,
                  runSpacing: 6,
                  children: [
                    for (final f in cp.files)
                      Container(
                        padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 2.5),
                        decoration: BoxDecoration(
                          color: t.codeBg,
                          borderRadius: BorderRadius.circular(6),
                          border: Border.all(color: t.border),
                        ),
                        child: Text(
                          p.basename(f),
                          style: AppTheme.monoStyle(size: 11, color: t.inkSecondary),
                        ),
                      ),
                  ],
                ),
                if (canRestore || !cp.reverted) ...[
                  const SizedBox(height: 12),
                  Align(
                  alignment: Alignment.centerRight,
                  child: OutlinedButton.icon(
                    style: OutlinedButton.styleFrom(
                      padding: const EdgeInsets.symmetric(horizontal: 11, vertical: 6),
                      minimumSize: Size.zero,
                    ),
                    onPressed: () => onUndo(cp.turnId),
                    icon: Icon(cp.reverted ? Icons.redo_rounded : Icons.undo_rounded, size: 14),
                    label: Text(cp.reverted ? 'Restore turn' : 'Undo turn'),
                  ),
                ),
                ],
              ],
            ),
          ),
        );
      },
    );
  }
}
