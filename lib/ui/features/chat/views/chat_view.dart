import 'dart:io';

import 'package:file_selector/file_selector.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:path/path.dart' as p;
import 'package:provider/provider.dart';

import '../../../../domain/models/platform_models.dart';
import '../../../../domain/models/workspace_changes.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/widgets/apsara_widgets.dart';
import '../../../core/widgets/smooth_transitions.dart';
import '../../browser/view_models/browser_view_model.dart';
import '../../changes/view_models/workspace_changes_view_model.dart';
import '../../platform/view_models/platform_view_model.dart';
import '../../settings/view_models/preferences_view_model.dart';
import '../../workspace/view_models/workspace_view_model.dart';
import '../../workspace/views/workspace_sidebar.dart';
import '../view_models/chat_view_model.dart';
import 'approval_card.dart';
import 'composer.dart';
import 'message_tile.dart';

class ChatView extends StatefulWidget {
  const ChatView({
    super.key,
    required this.workspaces,
    required this.chat,
    required this.platform,
    required this.isMock,
    required this.sidebarOpen,
  });

  final WorkspaceViewModel workspaces;
  final ChatViewModel chat;
  final PlatformViewModel platform;
  final bool isMock;
  final bool sidebarOpen;

  @override
  State<ChatView> createState() => _ChatViewState();
}

class _ChatViewState extends State<ChatView> {
  final _scroll = ScrollController();
  bool _showScrollToBottom = false;

  @override
  void initState() {
    super.initState();
    widget.chat.addListener(_followBottom);
    _scroll.addListener(_onScroll);
  }

  @override
  void dispose() {
    widget.chat.removeListener(_followBottom);
    _scroll
      ..removeListener(_onScroll)
      ..dispose();
    super.dispose();
  }

  void _onScroll() {
    if (!_scroll.hasClients) return;
    final awayFromBottom = _scroll.position.maxScrollExtent - _scroll.offset > 160;
    if (awayFromBottom != _showScrollToBottom) {
      setState(() => _showScrollToBottom = awayFromBottom);
    }
  }

