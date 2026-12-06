import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';

import '../../../../data/repositories/engine_repository.dart';
import '../../../../domain/models/artifact_item.dart';
import '../../../../domain/models/platform_models.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/widgets/apsara_widgets.dart';
import '../../../core/widgets/smooth_transitions.dart';
import '../../automations/views/automations_view.dart';
import '../../browser/view_models/browser_view_model.dart';
import '../../browser/views/built_in_browser_view.dart';
import '../../changes/view_models/workspace_changes_view_model.dart';
import '../../changes/views/workspace_changes_panel.dart';
import '../../chat/view_models/chat_view_model.dart';
import '../../chat/views/artifact_panel.dart';
import '../../chat/views/chat_view.dart';
import '../../platform/view_models/platform_view_model.dart';
import '../../plugins/views/plugins_marketplace_view.dart';
import '../../projects/views/projects_hub_view.dart';
import '../../remote/views/remote_companion_view.dart';
import '../../settings/view_models/preferences_view_model.dart';
import '../../settings/views/settings_dialog.dart';
import '../../settings/views/settings_view.dart';
import '../../workspace/view_models/workspace_view_model.dart';
import '../../workspace/views/workspace_sidebar.dart';
import 'engine_output_drawer.dart';
import 'search_palette_dialog.dart';
import 'shortcuts_sheet_dialog.dart';
import 'workspace_status_bar.dart';

/// Flagship 3-zone platform shell with:
/// - Native macOS `PlatformMenuBar` (`Apsara`, `File`, `View`, `Navigate`, `Window`)
/// - Collapsible Left Sidebar (`268px` <-> `52px` rail)
/// - Center Viewport (Chat, Browser, Projects, Plugins, Automations, Remote, Settings)
/// - Drag-Resizable Right Split-Pane (Artifacts, Built-in `WKWebView` Browser, or Git Changes & Checkpoints!)
class AppShell extends StatefulWidget {
  const AppShell({super.key});

  @override
  State<AppShell> createState() => _AppShellState();
}

class _AppShellState extends State<AppShell> {
  bool _sidebarOpen = true;
  double _splitRatio = 0.44;
  bool _draggingSplit = false;
  bool _outputDrawerOpen = false;
  double _outputDrawerHeight = 210.0;

  void _toggleSidebar() => setState(() => _sidebarOpen = !_sidebarOpen);
  void _toggleOutputDrawer() => setState(() => _outputDrawerOpen = !_outputDrawerOpen);

  static bool _supportsNativeMenuBar() {
    if (!Platform.isMacOS) return false;
    final bindingName = WidgetsBinding.instance.runtimeType.toString();
    return !bindingName.contains('Test');
  }

