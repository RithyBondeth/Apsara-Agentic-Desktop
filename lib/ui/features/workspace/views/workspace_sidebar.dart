import 'package:file_selector/file_selector.dart';
import 'package:flutter/material.dart';
import 'package:path/path.dart' as p;
import 'package:provider/provider.dart';

import '../../../../domain/models/platform_models.dart';
import '../../../core/i18n/app_strings.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/widgets/apsara_widgets.dart';
import '../../chat/view_models/chat_view_model.dart';
import '../../platform/view_models/platform_view_model.dart';
import '../../settings/view_models/preferences_view_model.dart';
import '../../settings/views/settings_dialog.dart';
import '../../shell/views/search_palette_dialog.dart';
import '../view_models/workspace_view_model.dart';

/// Opens a workspace and switches to its conversation thread bucket.
Future<void> openWorkspace(WorkspaceViewModel workspaces, ChatViewModel chat, String path) async {
  if (chat.isRunning) return;
  // Switch the chat first so nothing typed meanwhile reaches the wrong project.
  chat.switchWorkspace(path);
  await workspaces.open(path);
}

/// Shows thread [id], connecting the engine to the project it belongs to.
Future<void> openThread(WorkspaceViewModel workspaces, ChatViewModel chat, String id) async {
  if (chat.isRunning) return;
  final path = chat.workspaceForThread(id);
  chat.selectThread(id);
  if (path != null && path != workspaces.current) await workspaces.open(path);
}

Future<void> pickAndOpenWorkspace(WorkspaceViewModel workspaces, ChatViewModel chat) async {
  final path = await getDirectoryPath(confirmButtonText: 'Select folder');
  if (path != null) await openWorkspace(workspaces, chat, path);
}

/// Slim 52px vertical rail shown when the sidebar is collapsed (`⌘B`).
class CollapsedSidebarRail extends StatelessWidget {
  const CollapsedSidebarRail({
    super.key,
    required this.workspaces,
    required this.chat,
    required this.platform,
    required this.onExpand,
  });

  final WorkspaceViewModel workspaces;
  final ChatViewModel chat;
  final PlatformViewModel platform;
  final VoidCallback onExpand;

  @override
  Widget build(BuildContext context) {
    final t = context.tokens;
    return Material(
      color: t.sidebar,
      child: ListenableBuilder(
        listenable: Listenable.merge([workspaces, chat, platform]),
        builder: (context, _) {
          return Column(
            children: [
              const SizedBox(height: 44), // macOS traffic lights clearance
              Tooltip(
                message: 'Apsara Agentic',
                child: GestureDetector(
                  onTap: () => platform.setSection(NavSection.chat),
                  child: ApsaraBrandIcon(
                    size: 26,
                    interactive: true,
                    spinning: chat.isRunning,
                  ),
                ),
              ),
              const SizedBox(height: 10),
              ChromeIconButton(
                icon: Icons.view_sidebar_outlined,
                tooltip: 'Open sidebar (⌘B)',
                onPressed: onExpand,
              ),
              const SizedBox(height: 10),
              Tooltip(
                message: 'New chat (⌘N)',
                child: GestureDetector(
                  onTap: chat.isRunning
                      ? null
                      : () {
                          platform.setSection(NavSection.chat);
                          chat.newSession();
                        },
                  child: MouseRegion(
                    cursor: chat.isRunning ? SystemMouseCursors.basic : SystemMouseCursors.click,
                    child: Container(
                      width: 28,
                      height: 28,
                      decoration: BoxDecoration(
                        color: t.accent,
                        borderRadius: BorderRadius.circular(5),
                      ),
                      alignment: Alignment.center,
                      child: Icon(Icons.add_rounded, size: 17, color: t.accentInk),
                    ),
                  ),
                ),
              ),
              const SizedBox(height: 10),
              ChromeIconButton(
                icon: Icons.chat_bubble_outline_rounded,
                tooltip: 'Chats',
                active: platform.section == NavSection.chat,
                onPressed: () => platform.setSection(NavSection.chat),
              ),
              const SizedBox(height: 4),
              ChromeIconButton(
                icon: Icons.public_rounded,
                tooltip: 'Built-in Browser',
                active: platform.section == NavSection.browser,
                onPressed: () => platform.setSection(NavSection.browser),
              ),
              const SizedBox(height: 4),
              ChromeIconButton(
                icon: Icons.folder_outlined,
                tooltip: 'Projects',
                active: platform.section == NavSection.projects,
                onPressed: () => platform.setSection(NavSection.projects),
              ),
              const SizedBox(height: 4),
              ChromeIconButton(
                icon: Icons.extension_outlined,
                tooltip: 'Plugins & Skills',
                active: platform.section == NavSection.plugins,
                onPressed: () => platform.setSection(NavSection.plugins),
              ),
              const SizedBox(height: 4),
              ChromeIconButton(
                icon: Icons.schedule_send_outlined,
                tooltip: 'Automations',
                active: platform.section == NavSection.automations,
                onPressed: () => platform.setSection(NavSection.automations),
              ),
              const SizedBox(height: 4),
              ChromeIconButton(
                icon: Icons.phone_iphone_rounded,
                tooltip: 'Remote Companion',
                active: platform.section == NavSection.remote,
                onPressed: () => platform.setSection(NavSection.remote),
              ),
              const Spacer(),
              _AccountMenuTrigger(compact: true, workspacePath: workspaces.current),
              const SizedBox(height: 12),
            ],
          );
        },
      ),
    );
  }
}

