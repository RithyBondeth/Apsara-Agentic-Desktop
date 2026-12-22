import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';

import '../../../../domain/models/platform_models.dart';
import '../../../core/i18n/app_strings.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/widgets/apsara_widgets.dart';
import '../../browser/view_models/browser_view_model.dart';
import '../../changes/view_models/workspace_changes_view_model.dart';
import '../../chat/view_models/chat_view_model.dart';
import '../../platform/view_models/platform_view_model.dart';
import '../../settings/view_models/preferences_view_model.dart';
import '../../settings/views/settings_dialog.dart';
import '../../workspace/view_models/workspace_view_model.dart';
import '../../workspace/views/workspace_sidebar.dart';
import 'shortcuts_sheet_dialog.dart';

Future<void> showSearchPaletteDialog(
  BuildContext context, {
  required WorkspaceViewModel workspaces,
  required ChatViewModel chat,
  VoidCallback? onToggleOutputDrawer,
}) {
  return showGeneralDialog<void>(
    context: context,
    barrierDismissible: true,
    barrierLabel: 'Dismiss command palette',
    barrierColor: Colors.black.withValues(alpha: 0.36),
    transitionDuration: ClaudeMotion.medium,
    pageBuilder: (dialogContext, _, _) => SearchPaletteDialog(
      workspaces: workspaces,
      chat: chat,
      onToggleOutputDrawer: onToggleOutputDrawer,
    ),
    transitionBuilder: (context, animation, _, child) {
      final curved = CurvedAnimation(parent: animation, curve: ClaudeMotion.springOut);
      return FadeTransition(
        opacity: curved,
        child: ScaleTransition(
          scale: Tween<double>(begin: 0.96, end: 1.0).animate(curved),
          alignment: const Alignment(0, -0.35),
          child: child,
        ),
      );
    },
  );
}

enum _PaletteGroup { actions, navigate, chats }

class _PaletteEntry {
  const _PaletteEntry({
    required this.group,
    required this.icon,
    required this.title,
    required this.onSelect,
    this.subtitle,
    this.shortcut,
    this.keywords = '',
    this.accentIcon = false,
  });

  final _PaletteGroup group;
  final IconData icon;
  final String title;
  final String? subtitle;
  final String? shortcut;
  final String keywords;
  final bool accentIcon;
  final VoidCallback onSelect;

  bool matches(String query) {
    if (query.isEmpty) return true;
    final q = query.toLowerCase();
    return title.toLowerCase().contains(q) ||
        (subtitle?.toLowerCase().contains(q) ?? false) ||
        keywords.toLowerCase().contains(q);
  }
}

/// Raycast/Linear-grade `⌘K` Command Palette with full `↑`/`↓`/`↵` keyboard navigation,
/// fuzzy-filtered conversations, mode/theme switches, split panes, and section navigation.
class SearchPaletteDialog extends StatefulWidget {
  const SearchPaletteDialog({
    super.key,
    required this.workspaces,
    required this.chat,
    this.onToggleOutputDrawer,
  });

  final WorkspaceViewModel workspaces;
  final ChatViewModel chat;
  final VoidCallback? onToggleOutputDrawer;

  @override
  State<SearchPaletteDialog> createState() => _SearchPaletteDialogState();
}

class _SearchPaletteDialogState extends State<SearchPaletteDialog> {
  final _controller = TextEditingController();
  final _scrollController = ScrollController();
  late final FocusNode _inputFocus = FocusNode(onKeyEvent: _handleKeyEvent);
  int _selectedIndex = 0;

  @override
  void initState() {
    super.initState();
    _controller.addListener(_onQueryChanged);
  }

  void _onQueryChanged() {
    setState(() => _selectedIndex = 0);
  }

  @override
  void dispose() {
    _controller
      ..removeListener(_onQueryChanged)
      ..dispose();
    _scrollController.dispose();
    _inputFocus.dispose();
    super.dispose();
  }