  @override
  Widget build(BuildContext context) {
    final t = context.tokens;
    // Read ViewModel references without subscribing the entire shell to every
    // high-frequency token delta; subscribe only to layout-affecting slices below.
    final workspaces = context.read<WorkspaceViewModel>();
    final chat = context.read<ChatViewModel>();
    final platform = context.read<PlatformViewModel>();
    final preferences = context.read<PreferencesViewModel>();
    final browser = context.read<BrowserViewModel>();
    final changesVm = context.read<WorkspaceChangesViewModel>();
    final isMock = context.select<PreferencesViewModel, bool>(
      (p) => p.engineMode == EngineMode.mock,
    );

    final section = context.select<PlatformViewModel, NavSection>((p) => p.section);
    final activeArtifact = context.select<ChatViewModel, ArtifactItem?>((c) => c.activeArtifact);
    final artifactCount = context.select<ChatViewModel, int>((c) => c.threadArtifacts.length);
    final changesPaneOpen = context.select<WorkspaceChangesViewModel, bool>((c) => c.paneOpen);
    final changesCount = context.select<WorkspaceChangesViewModel, int>((c) => c.changes.length);
    final browserSplitOpen = context.select<BrowserViewModel, bool>((b) => b.splitPaneOpen);
    final currentWorkspace = context.select<WorkspaceViewModel, String?>((w) => w.current);

    final inChat = section == NavSection.chat;
    final showArtifactPane = inChat && activeArtifact != null;
    final showChangesPane = inChat && activeArtifact == null && changesPaneOpen;
    final showBrowserPane =
        inChat && activeArtifact == null && !changesPaneOpen && browserSplitOpen;
    final showRightPane = showArtifactPane || showChangesPane || showBrowserPane;

    void toggleBrowserSplit() {
      platform.setSection(NavSection.chat);
      if (!browser.splitPaneOpen) {
        chat.closeArtifact();
        changesVm.togglePane(open: false);
      }
      browser.toggleSplitPane();
    }

    void toggleChangesSplit() {
      platform.setSection(NavSection.chat);
      if (!changesVm.paneOpen) {
        chat.closeArtifact();
        browser.toggleSplitPane(open: false);
        changesVm.refresh(workspaces.current);
      }
      changesVm.togglePane();
    }

    final scaffold = CallbackShortcuts(
      bindings: {
        const SingleActivator(LogicalKeyboardKey.keyB, meta: true): _toggleSidebar,
        const SingleActivator(LogicalKeyboardKey.keyB, meta: true, shift: true): toggleBrowserSplit,
        const SingleActivator(LogicalKeyboardKey.keyD, meta: true, shift: true): toggleChangesSplit,
        const SingleActivator(LogicalKeyboardKey.keyO, meta: true): () =>
            pickAndOpenWorkspace(workspaces, chat),
        const SingleActivator(LogicalKeyboardKey.period, meta: true): _toggleSidebar,
        const SingleActivator(LogicalKeyboardKey.keyN, meta: true): () {
          if (!chat.isRunning) {
            platform.setSection(NavSection.chat);
            chat.newSession();
          }
        },
        const SingleActivator(LogicalKeyboardKey.keyK, meta: true): () => showSearchPaletteDialog(
              context,
              workspaces: workspaces,
              chat: chat,
              onToggleOutputDrawer: _toggleOutputDrawer,
            ),
        const SingleActivator(LogicalKeyboardKey.keyL, meta: true): () {
          platform.setSection(NavSection.chat);
          chat.requestComposerFocus();
        },
        const SingleActivator(LogicalKeyboardKey.keyJ, meta: true): _toggleOutputDrawer,
        const SingleActivator(LogicalKeyboardKey.slash, meta: true): () =>
            showShortcutsSheetDialog(context),
        const SingleActivator(LogicalKeyboardKey.comma, meta: true): () => openSettingsPage(context),
        const SingleActivator(LogicalKeyboardKey.digit1, meta: true): () =>
            platform.setSection(NavSection.chat),
        const SingleActivator(LogicalKeyboardKey.digit2, meta: true): () =>
            platform.setSection(NavSection.browser),
        const SingleActivator(LogicalKeyboardKey.digit3, meta: true): () =>
            platform.setSection(NavSection.projects),
        const SingleActivator(LogicalKeyboardKey.digit4, meta: true): () =>
            platform.setSection(NavSection.plugins),
        const SingleActivator(LogicalKeyboardKey.digit5, meta: true): () =>
            platform.setSection(NavSection.automations),
        const SingleActivator(LogicalKeyboardKey.digit6, meta: true): () =>
            platform.setSection(NavSection.remote),
      },
      child: Focus(
        autofocus: true,
        child: Scaffold(
          backgroundColor: t.canvas,
          body: LayoutBuilder(
            builder: (context, constraints) {
              final effectiveSidebarOpen =
                  _sidebarOpen && !(showRightPane && constraints.maxWidth < 1080) && constraints.maxWidth >= 820;
              final sidebarWidth = effectiveSidebarOpen ? 268.0 : 52.0;
              final availableForRight = (constraints.maxWidth - sidebarWidth - 380.0).clamp(0.0, constraints.maxWidth * 0.64);
              final maxRight = availableForRight.clamp(280.0, constraints.maxWidth * 0.64);
              final minRight = 280.0.clamp(0.0, maxRight);
              final rightPaneWidth = !showRightPane
                  ? 0.0
                  : (constraints.maxWidth * _splitRatio).clamp(minRight, maxRight);

              return Column(
                children: [
                  Expanded(
                    child: Row(
                      children: [
                  AnimatedContainer(
                    duration: ClaudeMotion.medium,
                    curve: ClaudeMotion.springOut,
                    width: sidebarWidth,
                    clipBehavior: Clip.hardEdge,
                    decoration: BoxDecoration(
                      color: t.sidebar,
                      border: Border(right: BorderSide(color: t.border)),
                    ),
                    child: AnimatedSwitcher(
                      duration: ClaudeMotion.fast,
                      child: effectiveSidebarOpen
                          ? OverflowBox(
                              key: const ValueKey('expanded-sidebar'),
                              alignment: Alignment.topLeft,
                              minWidth: 268,
                              maxWidth: 268,
                              child: WorkspaceSidebar(
                                workspaces: workspaces,
                                chat: chat,
                                platform: platform,
                                onCollapse: _toggleSidebar,
                              ),
                            )
                          : SizedBox(
                              key: const ValueKey('collapsed-rail'),
                              width: 52,
                              child: CollapsedSidebarRail(
                                workspaces: workspaces,
                                chat: chat,
                                platform: platform,
                                onExpand: _toggleSidebar,
                              ),
                            ),
                    ),
                  ),
                  Expanded(
                    child: Column(
                      children: [
                        Expanded(
                          child: ClaudeViewportSwitcher(
                            child: switch (section) {
                              NavSection.chat => ChatView(
                                  key: const ValueKey('sec-chat'),
                                  workspaces: workspaces,
                                  chat: chat,
                                  platform: platform,
                                  isMock: isMock,
                                  sidebarOpen: _sidebarOpen,
                                ),
                              NavSection.browser => BuiltInBrowserView(
                                  key: const ValueKey('sec-browser'),
                                  browser: browser,
                                  platform: platform,
                                  workspaces: workspaces,
                                  chat: chat,
                                ),
                              NavSection.projects => ProjectsHubView(
                                  key: const ValueKey('sec-projects'),
                                  workspaces: workspaces,
                                  chat: chat,
                                  platform: platform,
                                ),
                              NavSection.plugins => PluginsMarketplaceView(
                                  key: const ValueKey('sec-plugins'),
                                  platform: platform,
                                ),
                              NavSection.automations => AutomationsView(
                                  key: const ValueKey('sec-automations'),
                                  platform: platform,
                                  workspaces: workspaces,
                                  chat: chat,
                                ),
                              NavSection.remote => RemoteCompanionView(
                                  key: const ValueKey('sec-remote'),
                                  platform: platform,
                                  workspaces: workspaces,
                                  chat: chat,
                                ),
                              NavSection.settings => SettingsView(
                                  key: const ValueKey('sec-settings'),
                                  platform: platform,
                                  preferences: preferences,
                                ),
                            },
                          ),
                        ),
                        AnimatedSize(
                          duration: ClaudeMotion.medium,
                          curve: ClaudeMotion.springOut,
                          alignment: Alignment.bottomCenter,
                          child: _outputDrawerOpen
                              ? EngineOutputDrawer(
                                  height: _outputDrawerHeight,
                                  isMock: isMock,
                                  workspacePath: currentWorkspace,
                                  onResizeDelta: (dy) => setState(() {
                                    _outputDrawerHeight =
                                        (_outputDrawerHeight - dy).clamp(130.0, 380.0);
                                  }),
                                  onResetHeight: () => setState(() => _outputDrawerHeight = 210.0),
                                  onClose: _toggleOutputDrawer,
                                )
                              : const SizedBox.shrink(),
                        ),
                      ],
                    ),
                  ),
                  if (showRightPane)
                    _SplitResizeHandle(
                      onDragStart: () => setState(() => _draggingSplit = true),
                      onDragEnd: () => setState(() => _draggingSplit = false),
                      onReset: () => setState(() => _splitRatio = 0.44),
                      onDelta: (dx) {
                        setState(() {
                          final nextWidth = (rightPaneWidth - dx).clamp(minRight, maxRight);
                          _splitRatio = nextWidth / constraints.maxWidth;
                        });
                      },
                    ),
                  AnimatedContainer(
                    duration: _draggingSplit ? Duration.zero : ClaudeMotion.panel,
                    curve: ClaudeMotion.springOut,
                    width: rightPaneWidth,
                    clipBehavior: Clip.hardEdge,
                    decoration: const BoxDecoration(),
                    child: !showRightPane
                        ? const SizedBox.shrink()
                        : OverflowBox(
                            alignment: Alignment.topLeft,
                            minWidth: rightPaneWidth,
                            maxWidth: rightPaneWidth,
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.stretch,
                              children: [
                                _RightPaneSwitcherBar(
                                  activePane: showArtifactPane
                                      ? _RightPaneKind.artifact
                                      : showChangesPane
                                          ? _RightPaneKind.changes
                                          : _RightPaneKind.browser,
                                  artifactCount: artifactCount,
                                  changesCount: changesCount,
                                  onSelect: (kind) {
                                    switch (kind) {
                                      case _RightPaneKind.artifact:
                                        final arts = chat.threadArtifacts;
                                        if (arts.isNotEmpty) {
                                          changesVm.togglePane(open: false);
                                          browser.toggleSplitPane(open: false);
                                          chat.openArtifact(chat.activeArtifact ?? arts.last);
                                        }
                                      case _RightPaneKind.changes:
                                        chat.closeArtifact();
                                        browser.toggleSplitPane(open: false);
                                        changesVm.refresh(workspaces.current);
                                        changesVm.togglePane(open: true);
                                      case _RightPaneKind.browser:
                                        chat.closeArtifact();
                                        changesVm.togglePane(open: false);
                                        browser.toggleSplitPane(open: true);
                                    }
                                  },
                                ),
                                Expanded(
                                  child: showArtifactPane
                                      ? ArtifactPanel(
                                          artifact: activeArtifact,
                                          allArtifacts: chat.threadArtifacts,
                                          onSelectArtifact: chat.openArtifact,
                                          onClose: chat.closeArtifact,
                                        )
                                      : showChangesPane
                                          ? WorkspaceChangesPanel(
                                              changesVm: changesVm,
                                              chat: chat,
                                              workspacePath: currentWorkspace,
                                            )
                                          : BuiltInBrowserView(
                                              browser: browser,
                                              platform: platform,
                                              workspaces: workspaces,
                                              chat: chat,
                                              isSplitPane: true,
                                            ),
                                ),
                              ],
                            ),
                          ),
                  ),
                ],
                    ),
                  ),
                  WorkspaceStatusBar(
                    isMock: isMock,
                    outputDrawerOpen: _outputDrawerOpen,
                    onToggleOutputDrawer: _toggleOutputDrawer,
                    onToggleChangesSplit: toggleChangesSplit,
                    onOpenCommandPalette: () => showSearchPaletteDialog(
                      context,
                      workspaces: workspaces,
                      chat: chat,
                      onToggleOutputDrawer: _toggleOutputDrawer,
                    ),
                  ),
                ],
              );
            },
          ),
        ),
      ),
    );

