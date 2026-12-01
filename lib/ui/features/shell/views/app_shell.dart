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

/// Flagship 3-zone platform shell combining Claude Desktop + Codex + Antigravity:
/// 1. Collapsible Left Sidebar (`268px` <-> `52px` rail)
/// 2. Smoothly transitioning Center Viewport (Chat, Browser, Projects, Plugins, Automations, Remote, Settings)
/// 3. Animated Right Split-Pane (Artifacts Inspector OR Live `WKWebView` Browser!)
class AppShell extends StatefulWidget {
  const AppShell({super.key});

  @override
  State<AppShell> createState() => _AppShellState();
}

class _AppShellState extends State<AppShell> {
  bool _sidebarOpen = true;

  void _toggleSidebar() => setState(() => _sidebarOpen = !_sidebarOpen);

  @override
  Widget build(BuildContext context) {
    final t = context.tokens;
    final workspaces = context.watch<WorkspaceViewModel>();
    final chat = context.watch<ChatViewModel>();
    final platform = context.watch<PlatformViewModel>();
    final preferences = context.watch<PreferencesViewModel>();
    final browser = context.watch<BrowserViewModel>();
    final isMock = context.read<AppConfig>().engineMode == EngineMode.mock;

    final activeArtifact = chat.activeArtifact;
    final showArtifactPane = platform.section == NavSection.chat && activeArtifact != null;
    final showBrowserPane =
        platform.section == NavSection.chat && activeArtifact == null && browser.splitPaneOpen;
    final showRightPane = showArtifactPane || showBrowserPane;

    return CallbackShortcuts(
      bindings: {
        const SingleActivator(LogicalKeyboardKey.keyB, meta: true): _toggleSidebar,
        const SingleActivator(LogicalKeyboardKey.keyB, meta: true, shift: true): () {
          platform.setSection(NavSection.chat);
          chat.closeArtifact();
          browser.toggleSplitPane();
        },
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
        const SingleActivator(LogicalKeyboardKey.digit1, meta: true): () => platform.setSection(NavSection.chat),
        const SingleActivator(LogicalKeyboardKey.digit2, meta: true): () => platform.setSection(NavSection.browser),
        const SingleActivator(LogicalKeyboardKey.digit3, meta: true): () => platform.setSection(NavSection.projects),
        const SingleActivator(LogicalKeyboardKey.digit4, meta: true): () => platform.setSection(NavSection.plugins),
        const SingleActivator(LogicalKeyboardKey.digit5, meta: true): () => platform.setSection(NavSection.automations),
        const SingleActivator(LogicalKeyboardKey.digit6, meta: true): () => platform.setSection(NavSection.remote),
      },
      child: Focus(
        autofocus: true,
        child: Scaffold(
          backgroundColor: t.canvas,
          body: LayoutBuilder(
            builder: (context, constraints) {
              final rightPaneWidth = !showRightPane
                  ? 0.0
                  : (constraints.maxWidth * (showBrowserPane ? 0.46 : 0.43)).clamp(390.0, 620.0);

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
                  AnimatedContainer(
                    duration: ClaudeMotion.panel,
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
  }
}