  List<_PaletteEntry> _buildEntries(BuildContext context) {
    final query = _controller.text.trim();
    final platform = context.read<PlatformViewModel>();
    final prefs = context.read<PreferencesViewModel>();
    final browser = context.read<BrowserViewModel>();
    final changesVm = context.read<WorkspaceChangesViewModel>();
    final brightness = Theme.of(context).brightness;
    final isDark = brightness == Brightness.dark;

    void closeAndRun(VoidCallback fn) {
      Navigator.of(context).pop();
      fn();
    }

    final actionEntries = <_PaletteEntry>[
      _PaletteEntry(
        group: _PaletteGroup.actions,
        icon: Icons.add_circle_outline_rounded,
        title: 'Start a new chat',
        shortcut: '⌘N',
        keywords: 'new session conversation clear',
        accentIcon: true,
        onSelect: () => closeAndRun(() {
          if (!widget.chat.isRunning) {
            platform.setSection(NavSection.chat);
            widget.chat.newSession();
          }
        }),
      ),
      _PaletteEntry(
        group: _PaletteGroup.actions,
        icon: Icons.folder_open_outlined,
        title: 'Open project folder…',
        shortcut: '⌘O',
        keywords: 'workspace repo directory mount',
        onSelect: () => closeAndRun(() => pickAndOpenWorkspace(widget.workspaces, widget.chat)),
      ),
      _PaletteEntry(
        group: _PaletteGroup.actions,
        icon: isDark ? Icons.light_mode_outlined : Icons.dark_mode_outlined,
        title: isDark ? 'Switch to Light theme (Angkor Sandstone)' : 'Switch to Dark theme (Khmer Dusk)',
        keywords: 'theme appearance dark light mode color',
        onSelect: () => closeAndRun(() {
          prefs.setThemeMode(isDark ? ThemeMode.light : ThemeMode.dark);
        }),
      ),
      _PaletteEntry(
        group: _PaletteGroup.actions,
        icon: Icons.translate_rounded,
        title: prefs.locale == AppLocale.km
            ? 'Switch language to English'
            : 'Switch language to Khmer (ភាសាខ្មែរ)',
        keywords: 'language locale khmer english ភាសាខ្មែរ translate',
        onSelect: () => closeAndRun(() {
          prefs.setLocale(prefs.locale == AppLocale.km ? AppLocale.en : AppLocale.km);
        }),
      ),
      _PaletteEntry(
        group: _PaletteGroup.actions,
        icon: Icons.difference_outlined,
        title: 'Toggle Git Changes & Checkpoints pane',
        shortcut: '⌘⇧D',
        keywords: 'git diff status undo checkpoint revert',
        onSelect: () => closeAndRun(() {
          platform.setSection(NavSection.chat);
          if (!changesVm.paneOpen) {
            widget.chat.closeArtifact();
            browser.toggleSplitPane(open: false);
            changesVm.refresh(widget.workspaces.current);
          }
          changesVm.togglePane();
        }),
      ),
      _PaletteEntry(
        group: _PaletteGroup.actions,
        icon: Icons.public_rounded,
        title: 'Toggle Built-in Browser split pane',
        shortcut: '⌘⇧B',
        keywords: 'web preview webview devtools console',
        onSelect: () => closeAndRun(() {
          platform.setSection(NavSection.chat);
          if (!browser.splitPaneOpen) {
            widget.chat.closeArtifact();
            changesVm.togglePane(open: false);
          }
          browser.toggleSplitPane();
        }),
      ),
      if (widget.onToggleOutputDrawer != null)
        _PaletteEntry(
          group: _PaletteGroup.actions,
          icon: Icons.terminal_rounded,
          title: 'Toggle Engine Output diagnostics drawer',
          shortcut: '⌘J',
          keywords: 'logs stdio rpc stderr console output',
          onSelect: () => closeAndRun(widget.onToggleOutputDrawer!),
        ),
      for (final mode in AgentExecutionMode.values)
        _PaletteEntry(
          group: _PaletteGroup.actions,
          icon: switch (mode) {
            AgentExecutionMode.chat => Icons.chat_bubble_outline_rounded,
            AgentExecutionMode.plan => Icons.checklist_rounded,
            AgentExecutionMode.agent => Icons.bolt_rounded,
          },
          title: 'Switch mode to ${mode.label}',
          subtitle: widget.chat.executionMode == mode ? 'Current mode' : null,
          keywords: 'mode execution ${mode.name}',
          onSelect: () => closeAndRun(() {
            platform.setSection(NavSection.chat);
            widget.chat.setExecutionMode(mode);
          }),
        ),
      _PaletteEntry(
        group: _PaletteGroup.actions,
        icon: Icons.keyboard_outlined,
        title: 'Keyboard shortcuts reference',
        shortcut: '⌘/',
        keywords: 'keys hotkeys help bindings',
        onSelect: () => closeAndRun(() => showShortcutsSheetDialog(context)),
      ),
      _PaletteEntry(
        group: _PaletteGroup.actions,
        icon: Icons.settings_outlined,
        title: 'Settings, Profile & Code Theme',
        shortcut: '⌘,',
        keywords: 'preferences font syntax theme profile',
        onSelect: () => closeAndRun(() => openSettingsPage(context)),
      ),
    ];

    final navEntries = <_PaletteEntry>[
      _PaletteEntry(
        group: _PaletteGroup.navigate,
        icon: Icons.chat_bubble_outline_rounded,
        title: 'Go to Chat',
        shortcut: '⌘1',
        keywords: 'home conversation',
        onSelect: () => closeAndRun(() => platform.setSection(NavSection.chat)),
      ),
      _PaletteEntry(
        group: _PaletteGroup.navigate,
        icon: Icons.public_rounded,
        title: 'Go to Built-in Browser',
        shortcut: '⌘2',
        keywords: 'webview preview localhost',
        onSelect: () => closeAndRun(() => platform.setSection(NavSection.browser)),
      ),
      _PaletteEntry(
        group: _PaletteGroup.navigate,
        icon: Icons.folder_outlined,
        title: 'Go to Projects Hub',
        shortcut: '⌘3',
        keywords: 'workspaces repositories instructions',
        onSelect: () => closeAndRun(() => platform.setSection(NavSection.projects)),
      ),
      _PaletteEntry(
        group: _PaletteGroup.navigate,
        icon: Icons.extension_outlined,
        title: 'Go to Plugins & Skills',
        shortcut: '⌘4',
        keywords: 'mcp servers marketplace tools',
        onSelect: () => closeAndRun(() => platform.setSection(NavSection.plugins)),
      ),
      _PaletteEntry(
        group: _PaletteGroup.navigate,
        icon: Icons.schedule_send_outlined,
        title: 'Go to Automations',
        shortcut: '⌘5',
        keywords: 'cron scheduled tasks jobs',
        onSelect: () => closeAndRun(() => platform.setSection(NavSection.automations)),
      ),
      _PaletteEntry(
        group: _PaletteGroup.navigate,
        icon: Icons.phone_iphone_rounded,
        title: 'Go to Remote Companion',
        shortcut: '⌘6',
        keywords: 'mobile phone pair sync',
        onSelect: () => closeAndRun(() => platform.setSection(NavSection.remote)),
      ),
    ];

    final matchingThreads = widget.chat.searchThreads(query);
    final threadEntries = <_PaletteEntry>[
      for (final thread in matchingThreads)
        _PaletteEntry(
          group: _PaletteGroup.chats,
          icon: thread.starred ? Icons.star_rounded : Icons.chat_bubble_outline_rounded,
          title: thread.title,
          subtitle: '${thread.messages.length} messages',
          accentIcon: thread.starred,
          onSelect: () => closeAndRun(() {
            platform.setSection(NavSection.chat);
            openThread(widget.workspaces, widget.chat, thread.id);
          }),
        ),
    ];

    if (query.isEmpty) {
      // Curated default view: top actions + all conversations
      return [
        ...actionEntries.take(6),
        ...threadEntries,
      ];
    }

    return [
      ...threadEntries,
      ...actionEntries.where((e) => e.matches(query)),
      ...navEntries.where((e) => e.matches(query)),
    ];
  }

