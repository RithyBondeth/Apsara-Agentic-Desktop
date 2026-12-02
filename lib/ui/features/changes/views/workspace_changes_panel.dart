import 'package:flutter/material.dart';
import 'package:path/path.dart' as p;

import '../../../../domain/models/workspace_changes.dart';
import '../../../core/code/syntax_code_block.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/widgets/apsara_widgets.dart';
import '../../../core/widgets/smooth_transitions.dart';
import '../../chat/view_models/chat_view_model.dart';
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
                          onUndo: (turnId) {
                            final before = changesVm.checkpoints
                                .where((c) => c.turnId == turnId)
                                .firstOrNull
                                ?.reverted ??
                                false;
                            changesVm.undoTurnCheckpoint(turnId);
                            ApsaraToast.show(
                              context,
                              before ? 'Restored checkpoint $turnId' : 'Reverted checkpoint $turnId',
                              icon: Icons.history_rounded,
                            );
                          },
                        )
                      : _WorkingTreeDiffBody(
                          key: const ValueKey('changes'),
                          changes: changesVm.changes,
                          selected: selected,
                          onSelect: changesVm.selectFile,
                          onDiscard: (path) {
                            changesVm.discardFileChange(path);
                            ApsaraToast.show(
                              context,
                              'Discarded changes in ${p.basename(path)}',
                              icon: Icons.undo_rounded,
                            );
                          },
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

class _WorkingTreeDiffBody extends StatelessWidget {
  const _WorkingTreeDiffBody({
    super.key,
    required this.changes,
    required this.selected,
    required this.onSelect,
    required this.onDiscard,
    required this.onReviewInChat,
  });

  final List<WorkspaceFileChange> changes;
  final WorkspaceFileChange? selected;
  final ValueChanged<String> onSelect;
  final ValueChanged<String> onDiscard;
  final VoidCallback? onReviewInChat;

  @override
  Widget build(BuildContext context) {
    final t = context.tokens;
    if (changes.isEmpty) {
      return Center(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(Icons.check_circle_outline_rounded, size: 32, color: t.success),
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

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        // Changed files list
        ConstrainedBox(
          constraints: const BoxConstraints(maxHeight: 165),
          child: ListView.builder(
            shrinkWrap: true,
            padding: const EdgeInsets.all(8),
            itemCount: changes.length,
            itemBuilder: (context, i) {
              final item = changes[i];
              final isSelected = item.path == selected?.path;
              final badgeColor = switch (item.kind) {
                GitChangeKind.added => t.success,
                GitChangeKind.deleted => t.danger,
                GitChangeKind.modified => t.accent,
                GitChangeKind.untracked => t.thinkingAccent,
              };

              return GestureDetector(
                onTap: () => onSelect(item.path),
                child: MouseRegion(
                  cursor: SystemMouseCursors.click,
                  child: Container(
                    margin: const EdgeInsets.only(bottom: 2),
                    padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6.5),
                    decoration: BoxDecoration(
                      color: isSelected ? t.subtle : Colors.transparent,
                      borderRadius: BorderRadius.circular(8),
                    ),
                    child: Row(
                      children: [
                        Container(
                          width: 19,
                          height: 19,
                          decoration: BoxDecoration(
                            color: badgeColor.withValues(alpha: 0.14),
                            borderRadius: BorderRadius.circular(5),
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
                          onPressed: () => onDiscard(item.path),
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
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
            color: t.sidebar.withValues(alpha: 0.5),
            child: Row(
              children: [
                Expanded(
                  child: Text(
                    selected!.path,
                    overflow: TextOverflow.ellipsis,
                    style: AppTheme.monoStyle(size: 11.5, wght: 500, color: t.inkSecondary),
                  ),
                ),
                TextButton.icon(
                  style: TextButton.styleFrom(
                    padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                    minimumSize: Size.zero,
                    foregroundColor: t.accent,
                  ),
                  onPressed: onReviewInChat,
                  icon: const Icon(Icons.chat_outlined, size: 13),
                  label: const Text('Review in Chat'),
                ),
                CopyIconButton(textToCopy: selected!.diff, size: 13.5),
              ],
            ),
          ),
          Divider(color: t.border, height: 1),
          Expanded(
            child: SingleChildScrollView(
              child: SyntaxCodeBlock(
                code: selected!.diff,
                language: 'diff',
                showHeader: false,
                borderless: true,
              ),
            ),
          ),
        ],
      ],
    );
  }
}

class _CheckpointsList extends StatelessWidget {
  const _CheckpointsList({
    super.key,
    required this.checkpoints,
    required this.onUndo,
  });

  final List<TurnCheckpointSnapshot> checkpoints;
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
            ),
          ),
        );
      },
    );
  }
}
