import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';

import '../../../../data/repositories/engine_repository.dart';
import '../../../../domain/models/platform_models.dart';
import '../../../../main_config.dart';
import '../../../core/theme/app_theme.dart';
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
import 'search_palette_dialog.dart';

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

  void _toggleSidebar() => setState(() => _sidebarOpen = !_sidebarOpen);

  static bool _supportsNativeMenuBar() {
    if (!Platform.isMacOS) return false;
    final bindingName = WidgetsBinding.instance.runtimeType.toString();
    return !bindingName.contains('Test');
  }

  @override
  Widget build(BuildContext context) {
    final t = context.tokens;
    final workspaces = context.watch<WorkspaceViewModel>();
    final chat = context.watch<ChatViewModel>();
    final platform = context.watch<PlatformViewModel>();
    final preferences = context.watch<PreferencesViewModel>();
    final browser = context.watch<BrowserViewModel>();
    final changesVm = context.watch<WorkspaceChangesViewModel>();
    final isMock = context.read<AppConfig>().engineMode == EngineMode.mock;

    final activeArtifact = chat.activeArtifact;
    final inChat = platform.section == NavSection.chat;
    final showArtifactPane = inChat && activeArtifact != null;
    final showChangesPane = inChat && activeArtifact == null && changesVm.paneOpen;
    final showBrowserPane =
        inChat && activeArtifact == null && !changesVm.paneOpen && browser.splitPaneOpen;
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
        const SingleActivator(LogicalKeyboardKey.keyK, meta: true): () =>
            showSearchPaletteDialog(context, workspaces: workspaces, chat: chat),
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
              final rightPaneWidth = !showRightPane
                  ? 0.0
                  : (constraints.maxWidth * _splitRatio).clamp(380.0, constraints.maxWidth * 0.64);

              return Row(
                children: [
                  AnimatedContainer(
                    duration: ClaudeMotion.medium,
                    curve: ClaudeMotion.springOut,
                    width: _sidebarOpen ? 268 : 52,
                    clipBehavior: Clip.hardEdge,
                    decoration: BoxDecoration(
                      color: t.sidebar,
                      border: Border(right: BorderSide(color: t.border)),
                    ),
                    child: AnimatedSwitcher(
                      duration: ClaudeMotion.fast,
                      child: _sidebarOpen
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
                    child: ClaudeViewportSwitcher(
                      child: switch (platform.section) {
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
                  if (showRightPane)
                    _SplitResizeHandle(
                      onDragStart: () => setState(() => _draggingSplit = true),
                      onDragEnd: () => setState(() => _draggingSplit = false),
                      onDelta: (dx) {
                        setState(() {
                          final nextWidth = (rightPaneWidth - dx)
                              .clamp(380.0, constraints.maxWidth * 0.64);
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
                                        workspacePath: workspaces.current,
                                      )
                                    : BuiltInBrowserView(
                                        browser: browser,
                                        platform: platform,
                                        workspaces: workspaces,
                                        chat: chat,
                                        isSplitPane: true,
                                      ),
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
          label: 'Apsara',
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
  });

  final VoidCallback onDragStart;
  final VoidCallback onDragEnd;
  final ValueChanged<double> onDelta;

  @override
  State<_SplitResizeHandle> createState() => _SplitResizeHandleState();
}

class _SplitResizeHandleState extends State<_SplitResizeHandle> {
  bool _hovered = false;

  @override
  Widget build(BuildContext context) {
    final t = context.tokens;
    return MouseRegion(
      cursor: SystemMouseCursors.resizeColumn,
      onEnter: (_) => setState(() => _hovered = true),
      onExit: (_) => setState(() => _hovered = false),
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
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
    );
  }
}
