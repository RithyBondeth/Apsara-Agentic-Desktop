import 'package:flutter/material.dart';
import 'package:webview_flutter/webview_flutter.dart';

import '../../../../domain/models/platform_models.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/widgets/apsara_widgets.dart';
import '../../../core/widgets/smooth_transitions.dart';
import '../../chat/view_models/chat_view_model.dart';
import '../../platform/view_models/platform_view_model.dart';
import '../../workspace/view_models/workspace_view_model.dart';
import '../view_models/browser_view_model.dart';

/// Native `WKWebView` Built-in Browser & Live Preview working in both:
/// - Full-stage mode (`NavSection.browser`)
/// - Side-by-side Right Split-Pane mode (`isSplitPane: true`) next to Chat
class BuiltInBrowserView extends StatefulWidget {
  const BuiltInBrowserView({
    super.key,
    required this.browser,
    required this.platform,
    required this.workspaces,
    required this.chat,
    this.isSplitPane = false,
  });

  final BrowserViewModel browser;
  final PlatformViewModel platform;
  final WorkspaceViewModel workspaces;
  final ChatViewModel chat;
  final bool isSplitPane;

  @override
  State<BuiltInBrowserView> createState() => _BuiltInBrowserViewState();
}

class _BuiltInBrowserViewState extends State<BuiltInBrowserView> {
  final _urlController = TextEditingController();
  String? _lastSyncedUrl;

  @override
  void initState() {
    super.initState();
    _syncUrlField();
    widget.browser.addListener(_syncUrlField);
  }