    if (!_supportsNativeMenuBar()) return scaffold;

    return PlatformMenuBar(
      menus: [
        PlatformMenu(
          label: 'Apsara Agentic',
          menus: [
            const PlatformProvidedMenuItem(type: PlatformProvidedMenuItemType.about),
            PlatformMenuItemGroup(
              members: [
                PlatformMenuItem(
                  label: 'Settings…',
                  shortcut: const SingleActivator(LogicalKeyboardKey.comma, meta: true),
                  onSelected: () => openSettingsPage(context),
                ),
                PlatformMenuItem(
                  label: 'Code Syntax Theme…',
                  onSelected: () => openSettingsPage(context, tab: 1),
                ),
              ],
            ),
            const PlatformProvidedMenuItem(type: PlatformProvidedMenuItemType.servicesSubmenu),
            const PlatformMenuItemGroup(
              members: [
                PlatformProvidedMenuItem(type: PlatformProvidedMenuItemType.hide),
                PlatformProvidedMenuItem(type: PlatformProvidedMenuItemType.hideOtherApplications),
                PlatformProvidedMenuItem(type: PlatformProvidedMenuItemType.showAllApplications),
              ],
            ),
            const PlatformMenuItemGroup(
              members: [
                PlatformProvidedMenuItem(type: PlatformProvidedMenuItemType.quit),
              ],
            ),
          ],
        ),
        PlatformMenu(
          label: 'File',
          menus: [
            PlatformMenuItem(
              label: 'New Chat',
              shortcut: const SingleActivator(LogicalKeyboardKey.keyN, meta: true),
              onSelected: chat.isRunning
                  ? null
                  : () {
                      platform.setSection(NavSection.chat);
                      chat.newSession();
                    },
            ),
            PlatformMenuItem(
              label: 'Open Project Folder…',
              shortcut: const SingleActivator(LogicalKeyboardKey.keyO, meta: true),
              onSelected: chat.isRunning ? null : () => pickAndOpenWorkspace(workspaces, chat),
            ),
            PlatformMenuItem(
              label: 'Search Chats & Commands…',
              shortcut: const SingleActivator(LogicalKeyboardKey.keyK, meta: true),
              onSelected: () =>
                  showSearchPaletteDialog(context, workspaces: workspaces, chat: chat),
            ),
          ],
        ),
        PlatformMenu(
          label: 'View',
          menus: [
            PlatformMenuItem(
              label: _sidebarOpen ? 'Hide Sidebar' : 'Show Sidebar',
              shortcut: const SingleActivator(LogicalKeyboardKey.keyB, meta: true),
              onSelected: _toggleSidebar,
            ),
            PlatformMenuItem(
              label: 'Split-Pane Browser',
              shortcut: const SingleActivator(LogicalKeyboardKey.keyB, meta: true, shift: true),
              onSelected: toggleBrowserSplit,
            ),
            PlatformMenuItem(
              label: 'Workspace Git Changes & Checkpoints',
              shortcut: const SingleActivator(LogicalKeyboardKey.keyD, meta: true, shift: true),
              onSelected: toggleChangesSplit,
            ),
            PlatformMenuItem(
              label: _outputDrawerOpen ? 'Hide Engine Output Drawer' : 'Show Engine Output Drawer',
              shortcut: const SingleActivator(LogicalKeyboardKey.keyJ, meta: true),
              onSelected: _toggleOutputDrawer,
            ),
            PlatformMenuItem(
              label: 'Keyboard Shortcuts…',
              shortcut: const SingleActivator(LogicalKeyboardKey.slash, meta: true),
              onSelected: () => showShortcutsSheetDialog(context),
            ),
            PlatformMenuItemGroup(
              members: [
                PlatformMenuItem(
                  label: 'Light Mode',
                  onSelected: () => preferences.setThemeMode(ThemeMode.light),
                ),
                PlatformMenuItem(
                  label: 'Dark Mode',
                  onSelected: () => preferences.setThemeMode(ThemeMode.dark),
                ),
                PlatformMenuItem(
                  label: 'Match System Appearance',
                  onSelected: () => preferences.setThemeMode(ThemeMode.system),
                ),
              ],
            ),
          ],
        ),
        PlatformMenu(
          label: 'Navigate',
          menus: [
            PlatformMenuItem(
              label: 'Chat',
              shortcut: const SingleActivator(LogicalKeyboardKey.digit1, meta: true),
              onSelected: () => platform.setSection(NavSection.chat),
            ),
            PlatformMenuItem(
              label: 'Built-in Browser',
              shortcut: const SingleActivator(LogicalKeyboardKey.digit2, meta: true),
              onSelected: () => platform.setSection(NavSection.browser),
            ),
            PlatformMenuItem(
              label: 'Projects Hub',
              shortcut: const SingleActivator(LogicalKeyboardKey.digit3, meta: true),
              onSelected: () => platform.setSection(NavSection.projects),
            ),
            PlatformMenuItem(
              label: 'Plugins & Skills',
              shortcut: const SingleActivator(LogicalKeyboardKey.digit4, meta: true),
              onSelected: () => platform.setSection(NavSection.plugins),
            ),
            PlatformMenuItem(
              label: 'Automations',
              shortcut: const SingleActivator(LogicalKeyboardKey.digit5, meta: true),
              onSelected: () => platform.setSection(NavSection.automations),
            ),
            PlatformMenuItem(
              label: 'Remote Phone Companion',
              shortcut: const SingleActivator(LogicalKeyboardKey.digit6, meta: true),
              onSelected: () => platform.setSection(NavSection.remote),
            ),
          ],
        ),
        const PlatformMenu(
          label: 'Window',
          menus: [
            PlatformProvidedMenuItem(type: PlatformProvidedMenuItemType.minimizeWindow),
            PlatformProvidedMenuItem(type: PlatformProvidedMenuItemType.zoomWindow),
          ],
        ),
      ],
      child: scaffold,
    );
  }
}