  void _followBottom() {
    if (!_scroll.hasClients) return;
    final nearBottom = _scroll.position.maxScrollExtent - _scroll.offset < 140;
    if (!nearBottom) return;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (_scroll.hasClients) _scroll.jumpTo(_scroll.position.maxScrollExtent);
    });
  }

  void _scrollToBottomAnimated() {
    if (!_scroll.hasClients) return;
    _scroll.animateTo(
      _scroll.position.maxScrollExtent,
      duration: ClaudeMotion.medium,
      curve: ClaudeMotion.springOut,
    );
  }

  /// Ensures a workspace is connected before sending the prompt.
  Future<void> _handleSend(
    String text, [
    List<PromptAttachment> attachments = const [],
  ]) async {
    final workspaces = widget.workspaces;
    final chat = widget.chat;
    if (workspaces.current == null) {
      await pickAndOpenWorkspace(workspaces, chat);
      if (workspaces.status != ConnectionStatus.connected) return;
    }
    await chat.send(text, attachments: attachments);
  }

  @override
  Widget build(BuildContext context) {
    final workspaces = widget.workspaces;
    final chat = widget.chat;
    final platform = widget.platform;

    return ListenableBuilder(
      listenable: Listenable.merge([workspaces, chat, platform]),
      builder: (context, _) {
        final isEmptyChat = chat.messages.isEmpty;
        final canType = workspaces.status != ConnectionStatus.connecting;

        return Column(
          children: [
            _TopWindowBar(
              workspaces: workspaces,
              chat: chat,
              platform: platform,
              isMock: widget.isMock,
              sidebarOpen: widget.sidebarOpen,
            ),
            Expanded(
              child: ClaudeViewportSwitcher(
                duration: ClaudeMotion.medium,
                child: switch (workspaces.status) {
                  ConnectionStatus.failed => _ConnectionErrorState(
                      key: const ValueKey('error'),
                      workspaces: workspaces,
                    ),
                  _ when isEmptyChat => _ClaudeHomeView(
                      key: const ValueKey('home'),
                      workspaces: workspaces,
                      chat: chat,
                      platform: platform,
                      canType: canType,
                      onSend: _handleSend,
                      onSendWithAttachments: _handleSend,
                    ),
                  _ => Stack(
                      key: const ValueKey('thread'),
                      children: [
                        Column(
                          children: [
                            Expanded(
                              child: ListView.builder(
                                controller: _scroll,
                                padding: const EdgeInsets.fromLTRB(28, 12, 28, 28),
                                itemCount: chat.messages.length,
                                itemBuilder: (context, i) {
                                  final isLastAssistant = i == chat.messages.length - 1 && !chat.isRunning;
                                  return Center(
                                    child: ConstrainedBox(
                                      constraints: const BoxConstraints(maxWidth: 740),
                                      child: MessageTile(
                                        key: ValueKey('${chat.sessionId}-${chat.messages[i].id}'),
                                        message: chat.messages[i],
                                        activeArtifactId: chat.activeArtifact?.id,
                                        onOpenArtifact: chat.openArtifact,
                                        onRetry: isLastAssistant ? chat.retryLastTurn : null,
                                        onFork: chat.isRunning
                                            ? null
                                            : () {
                                                final forked = chat.forkFromMessage(chat.messages[i].id);
                                                if (forked != null) {
                                                  ApsaraToast.show(
                                                    context,
                                                    'Branched into "${forked.title}"',
                                                    icon: Icons.call_split_rounded,
                                                  );
                                                }
                                              },
                                        onEditUserMessage: chat.isRunning
                                            ? null
                                            : (newText) => chat.editAndResend(chat.messages[i].id, newText),
                                      ),
                                    ),
                                  );
                                },
                              ),
                            ),
                            Padding(
                              padding: const EdgeInsets.fromLTRB(24, 0, 24, 14),
                              child: Center(
                                child: ConstrainedBox(
                                  constraints: const BoxConstraints(maxWidth: 740),
                                  child: Column(
                                    mainAxisSize: MainAxisSize.min,
                                    children: [
                                      if (chat.pendingApproval != null)
                                        FadeSlideIn(
                                          duration: ClaudeMotion.medium,
                                          child: ApprovalCard(
                                            request: chat.pendingApproval!,
                                            onDecision: chat.respondToApproval,
                                          ),
                                        ),
                                      Composer(
                                        enabled: workspaces.status == ConnectionStatus.connected,
                                        running: chat.isRunning,
                                        workspacePath: workspaces.current,
                                        models: workspaces.models,
                                        selectedModel: workspaces.model,
                                        extendedThinking: chat.extendedThinking,
                                        responseStyle: chat.responseStyle,
                                        connectors: chat.connectors,
                                        skills: platform.skills,
                                        lastUserPrompt: chat.lastUserPrompt,
                                        focusTick: chat.composerFocusTick,
                                        onToggleThinking: chat.toggleExtendedThinking,
                                        onSelectStyle: chat.setResponseStyle,
                                        onToggleConnector: chat.toggleConnector,
                                        onPickWorkspace: () => pickAndOpenWorkspace(workspaces, chat),
                                        onSelectModel: workspaces.selectModel,
                                        onSend: _handleSend,
                                        onSendWithAttachments: _handleSend,
                                        onStop: chat.cancel,
                                        placeholder: switch (chat.executionMode) {
                                          AgentExecutionMode.chat => 'Reply to Apsara…',
                                          AgentExecutionMode.plan => 'Describe what to plan step-by-step…',
                                          AgentExecutionMode.agent => 'Assign an autonomous coding task…',
                                        },
                                      ),
                                      const SizedBox(height: 8),
                                      Wrap(
                                        alignment: WrapAlignment.center,
                                        crossAxisAlignment: WrapCrossAlignment.center,
                                        spacing: 12,
                                        runSpacing: 6,
                                        children: [
                                          SlidingPillSegmented<AgentExecutionMode>(
                                            items: AgentExecutionMode.values,
                                            selected: chat.executionMode,
                                            compact: true,
                                            labelBuilder: (m) => m.label,
                                            onChanged: chat.setExecutionMode,
                                          ),
                                          Text(
                                            'Apsara checks permissions before mutating files.',
                                            overflow: TextOverflow.ellipsis,
                                            style: AppTheme.sansStyle(
                                              size: 11.5,
                                              wght: 410,
                                              color: context.tokens.inkFaint,
                                            ),
                                          ),
                                        ],
                                      ),
                                    ],
                                  ),
                                ),
                              ),
                            ),
                          ],
                        ),
                        Positioned(
                          left: 0,
                          right: 0,
                          bottom: 128,
                          child: Center(
                            child: AnimatedScale(
                              scale: _showScrollToBottom ? 1.0 : 0.85,
                              duration: ClaudeMotion.fast,
                              curve: ClaudeMotion.springOut,
                              child: AnimatedOpacity(
                                opacity: _showScrollToBottom ? 1.0 : 0.0,
                                duration: ClaudeMotion.fast,
                                child: IgnorePointer(
                                  ignoring: !_showScrollToBottom,
                                  child: _ScrollToBottomPill(onTap: _scrollToBottomAnimated),
                                ),
                              ),
                            ),
                          ),
                        ),
                      ],
                    ),
                },
              ),
            ),
          ],
        );
      },
    );
  }
}

