import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../../../domain/models/platform_models.dart';
import '../../../core/i18n/app_strings.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/widgets/apsara_widgets.dart';
import '../../changes/view_models/workspace_changes_view_model.dart';
import '../../chat/view_models/chat_view_model.dart';
import '../../platform/view_models/platform_view_model.dart';
import '../../workspace/view_models/workspace_view_model.dart';

/// Slim native desktop status bar (Zed/Cursor inspired) pinned beneath the viewport.
///
/// Surfaces live engine status, active Git branch & modified file count, a persistent
/// mini [ApsaraMascot] whenever an agent turn is running or awaiting approval,
/// active model, and one-click triggers for `⌘K` Command Palette and `⌘J` Engine Logs.
class WorkspaceStatusBar extends StatelessWidget {
  const WorkspaceStatusBar({
    super.key,
    required this.isMock,
    required this.outputDrawerOpen,
    required this.onToggleOutputDrawer,
    required this.onToggleChangesSplit,
    required this.onOpenCommandPalette,
  });

  final bool isMock;
  final bool outputDrawerOpen;
  final VoidCallback onToggleOutputDrawer;
  final VoidCallback onToggleChangesSplit;
  final VoidCallback onOpenCommandPalette;

  @override
  Widget build(BuildContext context) {
    final t = context.tokens;
    final l10n = context.l10n;
    final (wsStatus, model) = context.select<WorkspaceViewModel, (ConnectionStatus, String?)>(
      (w) => (w.status, w.model),
    );
    final (isRunning, hasPendingApproval, enabledTools, mode) =
        context.select<ChatViewModel, (bool, bool, int, AgentExecutionMode)>(
      (c) => (c.isRunning, c.pendingApproval != null, c.enabledConnectorCount, c.executionMode),
    );
    final (branch, changesCount, changesOpen) =
        context.select<WorkspaceChangesViewModel, (String?, int, bool)>(
      (c) => (c.branch, c.changes.length, c.paneOpen),
    );
    final section = context.select<PlatformViewModel, NavSection>((p) => p.section);

    final (statusColor, statusLabel) = switch (wsStatus) {
      ConnectionStatus.connected => (
          t.success,
          isMock ? l10n.previewEngine : l10n.liveCliEngine,
        ),
      ConnectionStatus.connecting => (t.accent, l10n.connecting),
      ConnectionStatus.failed => (t.danger, l10n.engineOffline),
      ConnectionStatus.idle => (t.inkFaint, l10n.standby),
    };

    final showMascotActivity = isRunning || hasPendingApproval;
    final mascotState = hasPendingApproval
        ? ApsaraMascotState.approval
        : mode == AgentExecutionMode.plan
            ? ApsaraMascotState.thinking
            : ApsaraMascotState.tools;
    final activityLabel = hasPendingApproval
        ? l10n.approvalNeeded
        : section == NavSection.chat
            ? l10n.agentActive
            : l10n.runningInChat;

    return LayoutBuilder(
      builder: (context, constraints) {
        final wide = constraints.maxWidth >= 760;
        final medium = constraints.maxWidth >= 520;

        return Container(
          height: 27,
          padding: const EdgeInsets.symmetric(horizontal: 10),
          decoration: BoxDecoration(
            color: t.sidebar,
            border: Border(top: BorderSide(color: t.border)),
          ),
          child: Row(
            children: [
              Expanded(
                child: SingleChildScrollView(
                  scrollDirection: Axis.horizontal,
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      _StatusBarButton(
                        tooltip: 'Toggle Engine Output drawer (⌘J)',
                        active: outputDrawerOpen,
                        onTap: onToggleOutputDrawer,
                        child: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            PixelStatusLed(color: statusColor, size: 5.5),
                            const SizedBox(width: 6),
                            Text(
                              statusLabel,
                              style: AppTheme.monoStyle(
                                size: 11,
                                wght: 480,
                                color: outputDrawerOpen ? t.accent : t.inkMuted,
                                height: 1.1,
                              ),
                            ),
                          ],
                        ),
                      ),
                      if (branch != null && branch.isNotEmpty) ...[
                        _StatusDivider(),
                        _StatusBarButton(
                          tooltip: 'Inspect Git changes & checkpoints (⌘⇧D)',
                          active: changesOpen,
                          onTap: onToggleChangesSplit,
                          child: Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Icon(
                                Icons.call_split_rounded,
                                size: 12.5,
                                color: changesOpen ? t.accent : t.inkMuted,
                              ),
                              const SizedBox(width: 4),
                              ConstrainedBox(
                                constraints: const BoxConstraints(maxWidth: 180),
                                child: Text(
                                  branch,
                                  overflow: TextOverflow.ellipsis,
                                  style: AppTheme.monoStyle(
                                    size: 11,
                                    wght: 470,
                                    color: changesOpen ? t.accent : t.inkSecondary,
                                    height: 1.1,
                                  ),
                                ),
                              ),
                              if (changesCount > 0) ...[
                                const SizedBox(width: 5),
                                Container(
                                  padding: const EdgeInsets.symmetric(horizontal: 4.5, vertical: 0.5),
                                  decoration: BoxDecoration(
                                    color: t.accent.withValues(alpha: 0.16),
                                    borderRadius: BorderRadius.circular(ApsaraRadius.xs),
                                  ),
                                  child: Text(
                                    '$changesCount',
                                    style: AppTheme.monoStyle(
                                      size: 10,
                                      wght: 600,
                                      color: t.accent,
                                      height: 1.1,
                                    ),
                                  ),
                                ),
                              ],
                            ],
                          ),
                        ),
                      ],
                      if (showMascotActivity) ...[
                        _StatusDivider(),
                        _StatusBarButton(
                          tooltip: 'Jump to active agent turn',
                          active: hasPendingApproval,
                          onTap: () => context.read<PlatformViewModel>().setSection(NavSection.chat),
                          child: Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              ApsaraMascot(
                                state: mascotState,
                                height: 18,
                                interactive: false,
                                showAura: false,
                              ),
                              const SizedBox(width: 5),
                              Text(
                                activityLabel,
                                style: AppTheme.sansStyle(
                                  size: 11,
                                  wght: 540,
                                  color: hasPendingApproval ? t.accent : t.thinkingAccent,
                                  height: 1.1,
                                ),
                              ),
                            ],
                          ),
                        ),
                      ],
                    ],
                  ),
                ),
              ),
              const SizedBox(width: 8),
              if (wide && model != null && model.isNotEmpty) ...[
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 6),
                  child: Text(
                    model,
                    overflow: TextOverflow.ellipsis,
                    style: AppTheme.monoStyle(size: 10.8, wght: 450, color: t.inkFaint, height: 1.1),
                  ),
                ),
                _StatusDivider(),
              ],
              if (medium) ...[
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 6),
                  child: Text(
                    '$enabledTools tools',
                    style: AppTheme.monoStyle(size: 10.8, wght: 450, color: t.inkFaint, height: 1.1),
                  ),
                ),
                _StatusDivider(),
              ],
              _StatusBarButton(
                tooltip: 'Open Command Palette (⌘K)',
                onTap: onOpenCommandPalette,
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Icon(Icons.search_rounded, size: 12, color: t.inkMuted),
                    const SizedBox(width: 4),
                    Text(
                      '⌘K',
                      style: AppTheme.monoStyle(size: 10.8, wght: 520, color: t.inkMuted, height: 1.1),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 2),
              _StatusBarButton(
                tooltip: 'Engine Output (⌘J)',
                active: outputDrawerOpen,
                onTap: onToggleOutputDrawer,
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Icon(
                      Icons.terminal_rounded,
                      size: 12,
                      color: outputDrawerOpen ? t.accent : t.inkMuted,
                    ),
                    const SizedBox(width: 4),
                    Text(
                      '⌘J',
                      style: AppTheme.monoStyle(
                        size: 10.8,
                        wght: 520,
                        color: outputDrawerOpen ? t.accent : t.inkMuted,
                        height: 1.1,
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

class _StatusDivider extends StatelessWidget {
  @override
  Widget build(BuildContext context) {
    return Container(
      width: 1,
      height: 12,
      margin: const EdgeInsets.symmetric(horizontal: 4),
      color: context.tokens.border,
    );
  }
}

class _StatusBarButton extends StatefulWidget {
  const _StatusBarButton({
    required this.tooltip,
    required this.onTap,
    required this.child,
    this.active = false,
  });

  final String tooltip;
  final VoidCallback onTap;
  final Widget child;
  final bool active;

  @override
  State<_StatusBarButton> createState() => _StatusBarButtonState();
}

class _StatusBarButtonState extends State<_StatusBarButton> {
  bool _hovered = false;

  @override
  Widget build(BuildContext context) {
    final t = context.tokens;
    return Tooltip(
      message: widget.tooltip,
      child: MouseRegion(
        cursor: SystemMouseCursors.click,
        onEnter: (_) => setState(() => _hovered = true),
        onExit: (_) => setState(() => _hovered = false),
        child: GestureDetector(
          behavior: HitTestBehavior.opaque,
          onTap: widget.onTap,
          child: AnimatedContainer(
            duration: ClaudeMotion.micro,
            padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 3),
            decoration: BoxDecoration(
              color: widget.active
                  ? t.accent.withValues(alpha: 0.12)
                  : _hovered
                      ? t.subtle
                      : Colors.transparent,
              borderRadius: BorderRadius.circular(ApsaraRadius.xs),
            ),
            child: widget.child,
          ),
        ),
      ),
    );
  }
}