  @override
  void didUpdateWidget(BuiltInBrowserView oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.browser != widget.browser) {
      oldWidget.browser.removeListener(_syncUrlField);
      widget.browser.addListener(_syncUrlField);
      _syncUrlField();
    }
  }

  void _syncUrlField() {
    final activeUrl = widget.browser.activeTab?.url;
    if (activeUrl != null && activeUrl != _lastSyncedUrl) {
      _lastSyncedUrl = activeUrl;
      _urlController.text = activeUrl;
    }
  }

  @override
  void dispose() {
    widget.browser.removeListener(_syncUrlField);
    _urlController.dispose();
    super.dispose();
  }

  Future<void> _sendPageContextToApsara() async {
    final tab = widget.browser.activeTab;
    if (tab == null) return;
    if (widget.workspaces.status != ConnectionStatus.connected) {
      await widget.workspaces.open(widget.workspaces.current ?? '/mock/browser-context');
    }
    final errors = tab.logs.where((l) => l.level == ConsoleLogLevel.error).map((l) => l.message).toList();
    final prompt = errors.isNotEmpty
        ? '🌐 Inspect `${tab.url}` ("${tab.title}") — DevConsole caught ${errors.length} error(s):\n```\n${errors.join("\n")}\n```\nExplain the cause and propose a fix.'
        : '🌐 Review the live page at `${tab.url}` ("${tab.title}") and suggest UI or accessibility improvements.';

    // Dock browser beside Chat so the user sees both the page and the response!
    widget.browser.toggleSplitPane(open: true);
    widget.platform.setSection(NavSection.chat);
    await widget.chat.send(prompt);
  }

  @override
  Widget build(BuildContext context) {
    final t = context.tokens;
    final browser = widget.browser;

    return ListenableBuilder(
      listenable: browser,
      builder: (context, _) {
        final tab = browser.activeTab;
        final errorCount = tab?.errorCount ?? 0;

        final content = Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            // 1. Multi-tab strip
            _BrowserTabBar(
              browser: browser,
              isSplitPane: widget.isSplitPane,
              onExpandFullScreen: () {
                browser.toggleSplitPane(open: false);
                widget.platform.setSection(NavSection.browser);
              },
              onDockSplitPane: () {
                browser.toggleSplitPane(open: true);
                widget.platform.setSection(NavSection.chat);
              },
              onCloseSplitPane: () => browser.toggleSplitPane(open: false),
            ),
            // 2. Navigation, Omnibox, Viewport & Agent Toolbar
            _BrowserToolbar(
              browser: browser,
              urlController: _urlController,
              isSplitPane: widget.isSplitPane,
              errorCount: errorCount,
              onSubmitUrl: browser.navigateActive,
              onAskApsara: _sendPageContextToApsara,
            ),
            // Thin loading progress indicator
            AnimatedContainer(
              duration: ClaudeMotion.fast,
              height: (tab != null && tab.isLoading) ? 2.0 : 0.0,
              child: tab != null && tab.isLoading
                  ? LinearProgressIndicator(
                      value: tab.progress,
                      backgroundColor: Colors.transparent,
                      color: t.accent,
                    )
                  : null,
            ),
            // 3. WebView Stage (with Responsive Frame + Agent Pilot border)
            Expanded(
              child: Container(
                color: t.sidebar.withValues(alpha: 0.45),
                child: Stack(
                  children: [
                    Center(
                      child: AnimatedContainer(
                        duration: ClaudeMotion.medium,
                        curve: ClaudeMotion.springOut,
                        width: browser.viewport.maxWidth ?? 4000,
                        margin: browser.viewport == BrowserViewportMode.desktop
                            ? EdgeInsets.zero
                            : const EdgeInsets.symmetric(vertical: 14, horizontal: 12),
                        decoration: BoxDecoration(
                          color: Colors.white,
                          borderRadius: browser.viewport == BrowserViewportMode.desktop
                              ? BorderRadius.zero
                              : BorderRadius.circular(20),
                          border: browser.agentPilotActive
                              ? Border.all(color: t.thinkingAccent, width: 2.2)
                              : (browser.viewport == BrowserViewportMode.desktop
                                  ? null
                                  : Border.all(color: t.borderStrong)),
                          boxShadow: browser.viewport == BrowserViewportMode.desktop
                              ? null
                              : [
                                  BoxShadow(
                                    color: Colors.black.withValues(alpha: 0.10),
                                    blurRadius: 24,
                                    offset: const Offset(0, 6),
                                  ),
                                ],
                        ),
                        clipBehavior: Clip.antiAlias,
                        child: tab == null
                            ? const SizedBox.shrink()
                            : (tab.controller != null
                                ? WebViewWidget(
                                    key: ValueKey(tab.id),
                                    controller: tab.controller!,
                                  )
                                : _HeadlessPreviewSurface(
                                    tab: tab,
                                    onSimulateError: browser.recordSimulatedError,
                                  )),
                      ),
                    ),
                    // Floating Agent Pilot badge when active
                    if (browser.agentPilotActive)
                      Positioned(
                        top: 12,
                        right: 14,
                        child: FadeSlideIn(
                          duration: ClaudeMotion.fast,
                          child: Container(
                            padding: const EdgeInsets.symmetric(horizontal: 11, vertical: 5),
                            decoration: BoxDecoration(
                              color: t.thinkingAccent,
                              borderRadius: BorderRadius.circular(999),
                              boxShadow: [
                                BoxShadow(
                                  color: t.thinkingAccent.withValues(alpha: 0.35),
                                  blurRadius: 12,
                                  offset: const Offset(0, 3),
                                ),
                              ],
                            ),
                            child: Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                const Icon(Icons.auto_awesome_rounded, size: 13, color: Colors.white),
                                const SizedBox(width: 6),
                                Text(
                                  'Agent Pilot attached',
                                  style: AppTheme.sansStyle(size: 11.5, wght: 560, color: Colors.white),
                                ),
                              ],
                            ),
                          ),
                        ),
                      ),
                  ],
                ),
              ),
            ),
            // 4. Collapsible JS DevConsole Drawer
            AnimatedSize(
              duration: ClaudeMotion.medium,
              curve: ClaudeMotion.springOut,
              child: browser.consoleOpen && tab != null
                  ? _DevConsoleDrawer(
                      tab: tab,
                      onClear: browser.clearActiveLogs,
                      onClose: browser.toggleConsole,
                      onSendErrors: _sendPageContextToApsara,
                    )
                  : const SizedBox.shrink(),
            ),
          ],
        );

        if (!widget.isSplitPane) return content;

        return Container(
          margin: const EdgeInsets.fromLTRB(0, 10, 10, 10),
          decoration: BoxDecoration(
            color: t.card,
            borderRadius: BorderRadius.circular(16),
            border: Border.all(color: t.border),
            boxShadow: [
              BoxShadow(
                color: Colors.black.withValues(alpha: 0.06),
                blurRadius: 20,
                offset: const Offset(-2, 4),
              ),
            ],
          ),
          clipBehavior: Clip.antiAlias,
          child: content,
        );
      },
    );
  }
}