/// Full expanded Claude/Antigravity platform sidebar (`268px`):
/// Wordmark, New chat, Search (`⌘K`), Projects, Plugins & Skills, Automations,
/// Remote Phone Companion, Starred & Recent threads, and Account popover.
class WorkspaceSidebar extends StatelessWidget {
  const WorkspaceSidebar({
    super.key,
    required this.workspaces,
    required this.chat,
    required this.platform,
    required this.onCollapse,
  });

  final WorkspaceViewModel workspaces;
  final ChatViewModel chat;
  final PlatformViewModel platform;
  final VoidCallback onCollapse;

  Future<void> _promptRename(BuildContext context, ConversationThread thread) async {
    final controller = TextEditingController(text: thread.title);
    final result = await showDialog<String>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text('Rename chat', style: AppTheme.serifStyle(size: 19, wght: 500, color: ctx.tokens.ink)),
        content: SizedBox(
          width: 340,
          child: TextField(
            controller: controller,
            autofocus: true,
            onSubmitted: (v) => Navigator.of(ctx).pop(v),
          ),
        ),
        actions: [
          TextButton(onPressed: () => Navigator.of(ctx).pop(), child: const Text('Cancel')),
          FilledButton(onPressed: () => Navigator.of(ctx).pop(controller.text), child: const Text('Save')),
        ],
      ),
    );
    if (result != null) chat.renameThread(thread.id, result);
  }

  @override
  Widget build(BuildContext context) {
    final t = context.tokens;
    final l10n = context.l10n;
    return Material(
      color: t.sidebar,
      child: ListenableBuilder(
        listenable: Listenable.merge([workspaces, chat, platform]),
        builder: (context, _) {
          final artifacts = chat.threadArtifacts;
          final starred = chat.starredThreads;
          final recents = chat.recentThreads;

          return Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              // Top bar aligned beside macOS traffic lights
              WindowDragArea(
                child: SizedBox(
                  height: 46,
                  child: Padding(
                    padding: const EdgeInsets.only(left: 74, right: 8),
                    child: Row(
                      children: [
                        Expanded(
                          child: GestureDetector(
                            onTap: () => platform.setSection(NavSection.chat),
                            child: MouseRegion(
                              cursor: SystemMouseCursors.click,
                              child: Row(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  ApsaraBrandIcon(
                                    size: 21,
                                    interactive: true,
                                    spinning: chat.isRunning,
                                  ),
                                  const SizedBox(width: 7),
                                  Flexible(
                                    child: Text.rich(
                                      TextSpan(
                                        children: [
                                          TextSpan(
                                            text: 'Apsara ',
                                            style: AppTheme.serifStyle(
                                              size: 15.5,
                                              wght: 600,
                                              opsz: 20,
                                              color: t.ink,
                                              letterSpacing: -0.25,
                                              height: 1.15,
                                            ),
                                          ),
                                          TextSpan(
                                            text: 'Agentic',
                                            style: AppTheme.serifStyle(
                                              size: 15.5,
                                              wght: 500,
                                              opsz: 20,
                                              color: t.accent,
                                              letterSpacing: -0.25,
                                              height: 1.15,
                                            ),
                                          ),
                                        ],
                                      ),
                                      overflow: TextOverflow.ellipsis,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ),
                        ),
                        const SizedBox(width: 4),
                        ChromeIconButton(
                          icon: Icons.view_sidebar_outlined,
                          tooltip: 'Close sidebar (⌘B)',
                          onPressed: onCollapse,
                        ),
                      ],
                    ),
                  ),
                ),
              ),
              const SizedBox(height: 4),
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 10),
                child: _NewChatButton(
                  enabled: !chat.isRunning,
                  onTap: () {
                    platform.setSection(NavSection.chat);
                    chat.newSession();
                  },
                ),
              ),
              const SizedBox(height: 4),
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 10),
                child: Column(
                  children: [
                    _NavActionRow(
                      icon: Icons.search_rounded,
                      label: l10n.search,
                      trailingText: '⌘K',
                      onTap: () => showSearchPaletteDialog(context, workspaces: workspaces, chat: chat),
                    ),
                    _NavActionRow(
                      icon: Icons.public_rounded,
                      label: l10n.browser,
                      trailingText: '⌘⇧B',
                      selected: platform.section == NavSection.browser,
                      onTap: () => platform.setSection(NavSection.browser),
                    ),
                    _NavActionRow(
                      icon: Icons.folder_outlined,
                      label: l10n.projects,
                      badgeCount: workspaces.recent.isEmpty ? null : workspaces.recent.length,
                      selected: platform.section == NavSection.projects,
                      onTap: () => platform.setSection(NavSection.projects),
                    ),
                    _NavActionRow(
                      icon: Icons.extension_outlined,
                      label: l10n.pluginsAndSkills,
                      badgeCount: platform.installedPluginCount,
                      selected: platform.section == NavSection.plugins,
                      onTap: () => platform.setSection(NavSection.plugins),
                    ),
                    _NavActionRow(
                      icon: Icons.schedule_send_outlined,
                      label: l10n.automations,
                      selected: platform.section == NavSection.automations,
                      onTap: () => platform.setSection(NavSection.automations),
                    ),
                    _NavActionRow(
                      icon: Icons.phone_iphone_rounded,
                      label: l10n.remotePhone,
                      liveDotColor: platform.onlineDeviceCount > 0 ? t.success : null,
                      selected: platform.section == NavSection.remote,
                      onTap: () => platform.setSection(NavSection.remote),
                    ),
                    if (artifacts.isNotEmpty)
                      _NavActionRow(
                        icon: Icons.layers_outlined,
                        label: 'Artifacts',
                        badgeCount: artifacts.length,
                        selected: chat.activeArtifact != null,
                        onTap: () {
                          platform.setSection(NavSection.chat);
                          if (chat.activeArtifact != null) {
                            chat.closeArtifact();
                          } else {
                            chat.openArtifact(artifacts.last);
                          }
                        },
                      ),
                  ],
                ),
              ),
              const PixelDiamondDivider(margin: EdgeInsets.symmetric(horizontal: 10, vertical: 10)),
              Expanded(
                child: ListView(
                  padding: const EdgeInsets.symmetric(horizontal: 10),
                  children: [
                    if (workspaces.recent.isNotEmpty) ...[
                      const _SectionHeader(label: 'Active workspaces'),
                      const SizedBox(height: 3),
                      for (final path in workspaces.recent.take(4))
                        _ProjectRowItem(
                          label: p.basename(path),
                          tooltip: path,
                          selected: path == workspaces.current && platform.section == NavSection.chat,
                          onTap: () async {
                            platform.setSection(NavSection.chat);
                            await openWorkspace(workspaces, chat, path);
                          },
                          onRemove: () => workspaces.forget(path),
                        ),
                      const SizedBox(height: 14),
                    ],
                    if (starred.isNotEmpty) ...[
                      const _SectionHeader(label: 'Starred'),
                      const SizedBox(height: 3),
                      for (final thread in starred)
                        _ThreadRowItem(
                          thread: thread,
                          selected:
                              thread.id == chat.activeThreadId && platform.section == NavSection.chat,
                          onSelect: () {
                            platform.setSection(NavSection.chat);
                            chat.selectThread(thread.id);
                          },
                          onToggleStar: () => chat.toggleStarThread(thread.id),
                          onRename: () => _promptRename(context, thread),
                          onDelete: () => chat.deleteThread(thread.id),
                        ),
                      const SizedBox(height: 14),
                    ],
                    const _SectionHeader(label: 'Recents'),
                    const SizedBox(height: 3),
                    if (recents.isEmpty && starred.isEmpty)
                      Padding(
                        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
                        child: Text(
                          'Your recent chats will appear here.',
                          style: AppTheme.sansStyle(size: 12.5, wght: 410, color: t.inkFaint),
                        ),
                      )
                    else
                      for (final thread in recents)
                        _ThreadRowItem(
                          thread: thread,
                          selected:
                              thread.id == chat.activeThreadId && platform.section == NavSection.chat,
                          onSelect: () {
                            platform.setSection(NavSection.chat);
                            chat.selectThread(thread.id);
                          },
                          onToggleStar: () => chat.toggleStarThread(thread.id),
                          onRename: () => _promptRename(context, thread),
                          onDelete: () => chat.deleteThread(thread.id),
                        ),
                  ],
                ),
              ),
              Divider(color: t.border, height: 1),
              Padding(
                padding: const EdgeInsets.fromLTRB(10, 8, 10, 10),
                child: _AccountMenuTrigger(compact: false, workspacePath: workspaces.current),
              ),
            ],
          );
        },
      ),
    );
  }
}