class _ScrollToBottomPill extends StatefulWidget {
  const _ScrollToBottomPill({required this.onTap});
  final VoidCallback onTap;

  @override
  State<_ScrollToBottomPill> createState() => _ScrollToBottomPillState();
}

class _ScrollToBottomPillState extends State<_ScrollToBottomPill> {
  bool _hovered = false;

  @override
  Widget build(BuildContext context) {
    final t = context.tokens;
    return MouseRegion(
      cursor: SystemMouseCursors.click,
      onEnter: (_) => setState(() => _hovered = true),
      onExit: (_) => setState(() => _hovered = false),
      child: GestureDetector(
        onTap: widget.onTap,
        child: AnimatedContainer(
          duration: ClaudeMotion.fast,
          width: 34,
          height: 34,
          decoration: BoxDecoration(
            color: _hovered ? t.subtle : t.card,
            shape: BoxShape.circle,
            border: Border.all(color: t.borderStrong),
            boxShadow: [
              BoxShadow(
                color: Colors.black.withValues(alpha: 0.08),
                blurRadius: 10,
                offset: const Offset(0, 3),
              ),
            ],
          ),
          alignment: Alignment.center,
          child: Icon(Icons.arrow_downward_rounded, size: 16, color: t.ink),
        ),
      ),
    );
  }
}

/// Top window bar: thread title + Star toggle on the left; Remote Phone status pill,
/// active workspace pill, and Artifacts pill on the right.
class _TopWindowBar extends StatelessWidget {
  const _TopWindowBar({
    required this.workspaces,
    required this.chat,
    required this.platform,
    required this.isMock,
    required this.sidebarOpen,
  });

  final WorkspaceViewModel workspaces;
  final ChatViewModel chat;
  final PlatformViewModel platform;
  final bool isMock;
  final bool sidebarOpen;