class _BrowserTabBar extends StatelessWidget {
  const _BrowserTabBar({
    required this.browser,
    required this.isSplitPane,
    required this.onExpandFullScreen,
    required this.onDockSplitPane,
    required this.onCloseSplitPane,
  });

  final BrowserViewModel browser;
  final bool isSplitPane;
  final VoidCallback onExpandFullScreen;
  final VoidCallback onDockSplitPane;
  final VoidCallback onCloseSplitPane;

  @override
  Widget build(BuildContext context) {
    final t = context.tokens;
    final activeId = browser.activeTab?.id;

    return Container(
      height: 42,
      padding: const EdgeInsets.symmetric(horizontal: 10),
      decoration: BoxDecoration(
        color: t.sidebar.withValues(alpha: 0.75),
        border: Border(bottom: BorderSide(color: t.border)),
      ),
      child: Row(
        children: [
          Expanded(
            child: SingleChildScrollView(
              scrollDirection: Axis.horizontal,
              child: Row(
                children: [
                  for (final tab in browser.tabs)
                    _TabPill(
                      tab: tab,
                      selected: tab.id == activeId,
                      onSelect: () => browser.selectTab(tab.id),
                      onClose: () => browser.closeTab(tab.id),
                    ),
                  const SizedBox(width: 4),
                  ChromeIconButton(
                    icon: Icons.add_rounded,
                    size: 16,
                    tooltip: 'New browser tab',
                    onPressed: () => browser.openUrlTab('https://pub.dev', title: 'pub.dev'),
                  ),
                ],
              ),
            ),
          ),
          const SizedBox(width: 6),
          if (isSplitPane) ...[
            ChromeIconButton(
              icon: Icons.open_in_full_rounded,
              size: 15,
              tooltip: 'Expand browser to full view',
              onPressed: onExpandFullScreen,
            ),
            ChromeIconButton(
              icon: Icons.close_rounded,
              size: 17,
              tooltip: 'Close browser pane',
              onPressed: onCloseSplitPane,
            ),
          ] else
            Tooltip(
              message: 'Dock beside Chat as Split-Pane',
              child: OutlinedButton.icon(
                style: OutlinedButton.styleFrom(
                  padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
                  minimumSize: Size.zero,
                ),
                onPressed: onDockSplitPane,
                icon: const Icon(Icons.vertical_split_outlined, size: 14),
                label: const Text('Split beside Chat'),
              ),
            ),
        ],
      ),
    );
  }
}

class _TabPill extends StatefulWidget {
  const _TabPill({
    required this.tab,
    required this.selected,
    required this.onSelect,
    required this.onClose,
  });

  final BrowserTabState tab;
  final bool selected;
  final VoidCallback onSelect;
  final VoidCallback onClose;

  @override
  State<_TabPill> createState() => _TabPillState();
}