  KeyEventResult _handleKeyEvent(FocusNode node, KeyEvent event) {
    if (event is! KeyDownEvent && event is! KeyRepeatEvent) {
      return KeyEventResult.ignored;
    }
    final entries = _buildEntries(context);
    if (event.logicalKey == LogicalKeyboardKey.arrowDown) {
      if (entries.isNotEmpty) {
        setState(() => _selectedIndex = (_selectedIndex + 1) % entries.length);
      }
      return KeyEventResult.handled;
    }
    if (event.logicalKey == LogicalKeyboardKey.arrowUp) {
      if (entries.isNotEmpty) {
        setState(() => _selectedIndex = (_selectedIndex - 1 + entries.length) % entries.length);
      }
      return KeyEventResult.handled;
    }
    if (event.logicalKey == LogicalKeyboardKey.enter) {
      if (entries.isNotEmpty) {
        final idx = _selectedIndex.clamp(0, entries.length - 1);
        entries[idx].onSelect();
      }
      return KeyEventResult.handled;
    }
    if (event.logicalKey == LogicalKeyboardKey.escape) {
      Navigator.of(context).pop();
      return KeyEventResult.handled;
    }
    return KeyEventResult.ignored;
  }

  @override
  Widget build(BuildContext context) {
    final t = context.tokens;
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final query = _controller.text.trim();
    final entries = _buildEntries(context);
    final activeIdx = entries.isEmpty ? -1 : _selectedIndex.clamp(0, entries.length - 1);

    // Group entries while keeping flat index for keyboard selection
    final rows = <Widget>[];
    _PaletteGroup? currentGroup;
    for (var i = 0; i < entries.length; i++) {
      final entry = entries[i];
      if (entry.group != currentGroup) {
        if (currentGroup != null) rows.add(const SizedBox(height: 6));
        currentGroup = entry.group;
        rows.add(_PaletteHeader(
          label: switch (entry.group) {
            _PaletteGroup.actions => 'Actions',
            _PaletteGroup.navigate => 'Navigate',
            _PaletteGroup.chats => 'Chats',
          },
        ));
      }
      final idx = i;
      rows.add(_PaletteRow(
        icon: entry.icon,
        title: entry.title,
        subtitle: entry.subtitle,
        shortcut: entry.shortcut,
        selected: idx == activeIdx,
        accentIcon: entry.accentIcon,
        onHover: () {
          if (_selectedIndex != idx) setState(() => _selectedIndex = idx);
        },
        onTap: entry.onSelect,
      ));
    }

    return Dialog(
      alignment: const Alignment(0, -0.35),
      backgroundColor: t.card,
      elevation: 0,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(ApsaraRadius.lg),
        side: BorderSide(color: t.borderStrong),
      ),
      child: Container(
        constraints: const BoxConstraints(maxWidth: 560, maxHeight: 460),
        decoration: BoxDecoration(
          color: t.card,
          borderRadius: BorderRadius.circular(ApsaraRadius.lg),
          boxShadow: [
            BoxShadow(
              color: Colors.black.withValues(alpha: isDark ? 0.48 : 0.14),
              blurRadius: 32,
              offset: const Offset(0, 12),
            ),
          ],
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(14, 10, 12, 10),
              child: Row(
                children: [
                  ApsaraMascot(
                    state: query.isEmpty
                        ? ApsaraMascotState.idle
                        : entries.isEmpty
                            ? ApsaraMascotState.thinking
                            : ApsaraMascotState.verifying,
                    height: 28,
                    interactive: false,
                    showAura: false,
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: TextField(
                      controller: _controller,
                      focusNode: _inputFocus,
                      autofocus: true,
                      style: AppTheme.sansStyle(size: 14.5, wght: 440, color: t.ink),
                      decoration: InputDecoration(
                        filled: false,
                        border: InputBorder.none,
                        enabledBorder: InputBorder.none,
                        focusedBorder: InputBorder.none,
                        isDense: true,
                        contentPadding: const EdgeInsets.symmetric(vertical: 6),
                        hintText: 'Search chats, commands, modes, or jump to a view…',
                        hintStyle: AppTheme.sansStyle(size: 14, wght: 410, color: t.inkFaint),
                      ),
                    ),
                  ),
                  if (query.isNotEmpty) ...[
                    ChromeIconButton(
                      icon: Icons.close_rounded,
                      size: 15,
                      tooltip: 'Clear search',
                      onPressed: () => _controller.clear(),
                    ),
                    const SizedBox(width: 4),
                  ],
                  _KeyCap(label: 'ESC'),
                ],
              ),
            ),
            Divider(color: t.border, height: 1),
            Flexible(
              child: entries.isEmpty
                  ? Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 32),
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Text(
                            'No matching chats or commands for "$query"',
                            textAlign: TextAlign.center,
                            style: AppTheme.sansStyle(size: 13.5, wght: 440, color: t.inkMuted),
                          ),
                          const SizedBox(height: 6),
                          Text(
                            'Try "theme", "plan", "git", "browser", or a thread title.',
                            style: AppTheme.sansStyle(size: 12, wght: 410, color: t.inkFaint),
                          ),
                        ],
                      ),
                    )
                  : ListView(
                      controller: _scrollController,
                      shrinkWrap: true,
                      padding: const EdgeInsets.all(8),
                      children: rows,
                    ),
            ),
            Divider(color: t.border, height: 1),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 7),
              decoration: BoxDecoration(
                color: t.sidebar.withValues(alpha: 0.6),
                borderRadius: const BorderRadius.vertical(bottom: Radius.circular(ApsaraRadius.lg)),
              ),
              child: Row(
                children: [
                  _KeyCap(label: '↑↓'),
                  const SizedBox(width: 5),
                  Text('Navigate', style: AppTheme.sansStyle(size: 11, wght: 430, color: t.inkFaint)),
                  const SizedBox(width: 14),
                  _KeyCap(label: '↵'),
                  const SizedBox(width: 5),
                  Text('Run', style: AppTheme.sansStyle(size: 11, wght: 430, color: t.inkFaint)),
                  const Spacer(),
                  Text(
                    '${entries.length} ${entries.length == 1 ? 'result' : 'results'}',
                    style: AppTheme.monoStyle(size: 10.5, wght: 450, color: t.inkFaint),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _KeyCap extends StatelessWidget {
  const _KeyCap({required this.label});
  final String label;

  @override
  Widget build(BuildContext context) {
    final t = context.tokens;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 5.5, vertical: 2),
      decoration: BoxDecoration(
        color: t.subtle,
        borderRadius: BorderRadius.circular(ApsaraRadius.xs),
        border: Border.all(color: t.border),
      ),
      child: Text(
        label,
        style: AppTheme.monoStyle(size: 10, wght: 520, color: t.inkMuted, height: 1.1),
      ),
    );
  }
}

class _PaletteHeader extends StatelessWidget {
  const _PaletteHeader({required this.label});
  final String label;

  @override
  Widget build(BuildContext context) {
    final t = context.tokens;
    return Padding(
      padding: const EdgeInsets.fromLTRB(10, 4, 10, 4),
      child: Text(
        label.toUpperCase(),
        style: AppTheme.sansStyle(
          size: 10.5,
          wght: 600,
          color: t.inkFaint,
          letterSpacing: 0.55,
        ),
      ),
    );
  }
}

class _PaletteRow extends StatelessWidget {
  const _PaletteRow({
    required this.icon,
    required this.title,
    required this.selected,
    required this.onHover,
    required this.onTap,
    this.subtitle,
    this.shortcut,
    this.accentIcon = false,
  });

  final IconData icon;
  final String title;
  final String? subtitle;
  final String? shortcut;
  final bool selected;
  final bool accentIcon;
  final VoidCallback onHover;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final t = context.tokens;
    return MouseRegion(
      cursor: SystemMouseCursors.click,
      onEnter: (_) => onHover(),
      child: GestureDetector(
        onTap: onTap,
        child: AnimatedContainer(
          duration: ClaudeMotion.micro,
          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
          decoration: BoxDecoration(
            color: selected ? t.subtle : Colors.transparent,
            borderRadius: BorderRadius.circular(ApsaraRadius.sm),
            border: Border.all(
              color: selected ? t.borderStrong.withValues(alpha: 0.7) : Colors.transparent,
            ),
          ),
          child: Row(
            children: [
              Icon(
                icon,
                size: 16,
                color: accentIcon || selected ? t.accent : t.inkMuted,
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text(
                      title,
                      overflow: TextOverflow.ellipsis,
                      style: AppTheme.sansStyle(
                        size: 13.5,
                        wght: selected ? 520 : 450,
                        color: t.ink,
                        height: 1.25,
                      ),
                    ),
                    if (subtitle != null)
                      Text(
                        subtitle!,
                        overflow: TextOverflow.ellipsis,
                        style: AppTheme.sansStyle(
                          size: 11,
                          wght: 420,
                          color: t.inkFaint,
                          height: 1.2,
                        ),
                      ),
                  ],
                ),
              ),
              if (shortcut != null) _KeyCap(label: shortcut!),
            ],
          ),
        ),
      ),
    );
  }
}