class _SplitResizeHandle extends StatefulWidget {
  const _SplitResizeHandle({
    required this.onDragStart,
    required this.onDragEnd,
    required this.onDelta,
    required this.onReset,
  });

  final VoidCallback onDragStart;
  final VoidCallback onDragEnd;
  final ValueChanged<double> onDelta;
  final VoidCallback onReset;

  @override
  State<_SplitResizeHandle> createState() => _SplitResizeHandleState();
}

class _SplitResizeHandleState extends State<_SplitResizeHandle> {
  bool _hovered = false;

  @override
  Widget build(BuildContext context) {
    final t = context.tokens;
    return Tooltip(
      message: 'Drag to resize · Double-click to reset',
      waitDuration: const Duration(milliseconds: 600),
      child: MouseRegion(
        cursor: SystemMouseCursors.resizeColumn,
        onEnter: (_) => setState(() => _hovered = true),
        onExit: (_) => setState(() => _hovered = false),
        child: GestureDetector(
          behavior: HitTestBehavior.opaque,
          onDoubleTap: widget.onReset,
          onHorizontalDragStart: (_) => widget.onDragStart(),
          onHorizontalDragUpdate: (details) => widget.onDelta(details.delta.dx),
          onHorizontalDragEnd: (_) => widget.onDragEnd(),
          onHorizontalDragCancel: widget.onDragEnd,
          child: SizedBox(
            width: 10,
            child: Center(
              child: AnimatedContainer(
                duration: ClaudeMotion.fast,
                width: _hovered ? 3.0 : 1.0,
                height: _hovered ? 48 : 28,
                decoration: BoxDecoration(
                  color: _hovered ? t.accent : t.borderStrong.withValues(alpha: 0.6),
                  borderRadius: BorderRadius.circular(999),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

enum _RightPaneKind { artifact, changes, browser }

class _RightPaneSwitcherBar extends StatelessWidget {
  const _RightPaneSwitcherBar({
    required this.activePane,
    required this.artifactCount,
    required this.changesCount,
    required this.onSelect,
  });

  final _RightPaneKind activePane;
  final int artifactCount;
  final int changesCount;
  final ValueChanged<_RightPaneKind> onSelect;

  @override
  Widget build(BuildContext context) {
    final t = context.tokens;
    return WindowDragArea(
      child: LayoutBuilder(
        builder: (context, constraints) {
          final showShortcutHint = constraints.maxWidth >= 430;
          return Padding(
            padding: const EdgeInsets.fromLTRB(4, 10, 12, 0),
            child: Row(
              children: [
                Expanded(
                  child: SingleChildScrollView(
                    scrollDirection: Axis.horizontal,
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        _PaneTabPill(
                          icon: Icons.layers_outlined,
                          label: artifactCount > 0 ? 'Artifact ($artifactCount)' : 'Artifact',
                          selected: activePane == _RightPaneKind.artifact,
                          enabled: artifactCount > 0 || activePane == _RightPaneKind.artifact,
                          onTap: () => onSelect(_RightPaneKind.artifact),
                        ),
                        const SizedBox(width: 6),
                        _PaneTabPill(
                          icon: Icons.difference_outlined,
                          label: changesCount > 0 ? 'Diff ($changesCount)' : 'Diff',
                          selected: activePane == _RightPaneKind.changes,
                          enabled: true,
                          onTap: () => onSelect(_RightPaneKind.changes),
                        ),
                        const SizedBox(width: 6),
                        _PaneTabPill(
                          icon: Icons.public_rounded,
                          label: 'Browser',
                          selected: activePane == _RightPaneKind.browser,
                          enabled: true,
                          onTap: () => onSelect(_RightPaneKind.browser),
                        ),
                      ],
                    ),
                  ),
                ),
                if (showShortcutHint) ...[
                  const SizedBox(width: 8),
                  Text(
                    '⌘⇧D · ⌘⇧B',
                    style: AppTheme.monoStyle(size: 10.5, wght: 440, color: t.inkFaint),
                  ),
                ],
              ],
            ),
          );
        },
      ),
    );
  }
}

class _PaneTabPill extends StatefulWidget {
  const _PaneTabPill({
    required this.icon,
    required this.label,
    required this.selected,
    required this.enabled,
    required this.onTap,
  });

  final IconData icon;
  final String label;
  final bool selected;
  final bool enabled;
  final VoidCallback onTap;

  @override
  State<_PaneTabPill> createState() => _PaneTabPillState();
}

class _PaneTabPillState extends State<_PaneTabPill> {
  bool _hovered = false;

  @override
  Widget build(BuildContext context) {
    final t = context.tokens;
    final fg = !widget.enabled
        ? t.inkFaint.withValues(alpha: 0.5)
        : widget.selected
            ? t.accent
            : (_hovered ? t.ink : t.inkMuted);
    return MouseRegion(
      cursor: widget.enabled ? SystemMouseCursors.click : SystemMouseCursors.basic,
      onEnter: (_) => setState(() => _hovered = true),
      onExit: (_) => setState(() => _hovered = false),
      child: GestureDetector(
        onTap: widget.enabled ? widget.onTap : null,
        child: AnimatedContainer(
          duration: ClaudeMotion.fast,
          padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 4.5),
          decoration: BoxDecoration(
            color: widget.selected
                ? t.accent.withValues(alpha: 0.12)
                : (_hovered && widget.enabled ? t.subtle : Colors.transparent),
            borderRadius: BorderRadius.circular(5),
            border: Border.all(
              color: widget.selected ? t.accent.withValues(alpha: 0.48) : t.border,
            ),
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(widget.icon, size: 13.5, color: fg),
              const SizedBox(width: 5),
              Text(
                widget.label,
                style: AppTheme.sansStyle(
                  size: 11.8,
                  wght: widget.selected ? 590 : 470,
                  color: fg,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