class _TabPillState extends State<_TabPill> {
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
          constraints: const BoxConstraints(maxWidth: 185),
          margin: const EdgeInsets.only(right: 4),
          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
          decoration: BoxDecoration(
            color: widget.selected
                ? t.card
                : (_hovered ? t.subtle.withValues(alpha: 0.7) : Colors.transparent),
            borderRadius: BorderRadius.circular(8),
            border: Border.all(
              color: widget.selected ? t.border : Colors.transparent,
            ),
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(
                widget.tab.inlineHtml != null ? Icons.bolt_rounded : Icons.public_rounded,
                size: 13.5,
                color: widget.selected ? t.accent : t.inkMuted,
              ),
              const SizedBox(width: 6),
              Flexible(
                child: Text(
                  widget.tab.title,
                  overflow: TextOverflow.ellipsis,
                  style: AppTheme.sansStyle(
                    size: 12,
                    wght: widget.selected ? 530 : 430,
                    color: widget.selected ? t.ink : t.inkMuted,
                  ),
                ),
              ),
              const SizedBox(width: 6),
              GestureDetector(
                onTap: widget.onClose,
                child: Icon(
                  Icons.close_rounded,
                  size: 13,
                  color: (_hovered || widget.selected) ? t.inkMuted : Colors.transparent,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _BrowserToolbar extends StatelessWidget {
  const _BrowserToolbar({
    required this.browser,
    required this.urlController,
    required this.isSplitPane,
    required this.errorCount,
    required this.onSubmitUrl,
    required this.onAskApsara,
  });

  final BrowserViewModel browser;
  final TextEditingController urlController;
  final bool isSplitPane;
  final int errorCount;
  final ValueChanged<String> onSubmitUrl;
  final VoidCallback onAskApsara;

  @override
  Widget build(BuildContext context) {
    final t = context.tokens;

    return LayoutBuilder(
      builder: (context, constraints) {
        final wideToolbar = !isSplitPane && constraints.maxWidth >= 780;
        return Container(
          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 7),
          decoration: BoxDecoration(
            color: t.card,
            border: Border(bottom: BorderSide(color: t.border)),
          ),
          child: Row(
            children: [
              ChromeIconButton(
                icon: Icons.arrow_back_rounded,
                size: 16,
                tooltip: 'Back',
                onPressed: browser.goBack,
              ),
              ChromeIconButton(
                icon: Icons.arrow_forward_rounded,
                size: 16,
                tooltip: 'Forward',
                onPressed: browser.goForward,
              ),
              ChromeIconButton(
                icon: Icons.refresh_rounded,
                size: 16,
                tooltip: 'Reload',
                onPressed: browser.reloadActive,
              ),
              const SizedBox(width: 6),
              // Smart URL / localhost / search omnibox
              Expanded(
                child: SizedBox(
                  height: 32,
                  child: TextField(
                    controller: urlController,
                    onSubmitted: onSubmitUrl,
                    style: AppTheme.monoStyle(size: 12, wght: 430, color: t.ink),
                    decoration: InputDecoration(
                      isDense: true,
                      filled: true,
                      fillColor: t.sidebar.withValues(alpha: 0.7),
                      contentPadding: const EdgeInsets.symmetric(horizontal: 12, vertical: 7),
                      hintText: 'Enter localhost:3000, URL, or search…',
                      hintStyle: AppTheme.sansStyle(size: 12.5, color: t.inkFaint),
                      border: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(999),
                        borderSide: BorderSide(color: t.border),
                      ),
                      enabledBorder: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(999),
                        borderSide: BorderSide(color: t.border),
                      ),
                      focusedBorder: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(999),
                        borderSide: BorderSide(color: t.borderFocus),
                      ),
                    ),
                  ),
                ),
              ),
              const SizedBox(width: 8),
              if (wideToolbar) ...[
                SlidingPillSegmented<BrowserViewportMode>(
                  items: BrowserViewportMode.values,
                  selected: browser.viewport,
                  compact: true,
                  iconBuilder: (m) => switch (m) {
                    BrowserViewportMode.desktop => Icons.desktop_mac_outlined,
                    BrowserViewportMode.tablet => Icons.tablet_mac_outlined,
                    BrowserViewportMode.mobile => Icons.phone_iphone_rounded,
                  },
                  labelBuilder: (m) => m.label,
                  onChanged: browser.setViewport,
                ),
                const SizedBox(width: 6),
              ],
              ChromeIconButton(
                icon: Icons.auto_awesome_outlined,
                size: 16,
                tooltip: browser.agentPilotActive ? 'Disable Agent Pilot' : 'Enable Agent Pilot',
                active: browser.agentPilotActive,
                onPressed: browser.toggleAgentPilot,
              ),
              // Console button with live red error badge
              Stack(
                clipBehavior: Clip.none,
                children: [
                  ChromeIconButton(
                    icon: Icons.terminal_rounded,
                    size: 16,
                    tooltip: 'Toggle JS DevConsole',
                    active: browser.consoleOpen,
                    onPressed: browser.toggleConsole,
                  ),
                  if (errorCount > 0)
                    Positioned(
                      right: 2,
                      top: 2,
                      child: Container(
                        padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 0.5),
                        decoration: BoxDecoration(
                          color: t.danger,
                          borderRadius: BorderRadius.circular(999),
                        ),
                        child: Text(
                          '$errorCount',
                          style: AppTheme.sansStyle(size: 9.5, wght: 650, color: Colors.white),
                        ),
                      ),
                    ),
                ],
              ),
              const SizedBox(width: 4),
              Tooltip(
                message: 'Send current page & console logs to Apsara Chat',
                child: FilledButton.tonalIcon(
                  style: FilledButton.styleFrom(
                    backgroundColor: t.accent.withValues(alpha: 0.13),
                    foregroundColor: t.accent,
                    padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                    minimumSize: Size.zero,
                    textStyle: AppTheme.sansStyle(size: 12, wght: 550),
                    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
                  ),
                  onPressed: onAskApsara,
                  icon: const Icon(Icons.chat_outlined, size: 14),
                  label: const Text('Ask Apsara'),
                ),
              ),
            ],
          ),
        );
      },
    );
  }
}