class _SectionHeader extends StatelessWidget {
  const _SectionHeader({required this.label});
  final String label;

  @override
  Widget build(BuildContext context) {
    final t = context.tokens;
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 2),
      child: Text(
        label,
        style: AppTheme.sansStyle(
          size: 11.5,
          wght: 550,
          color: t.inkFaint,
          letterSpacing: 0.05,
        ),
      ),
    );
  }
}

class _NewChatButton extends StatefulWidget {
  const _NewChatButton({required this.enabled, required this.onTap});

  final bool enabled;
  final VoidCallback onTap;

  @override
  State<_NewChatButton> createState() => _NewChatButtonState();
}

class _NewChatButtonState extends State<_NewChatButton> {
  bool _hovered = false;
  bool _pressed = false;

  @override
  Widget build(BuildContext context) {
    final t = context.tokens;
    return MouseRegion(
      cursor: widget.enabled ? SystemMouseCursors.click : SystemMouseCursors.basic,
      onEnter: (_) => setState(() => _hovered = true),
      onExit: (_) => setState(() {
        _hovered = false;
        _pressed = false;
      }),
      child: GestureDetector(
        onTapDown: widget.enabled ? (_) => setState(() => _pressed = true) : null,
        onTapUp: widget.enabled ? (_) => setState(() => _pressed = false) : null,
        onTapCancel: widget.enabled ? () => setState(() => _pressed = false) : null,
        onTap: widget.enabled ? widget.onTap : null,
        child: AnimatedScale(
          scale: _pressed ? 0.985 : 1.0,
          duration: ClaudeMotion.micro,
          curve: ClaudeMotion.springOut,
          child: AnimatedContainer(
            duration: ClaudeMotion.fast,
            curve: ClaudeMotion.smooth,
            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 7.5),
            decoration: BoxDecoration(
              color: _hovered && widget.enabled ? t.subtle.withValues(alpha: 0.85) : Colors.transparent,
              borderRadius: BorderRadius.circular(5),
              border: Border.all(
                color: _hovered && widget.enabled ? t.border : Colors.transparent,
              ),
            ),
            child: Row(
              children: [
                AnimatedContainer(
                  duration: ClaudeMotion.fast,
                  width: 22,
                  height: 22,
                  decoration: BoxDecoration(
                    color: _hovered && widget.enabled ? t.accentHover : t.accent,
                    borderRadius: BorderRadius.circular(5),
                  ),
                  alignment: Alignment.center,
                  child: Icon(Icons.add_rounded, size: 15, color: t.accentInk),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: Text(
                    'New chat',
                    style: AppTheme.sansStyle(
                      size: 13.5,
                      wght: 510,
                      color: widget.enabled ? t.ink : t.inkFaint,
                    ),
                  ),
                ),
                if (_hovered)
                  Text(
                    '⌘N',
                    style: AppTheme.sansStyle(size: 11, wght: 450, color: t.inkFaint),
                  ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _NavActionRow extends StatefulWidget {
  const _NavActionRow({
    required this.icon,
    required this.label,
    required this.onTap,
    this.trailingText,
    this.badgeCount,
    this.liveDotColor,
    this.selected = false,
  });

  final IconData icon;
  final String label;
  final VoidCallback? onTap;
  final String? trailingText;
  final int? badgeCount;
  final Color? liveDotColor;
  final bool selected;

  @override
  State<_NavActionRow> createState() => _NavActionRowState();
}

class _NavActionRowState extends State<_NavActionRow> {
  bool _hovered = false;

  @override
  Widget build(BuildContext context) {
    final t = context.tokens;
    final enabled = widget.onTap != null;
    return MouseRegion(
      cursor: enabled ? SystemMouseCursors.click : SystemMouseCursors.basic,
      onEnter: (_) => setState(() => _hovered = true),
      onExit: (_) => setState(() => _hovered = false),
      child: GestureDetector(
        onTap: widget.onTap,
        child: AnimatedContainer(
          duration: ClaudeMotion.fast,
          curve: ClaudeMotion.smooth,
          margin: const EdgeInsets.only(bottom: 1.5),
          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6.5),
          decoration: BoxDecoration(
            color: widget.selected
                ? t.subtle
                : _hovered && enabled
                    ? t.subtle.withValues(alpha: 0.7)
                    : Colors.transparent,
            borderRadius: BorderRadius.circular(5),
            border: Border.all(
              color: widget.selected ? t.accent.withValues(alpha: 0.35) : Colors.transparent,
            ),
          ),
          child: Row(
            children: [
              if (widget.selected) ...[
                Container(width: 2.5, height: 14, color: t.accent),
                const SizedBox(width: 7.5),
              ],
              Icon(
                widget.icon,
                size: 16.5,
                color: !enabled
                    ? t.inkFaint.withValues(alpha: 0.6)
                    : widget.selected
                        ? t.accent
                        : (_hovered ? t.ink : t.inkMuted),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Text(
                  widget.label,
                  overflow: TextOverflow.ellipsis,
                  style: AppTheme.sansStyle(
                    size: 13.5,
                    wght: widget.selected ? 520 : 435,
                    color: !enabled
                        ? t.inkFaint.withValues(alpha: 0.65)
                        : (_hovered || widget.selected ? t.ink : t.inkSecondary),
                  ),
                ),
              ),
              if (widget.liveDotColor != null)
                PixelStatusLed(color: widget.liveDotColor!, size: 6)
              else if (widget.badgeCount != null)
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 1),
                  decoration: BoxDecoration(
                    color: t.subtleStrong.withValues(alpha: 0.7),
                    borderRadius: BorderRadius.circular(4),
                  ),
                  child: Text(
                    '${widget.badgeCount}',
                    style: AppTheme.sansStyle(size: 11, wght: 540, color: t.inkMuted),
                  ),
                )
              else if (widget.trailingText != null && _hovered)
                Text(
                  widget.trailingText!,
                  style: AppTheme.sansStyle(size: 11, wght: 450, color: t.inkFaint),
                ),
            ],
          ),
        ),
      ),
    );
  }
}

class _ProjectRowItem extends StatefulWidget {
  const _ProjectRowItem({
    required this.label,
    required this.tooltip,
    required this.selected,
    required this.onTap,
    required this.onRemove,
  });

  final String label;
  final String tooltip;
  final bool selected;
  final VoidCallback onTap;
  final VoidCallback onRemove;

  @override
  State<_ProjectRowItem> createState() => _ProjectRowItemState();
}

class _ProjectRowItemState extends State<_ProjectRowItem> {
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
          onTap: widget.onTap,
          child: AnimatedContainer(
            duration: ClaudeMotion.fast,
            margin: const EdgeInsets.only(bottom: 1.5),
            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6.5),
            decoration: BoxDecoration(
              color: widget.selected
                  ? t.subtle
                  : _hovered
                      ? t.subtle.withValues(alpha: 0.55)
                      : Colors.transparent,
              borderRadius: BorderRadius.circular(8),
            ),
            child: Row(
              children: [
                Icon(
                  Icons.folder_outlined,
                  size: 15,
                  color: widget.selected ? t.ink : t.inkMuted,
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    widget.label,
                    overflow: TextOverflow.ellipsis,
                    style: AppTheme.sansStyle(
                      size: 13,
                      wght: widget.selected ? 510 : 425,
                      color: widget.selected ? t.ink : (_hovered ? t.ink : t.inkSecondary),
                    ),
                  ),
                ),
                AnimatedOpacity(
                  opacity: _hovered ? 1.0 : 0.0,
                  duration: ClaudeMotion.fast,
                  child: IgnorePointer(
                    ignoring: !_hovered,
                    child: GestureDetector(
                      onTap: widget.onRemove,
                      child: Padding(
                        padding: const EdgeInsets.only(left: 6),
                        child: Icon(Icons.close_rounded, size: 14, color: t.inkMuted),
                      ),
                    ),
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

class _ThreadRowItem extends StatefulWidget {
  const _ThreadRowItem({
    required this.thread,
    required this.selected,
    required this.onSelect,
    required this.onToggleStar,
    required this.onRename,
    required this.onDelete,
  });

  final ConversationThread thread;
  final bool selected;
  final VoidCallback onSelect;
  final VoidCallback onToggleStar;
  final VoidCallback onRename;
  final VoidCallback onDelete;

  @override
  State<_ThreadRowItem> createState() => _ThreadRowItemState();
}

class _ThreadRowItemState extends State<_ThreadRowItem> {
  bool _hovered = false;

  @override
  Widget build(BuildContext context) {
    final t = context.tokens;
    return MouseRegion(
      cursor: SystemMouseCursors.click,
      onEnter: (_) => setState(() => _hovered = true),
      onExit: (_) => setState(() => _hovered = false),
      child: GestureDetector(
        onTap: widget.onSelect,
        child: AnimatedContainer(
          duration: ClaudeMotion.fast,
          margin: const EdgeInsets.only(bottom: 1.5),
          padding: const EdgeInsets.only(left: 10, right: 6, top: 6.5, bottom: 6.5),
          decoration: BoxDecoration(
            color: widget.selected
                ? t.subtle
                : _hovered
                    ? t.subtle.withValues(alpha: 0.55)
                    : Colors.transparent,
            borderRadius: BorderRadius.circular(8),
          ),
          child: Row(
            children: [
              Expanded(
                child: Text(
                  widget.thread.title,
                  overflow: TextOverflow.ellipsis,
                  style: AppTheme.sansStyle(
                    size: 13,
                    wght: widget.selected ? 500 : 420,
                    color: widget.selected ? t.ink : (_hovered ? t.ink : t.inkSecondary),
                  ),
                ),
              ),
              AnimatedOpacity(
                opacity: (_hovered || widget.selected) ? 1.0 : 0.0,
                duration: ClaudeMotion.fast,
                child: IgnorePointer(
                  ignoring: !(_hovered || widget.selected),
                  child: PopupMenuButton<String>(
                    tooltip: 'More options',
                    padding: EdgeInsets.zero,
                    constraints: const BoxConstraints(minWidth: 150),
                    position: PopupMenuPosition.under,
                    onSelected: (action) {
                      switch (action) {
                        case 'star':
                          widget.onToggleStar();
                        case 'rename':
                          widget.onRename();
                        case 'delete':
                          widget.onDelete();
                      }
                    },
                    itemBuilder: (ctx) => [
                      PopupMenuItem(
                        value: 'star',
                        height: 36,
                        child: Row(
                          children: [
                            Icon(
                              widget.thread.starred ? Icons.star_outline_rounded : Icons.star_rounded,
                              size: 16,
                              color: t.inkMuted,
                            ),
                            const SizedBox(width: 9),
                            Text(
                              widget.thread.starred ? 'Unstar' : 'Star',
                              style: AppTheme.sansStyle(size: 13, wght: 440, color: t.ink),
                            ),
                          ],
                        ),
                      ),
                      PopupMenuItem(
                        value: 'rename',
                        height: 36,
                        child: Row(
                          children: [
                            Icon(Icons.edit_outlined, size: 16, color: t.inkMuted),
                            const SizedBox(width: 9),
                            Text('Rename', style: AppTheme.sansStyle(size: 13, wght: 440, color: t.ink)),
                          ],
                        ),
                      ),
                      const PopupMenuDivider(height: 6),
                      PopupMenuItem(
                        value: 'delete',
                        height: 36,
                        child: Row(
                          children: [
                            Icon(Icons.delete_outline_rounded, size: 16, color: t.danger),
                            const SizedBox(width: 9),
                            Text('Delete', style: AppTheme.sansStyle(size: 13, wght: 460, color: t.danger)),
                          ],
                        ),
                      ),
                    ],
                    child: Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 2),
                      child: Icon(Icons.more_horiz_rounded, size: 16, color: t.inkMuted),
                    ),
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _AccountMenuTrigger extends StatefulWidget {
  const _AccountMenuTrigger({required this.compact, required this.workspacePath});

  final bool compact;
  final String? workspacePath;

  @override
  State<_AccountMenuTrigger> createState() => _AccountMenuTriggerState();
}

class _AccountMenuTriggerState extends State<_AccountMenuTrigger> {
  bool _hovered = false;

  @override
  Widget build(BuildContext context) {
    final t = context.tokens;
    final (initials, avatarColor, displayName, codeThemeLabel) =
        context.select<PreferencesViewModel, (String, Color, String, String)>(
      (p) => (p.initials, p.avatarColor, p.displayName, p.codeTheme.label),
    );
    final prefs = context.read<PreferencesViewModel>();

    return PopupMenuButton<String>(
      tooltip: 'Profile, code theme & settings',
      offset: const Offset(0, -10),
      position: PopupMenuPosition.over,
      onSelected: (value) {
        switch (value) {
          case 'profile':
            openSettingsPage(context, tab: 0);
          case 'code_theme':
            openSettingsPage(context, tab: 1);
          case 'keys':
            openSettingsPage(context, tab: 2);
          case 'light':
            prefs.setThemeMode(ThemeMode.light);
          case 'dark':
            prefs.setThemeMode(ThemeMode.dark);
          case 'system':
            prefs.setThemeMode(ThemeMode.system);
        }
      },
      itemBuilder: (ctx) => [
        PopupMenuItem<String>(
          enabled: false,
          height: 36,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Text(
                prefs.fullName.isEmpty ? 'Operator' : prefs.fullName,
                style: AppTheme.sansStyle(size: 12.5, wght: 560, color: t.ink),
              ),
              Text(
                prefs.workRole,
                style: AppTheme.sansStyle(size: 11, wght: 410, color: t.inkFaint),
              ),
            ],
          ),
        ),
        const PopupMenuDivider(height: 8),
        PopupMenuItem<String>(
          value: 'profile',
          height: 36,
          child: Row(
            children: [
              Icon(Icons.person_outline_rounded, size: 16, color: t.inkMuted),
              const SizedBox(width: 10),
              Expanded(child: Text('Profile', style: AppTheme.sansStyle(size: 13, wght: 440, color: t.ink))),
            ],
          ),
        ),
        PopupMenuItem<String>(
          value: 'code_theme',
          height: 36,
          child: Row(
            children: [
              Icon(Icons.palette_outlined, size: 16, color: t.inkMuted),
              const SizedBox(width: 10),
              Expanded(
                child: Text('Appearance & Code theme', style: AppTheme.sansStyle(size: 13, wght: 440, color: t.ink)),
              ),
              Text('⌘,', style: AppTheme.sansStyle(size: 11.5, wght: 440, color: t.inkFaint)),
            ],
          ),
        ),
        PopupMenuItem<String>(
          value: 'keys',
          height: 36,
          child: Row(
            children: [
              Icon(Icons.key_rounded, size: 16, color: t.inkMuted),
              const SizedBox(width: 10),
              Expanded(
                child: Text('Model Keys (BYOK)', style: AppTheme.sansStyle(size: 13, wght: 440, color: t.ink)),
              ),
            ],
          ),
        ),
        const PopupMenuDivider(height: 8),
        PopupMenuItem<String>(
          enabled: false,
          height: 26,
          child: Text('Color mode', style: AppTheme.sansStyle(size: 11.5, wght: 540, color: t.inkFaint)),
        ),
        for (final (key, label, mode) in [
          ('light', 'Light', ThemeMode.light),
          ('dark', 'Dark', ThemeMode.dark),
          ('system', 'Match system', ThemeMode.system),
        ])
          PopupMenuItem<String>(
            value: key,
            height: 34,
            child: Row(
              children: [
                Expanded(child: Text(label, style: AppTheme.sansStyle(size: 13, wght: 440, color: t.ink))),
                if (prefs.themeMode == mode) Icon(Icons.check_rounded, size: 16, color: t.accent),
              ],
            ),
          ),
      ],
      child: MouseRegion(
        cursor: SystemMouseCursors.click,
        onEnter: (_) => setState(() => _hovered = true),
        onExit: (_) => setState(() => _hovered = false),
        child: widget.compact
            ? UserAvatarBadge(
                initials: initials,
                backgroundColor: avatarColor,
                size: 28,
              )
            : AnimatedContainer(
                duration: ClaudeMotion.fast,
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 6),
                decoration: BoxDecoration(
                  color: _hovered ? t.subtle.withValues(alpha: 0.75) : Colors.transparent,
                  borderRadius: BorderRadius.circular(ApsaraRadius.md),
                ),
                child: Row(
                  children: [
                    UserAvatarBadge(
                      initials: initials,
                      backgroundColor: avatarColor,
                      size: 28,
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            displayName.isEmpty ? 'Operator' : displayName,
                            overflow: TextOverflow.ellipsis,
                            style: AppTheme.sansStyle(size: 13, wght: 520, color: t.ink, height: 1.2),
                          ),
                          Text(
                            '$codeThemeLabel · BYOK',
                            overflow: TextOverflow.ellipsis,
                            style: AppTheme.sansStyle(size: 11.2, wght: 410, color: t.inkFaint, height: 1.2),
                          ),
                        ],
                      ),
                    ),
                    Icon(Icons.unfold_more_rounded, size: 16, color: t.inkFaint),
                  ],
                ),
              ),
      ),
    );
  }
}