  Future<void> _exportMarkdown(BuildContext context, ChatViewModel chat) async {
    final md = chat.exportActiveThreadMarkdown();
    if (md.isEmpty) return;
    final slug = chat.activeTitle
        .toLowerCase()
        .replaceAll(RegExp(r'[^a-z0-9]+'), '-')
        .replaceAll(RegExp(r'^-|-$'), '');
    final suggested = '${slug.isEmpty ? 'apsara-chat' : slug}.md';

    try {
      final location = await getSaveLocation(suggestedName: suggested);
      if (location != null) {
        await File(location.path).writeAsString(md);
        if (context.mounted) {
          ApsaraToast.show(
            context,
            'Exported ${p.basename(location.path)}',
            icon: Icons.download_done_rounded,
          );
        }
        return;
      }
    } catch (_) {
      // Fallback to clipboard copy if file dialog isn't available
    }

    await Clipboard.setData(ClipboardData(text: md));
    if (context.mounted) {
      ApsaraToast.show(
        context,
        'Copied thread Markdown to clipboard',
        icon: Icons.copy_rounded,
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final t = context.tokens;
    final browser = context.watch<BrowserViewModel>();
    final changesVm = context.watch<WorkspaceChangesViewModel>();
    final hasMessages = chat.messages.isNotEmpty;
    final artifacts = chat.threadArtifacts;
    final onlinePhones = platform.onlineDeviceCount;

    return WindowDragArea(
      child: LayoutBuilder(
        builder: (context, barConstraints) {
          final showSecondaryPills = barConstraints.maxWidth >= 600;
          return Padding(
            padding: const EdgeInsets.symmetric(horizontal: 18),
            child: SizedBox(
              height: 46,
              child: Row(
          children: [
            Expanded(
              child: hasMessages
                  ? Row(
                      children: [
                        Flexible(
                          child: Text(
                            chat.activeTitle,
                            overflow: TextOverflow.ellipsis,
                            style: AppTheme.sansStyle(size: 13.5, wght: 510, color: t.inkSecondary),
                          ),
                        ),
                        const SizedBox(width: 4),
                        if (chat.activeThreadId != null) ...[
                          ChromeIconButton(
                            icon: chat.isActiveStarred ? Icons.star_rounded : Icons.star_outline_rounded,
                            size: 16,
                            tooltip: chat.isActiveStarred ? 'Unstar chat' : 'Star chat',
                            onPressed: () => chat.toggleStarThread(chat.activeThreadId!),
                          ),
                          ChromeIconButton(
                            icon: Icons.ios_share_rounded,
                            size: 15.5,
                            tooltip: 'Export chat as Markdown',
                            onPressed: () => _exportMarkdown(context, chat),
                          ),
                        ],
                      ],
                    )
                  : const SizedBox.shrink(),
            ),
            const SizedBox(width: 8),
            Flexible(
              child: SingleChildScrollView(
                scrollDirection: Axis.horizontal,
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    // Workspace Git Changes & Checkpoints Split-Pane pill
                    Tooltip(
                      message: changesVm.paneOpen
                          ? 'Close Workspace Changes (⌘⇧D)'
                          : 'Inspect Git Diffs & Turn Checkpoints (⌘⇧D)',
                      child: GestureDetector(
                        onTap: () {
                          if (!changesVm.paneOpen) {
                            chat.closeArtifact();
                            browser.toggleSplitPane(open: false);
                            changesVm.refresh(workspaces.current);
                          }
                          changesVm.togglePane();
                        },
                        child: MouseRegion(
                          cursor: SystemMouseCursors.click,
                          child: AnimatedContainer(
                            duration: ClaudeMotion.fast,
                            padding: const EdgeInsets.symmetric(horizontal: 9.5, vertical: 4.5),
                            decoration: BoxDecoration(
                              color: changesVm.paneOpen
                                  ? t.accent.withValues(alpha: 0.14)
                                  : t.subtle.withValues(alpha: 0.62),
                              borderRadius: BorderRadius.circular(5),
                              border: Border.all(
                                color: changesVm.paneOpen
                                    ? t.accent.withValues(alpha: 0.45)
                                    : t.border,
                              ),
                            ),
                            child: Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                Icon(
                                  Icons.difference_outlined,
                                  size: 13.5,
                                  color: changesVm.paneOpen ? t.accent : t.inkMuted,
                                ),
                                const SizedBox(width: 5),
                                Text(
                                  changesVm.changes.isEmpty
                                      ? 'Changes'
                                      : 'Changes (${changesVm.changes.length})',
                                  style: AppTheme.sansStyle(
                                    size: 11.8,
                                    wght: 500,
                                    color: changesVm.paneOpen ? t.accent : t.inkMuted,
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ),
                      ),
                    ),
                    const SizedBox(width: 8),
                    // Split-Pane Built-in Browser toggle pill
                    Tooltip(
                      message: browser.splitPaneOpen
                          ? 'Close Split-Pane Browser (⌘⇧B)'
                          : 'Open Split-Pane Browser (⌘⇧B)',
                      child: GestureDetector(
                        onTap: () {
                          if (!browser.splitPaneOpen) {
                            chat.closeArtifact();
                            changesVm.togglePane(open: false);
                          }
                          browser.toggleSplitPane();
                        },
                        child: MouseRegion(
                          cursor: SystemMouseCursors.click,
                          child: AnimatedContainer(
                            duration: ClaudeMotion.fast,
                            padding: const EdgeInsets.symmetric(horizontal: 9.5, vertical: 4.5),
                            decoration: BoxDecoration(
                              color: browser.splitPaneOpen
                                  ? t.accent.withValues(alpha: 0.14)
                                  : t.subtle.withValues(alpha: 0.62),
                              borderRadius: BorderRadius.circular(5),
                              border: Border.all(
                                color: browser.splitPaneOpen
                                    ? t.accent.withValues(alpha: 0.45)
                                    : t.border,
                              ),
                            ),
                            child: Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                Icon(
                                  Icons.public_rounded,
                                  size: 13.5,
                                  color: browser.splitPaneOpen ? t.accent : t.inkMuted,
                                ),
                                const SizedBox(width: 5),
                                Text(
                                  'Browser',
                                  style: AppTheme.sansStyle(
                                    size: 11.8,
                                    wght: 500,
                                    color: browser.splitPaneOpen ? t.accent : t.inkMuted,
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ),
                      ),
                    ),
                    if (showSecondaryPills) ...[
                      const SizedBox(width: 8),
                      // Remote Phone Companion live pill
                      Tooltip(
                        message: onlinePhones > 0
                            ? 'Remote Companion connected ($onlinePhones phone online)'
                            : 'Pair phone for remote coding & approvals',
                        child: GestureDetector(
                          onTap: () => platform.setSection(NavSection.remote),
                          child: MouseRegion(
                            cursor: SystemMouseCursors.click,
                            child: Container(
                              padding: const EdgeInsets.symmetric(horizontal: 9.5, vertical: 4.5),
                              decoration: BoxDecoration(
                                color: onlinePhones > 0
                                    ? t.success.withValues(alpha: 0.11)
                                    : t.subtle.withValues(alpha: 0.62),
                                borderRadius: BorderRadius.circular(5),
                                border: Border.all(
                                  color: onlinePhones > 0
                                      ? t.success.withValues(alpha: 0.35)
                                      : t.border,
                                ),
                              ),
                              child: Row(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  Icon(
                                    Icons.phone_iphone_rounded,
                                    size: 13.5,
                                    color: onlinePhones > 0 ? t.success : t.inkMuted,
                                  ),
                                  const SizedBox(width: 5),
                                  Text(
                                    onlinePhones > 0 ? 'Phone synced' : 'Pair phone',
                                    style: AppTheme.sansStyle(
                                      size: 11.8,
                                      wght: 500,
                                      color: onlinePhones > 0 ? t.success : t.inkMuted,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ),
                        ),
                      ),
                    ],
                    if (showSecondaryPills && workspaces.current != null) ...[
                      const SizedBox(width: 8),
                      GestureDetector(
                        onTap: () => platform.setSection(NavSection.projects),
                        child: MouseRegion(
                          cursor: SystemMouseCursors.click,
                          child: Container(
                            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4.5),
                            decoration: BoxDecoration(
                              color: t.subtle.withValues(alpha: 0.65),
                              borderRadius: BorderRadius.circular(5),
                              border: Border.all(color: t.border),
                            ),
                            child: Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                PixelStatusLed(
                                  color: workspaces.status == ConnectionStatus.connected
                                      ? t.success
                                      : t.inkFaint,
                                  size: 6,
                                ),
                                const SizedBox(width: 6),
                                Text(
                                  p.basename(workspaces.current!),
                                  style: AppTheme.sansStyle(size: 12, wght: 480, color: t.inkMuted),
                                ),
                              ],
                            ),
                          ),
                        ),
                      ),
                    ],
                    if (artifacts.isNotEmpty && chat.activeArtifact == null) ...[
                      const SizedBox(width: 8),
                      Tooltip(
                        message: 'Open Artifacts panel',
                        child: GestureDetector(
                          onTap: () => chat.openArtifact(artifacts.last),
                          child: MouseRegion(
                            cursor: SystemMouseCursors.click,
                            child: Container(
                              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4.5),
                              decoration: BoxDecoration(
                                color: t.card,
                                borderRadius: BorderRadius.circular(5),
                                border: Border.all(color: t.borderStrong),
                              ),
                              child: Row(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  Icon(Icons.layers_outlined, size: 14, color: t.inkMuted),
                                  const SizedBox(width: 5),
                                  Text(
                                    'Artifacts (${artifacts.length})',
                                    style: AppTheme.sansStyle(size: 12, wght: 500, color: t.inkSecondary),
                                  ),
                                ],
                              ),
                            ),
                          ),
                        ),
                      ),
                    ],
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
    );
        },
      ),
    );
  }
}

/// Signature Claude Desktop + Antigravity empty state:
/// Sliding `Chat | Plan | Agent` mode pill -> Apsara artwork and a warm variable serif greeting
/// -> Centered Composer -> Quick action pills.
class _ClaudeHomeView extends StatelessWidget {
  const _ClaudeHomeView({
    super.key,
    required this.workspaces,
    required this.chat,
    required this.platform,
    required this.canType,
    required this.onSend,
    required this.onSendWithAttachments,
  });

  final WorkspaceViewModel workspaces;
  final ChatViewModel chat;
  final PlatformViewModel platform;
  final bool canType;
  final ValueChanged<String> onSend;
  final PromptSubmitCallback onSendWithAttachments;

  static String _greeting(String name) {
    final hour = DateTime.now().hour;
    final prefix = hour < 12
        ? 'Good morning'
        : hour < 18
            ? 'Good afternoon'
            : 'Good evening';
    final clean = name.trim();
    return clean.isEmpty ? prefix : '$prefix, $clean';
  }

  static const _suggestions = [
    (Icons.code_rounded, 'Explain codebase', 'Walk me through the architecture and key files of this project.'),
    (Icons.edit_note_rounded, 'Edit README', 'Edit README.md to add a clear getting started section.'),
    (Icons.bug_report_outlined, 'Find bugs', 'Review this project for subtle bugs or edge cases.'),
    (Icons.science_outlined, 'Write tests', 'Suggest and add unit tests for uncovered modules.'),
  ];

  @override
  Widget build(BuildContext context) {
    final t = context.tokens;
    final displayName = context.select<PreferencesViewModel, String>((p) => p.displayName);
    final hasWorkspace = workspaces.current != null;

    return InteractivePixelAsciiCanvas(
      child: Center(
        child: SingleChildScrollView(
        padding: const EdgeInsets.fromLTRB(28, 8, 28, 56),
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 690),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              // Sliding Chat / Plan / Agent mode selector above the greeting
              FadeSlideIn(
                offsetY: 8,
                child: SlidingPillSegmented<AgentExecutionMode>(
                  items: AgentExecutionMode.values,
                  selected: chat.executionMode,
                  iconBuilder: (m) => switch (m) {
                    AgentExecutionMode.chat => Icons.chat_bubble_outline_rounded,
                    AgentExecutionMode.plan => Icons.checklist_rounded,
                    AgentExecutionMode.agent => Icons.bolt_rounded,
                  },
                  labelBuilder: (m) => m.label,
                  onChanged: chat.setExecutionMode,
                ),
              ),
              const SizedBox(height: 22),
              FadeSlideIn(
                delay: const Duration(milliseconds: 30),
                offsetY: 12,
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.center,
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    ApsaraMascot(
                      state: workspaces.status == ConnectionStatus.connecting
                          ? ApsaraMascotState.verifying
                          : switch (chat.executionMode) {
                              AgentExecutionMode.chat => ApsaraMascotState.idle,
                              AgentExecutionMode.plan => ApsaraMascotState.thinking,
                              AgentExecutionMode.agent => ApsaraMascotState.tools,
                            },
                      height: 66,
                    ),
                    const SizedBox(width: 16),
                    Flexible(
                      child: Text(
                        _greeting(displayName),
                        textAlign: TextAlign.center,
                        style: AppTheme.serifStyle(
                          size: 38,
                          wght: 350,
                          opsz: 48,
                          color: t.ink,
                          letterSpacing: -0.7,
                          height: 1.16,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 28),
              FadeSlideIn(
                delay: const Duration(milliseconds: 20),
                offsetY: 5,
                child: Composer(
                  enabled: canType,
                  running: chat.isRunning,
                  workspacePath: workspaces.current,
                  models: workspaces.models,
                  selectedModel: workspaces.model,
                  extendedThinking: chat.extendedThinking,
                  responseStyle: chat.responseStyle,
                  connectors: chat.connectors,
                  skills: platform.skills,
                  lastUserPrompt: chat.lastUserPrompt,
                  focusTick: chat.composerFocusTick,
                  onToggleThinking: chat.toggleExtendedThinking,
                  onSelectStyle: chat.setResponseStyle,
                  onToggleConnector: chat.toggleConnector,
                  onPickWorkspace: () => pickAndOpenWorkspace(workspaces, chat),
                  onSelectModel: workspaces.selectModel,
                      onSend: onSend,
                      onSendWithAttachments: onSendWithAttachments,
                      onStop: chat.cancel,
                  minLines: 2,
                  placeholder: switch (chat.executionMode) {
                    AgentExecutionMode.chat => hasWorkspace
                        ? 'How can I help you with ${p.basename(workspaces.current!)}?'
                        : 'How can I help you today?',
                    AgentExecutionMode.plan => 'What feature or refactor should we plan step-by-step?',
                    AgentExecutionMode.agent => 'Describe an autonomous multi-file task to execute and verify…',
                  },
                ),
              ),
              const SizedBox(height: 16),
              FadeSlideIn(
                delay: const Duration(milliseconds: 40),
                offsetY: 4,
                child: Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  alignment: WrapAlignment.center,
                  children: [
                    for (final (icon, label, prompt) in _suggestions)
                      SuggestionChipPill(
                        icon: icon,
                        label: label,
                        onTap: canType ? () => onSend(prompt) : null,
                      ),
                    SuggestionChipPill(
                      icon: Icons.extension_outlined,
                      label: '${platform.installedPluginCount} plugins active',
                      onTap: () => platform.setSection(NavSection.plugins),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    ),
    );
  }
}

class _ConnectionErrorState extends StatelessWidget {
  const _ConnectionErrorState({super.key, required this.workspaces});

  final WorkspaceViewModel workspaces;

  @override
  Widget build(BuildContext context) {
    final t = context.tokens;
    return Center(
      child: FadeSlideIn(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 440),
          child: Container(
            padding: const EdgeInsets.all(24),
            decoration: BoxDecoration(
              color: t.card,
              borderRadius: BorderRadius.circular(8),
              border: Border.all(color: t.borderStrong),
              boxShadow: [
                BoxShadow(
                  color: Colors.black.withValues(alpha: 0.06),
                  blurRadius: 20,
                  offset: const Offset(0, 6),
                ),
              ],
            ),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                const ApsaraMascot(state: ApsaraMascotState.error, height: 70),
                const SizedBox(height: 12),
                Text(
                  'Couldn’t connect to the local engine',
                  textAlign: TextAlign.center,
                  style: AppTheme.serifStyle(size: 20, wght: 500, opsz: 22, color: t.ink),
                ),
                const SizedBox(height: 8),
                SelectableText(
                  workspaces.error ?? 'Unknown error',
                  textAlign: TextAlign.center,
                  style: AppTheme.sansStyle(size: 13.5, wght: 420, color: t.inkMuted),
                ),
                const SizedBox(height: 18),
                FilledButton(
                  onPressed: workspaces.reconnect,
                  child: const Text('Try again'),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