class _DevConsoleDrawer extends StatelessWidget {
  const _DevConsoleDrawer({
    required this.tab,
    required this.onClear,
    required this.onClose,
    required this.onSendErrors,
  });

  final BrowserTabState tab;
  final VoidCallback onClear;
  final VoidCallback onClose;
  final VoidCallback onSendErrors;

  @override
  Widget build(BuildContext context) {
    final t = context.tokens;
    return Container(
      height: 165,
      decoration: BoxDecoration(
        color: t.codeBg,
        border: Border(top: BorderSide(color: t.border)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Container(
            height: 32,
            padding: const EdgeInsets.symmetric(horizontal: 12),
            decoration: BoxDecoration(
              color: t.sidebar,
              border: Border(bottom: BorderSide(color: t.border)),
            ),
            child: Row(
              children: [
                Icon(Icons.terminal_rounded, size: 13.5, color: t.inkMuted),
                const SizedBox(width: 7),
                Text(
                  'JavaScript Console (${tab.logs.length})',
                  style: AppTheme.sansStyle(size: 11.5, wght: 550, color: t.inkSecondary),
                ),
                const Spacer(),
                if (tab.errorCount > 0)
                  TextButton(
                    style: TextButton.styleFrom(
                      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
                      minimumSize: Size.zero,
                      foregroundColor: t.danger,
                    ),
                    onPressed: onSendErrors,
                    child: const Text('Debug in Chat'),
                  ),
                ChromeIconButton(
                  icon: Icons.delete_sweep_outlined,
                  size: 15,
                  tooltip: 'Clear console',
                  onPressed: onClear,
                ),
                ChromeIconButton(
                  icon: Icons.keyboard_arrow_down_rounded,
                  size: 16,
                  tooltip: 'Hide console',
                  onPressed: onClose,
                ),
              ],
            ),
          ),
          Expanded(
            child: tab.logs.isEmpty
                ? Center(
                    child: Text(
                      'No console messages yet.',
                      style: AppTheme.sansStyle(size: 12, color: t.inkFaint),
                    ),
                  )
                : ListView.builder(
                    padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
                    itemCount: tab.logs.length,
                    itemBuilder: (context, i) {
                      final entry = tab.logs[i];
                      final color = switch (entry.level) {
                        ConsoleLogLevel.error => t.danger,
                        ConsoleLogLevel.warn => const Color(0xFFD97706),
                        ConsoleLogLevel.info => t.inkSecondary,
                      };
                      return Padding(
                        padding: const EdgeInsets.symmetric(vertical: 2.5),
                        child: Row(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              entry.timestamp,
                              style: AppTheme.monoStyle(size: 11, color: t.inkFaint),
                            ),
                            const SizedBox(width: 10),
                            Expanded(
                              child: SelectableText(
                                entry.message,
                                style: AppTheme.monoStyle(size: 11.8, color: color),
                              ),
                            ),
                          ],
                        ),
                      );
                    },
                  ),
          ),
        ],
      ),
    );
  }
}

/// Used only inside `flutter test` where macOS `WKWebView` platform views are unavailable.
class _HeadlessPreviewSurface extends StatelessWidget {
  const _HeadlessPreviewSurface({
    required this.tab,
    required this.onSimulateError,
  });

  final BrowserTabState tab;
  final VoidCallback onSimulateError;

  @override
  Widget build(BuildContext context) {
    final t = context.tokens;
    return ColoredBox(
      color: t.canvas,
      child: Center(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(Icons.public_rounded, size: 32, color: t.accent),
              const SizedBox(height: 10),
              Text(
                tab.title,
                style: AppTheme.serifStyle(size: 20, wght: 510, color: t.ink),
              ),
              const SizedBox(height: 4),
              Text(
                tab.url,
                style: AppTheme.monoStyle(size: 12, color: t.inkMuted),
              ),
              const SizedBox(height: 14),
              OutlinedButton(
                onPressed: onSimulateError,
                child: const Text('Simulate console.error()'),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
