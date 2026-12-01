import 'dart:convert';
import 'dart:io';

import 'package:flutter/widgets.dart';
import 'package:webview_flutter/webview_flutter.dart';

enum BrowserViewportMode {
  desktop('Desktop', null),
  tablet('Tablet', 768),
  mobile('Mobile', 390);

  const BrowserViewportMode(this.label, this.maxWidth);
  final String label;
  final double? maxWidth;
}

enum ConsoleLogLevel { info, warn, error }

class BrowserConsoleEntry {
  const BrowserConsoleEntry({
    required this.level,
    required this.message,
    required this.timestamp,
  });

  final ConsoleLogLevel level;
  final String message;
  final String timestamp;
}

class BrowserTabState {
  BrowserTabState({
    required this.id,
    required this.title,
    required this.url,
    this.inlineHtml,
    this.controller,
    this.isLoading = false,
    this.progress = 1.0,
    List<BrowserConsoleEntry>? logs,
  }) : logs = logs ?? [];

  final String id;
  String title;
  String url;
  String? inlineHtml;
  final WebViewController? controller;
  bool isLoading;
  double progress;
  final List<BrowserConsoleEntry> logs;

  int get errorCount => logs.where((l) => l.level == ConsoleLogLevel.error).length;
}

/// Manages embedded `WKWebView` tabs, split-pane state, responsive viewport testing,
/// injected JavaScript console capture, and Agent Browser Pilot state.
class BrowserViewModel extends ChangeNotifier {
  BrowserViewModel({bool? enableNativeWebView})
      : _nativeEnabled = enableNativeWebView ?? _canUseNativeWebView() {
    seedDefaultTabs(notify: false);
  }

  final bool _nativeEnabled;
  final List<BrowserTabState> _tabs = [];
  String? _activeTabId;
  bool _splitPaneOpen = false;
  bool _consoleOpen = false;
  bool _agentPilotActive = false;
  BrowserViewportMode _viewport = BrowserViewportMode.desktop;
  int _tabSeq = 0;

  bool get nativeEnabled => _nativeEnabled;
  List<BrowserTabState> get tabs => List.unmodifiable(_tabs);
  BrowserTabState? get activeTab =>
      _tabs.where((t) => t.id == _activeTabId).firstOrNull ?? _tabs.firstOrNull;
  bool get splitPaneOpen => _splitPaneOpen;
  bool get consoleOpen => _consoleOpen;
  bool get agentPilotActive => _agentPilotActive;
  BrowserViewportMode get viewport => _viewport;

  static bool _canUseNativeWebView() {
    if (Platform.environment.containsKey('FLUTTER_TEST')) return false;
    final bindingName = WidgetsBinding.instance.runtimeType.toString();
    if (bindingName.contains('Test')) return false;
    return WebViewPlatform.instance != null;
  }

  static String normalizeInputToUrl(String raw) {
    final trimmed = raw.trim();
    if (trimmed.isEmpty) return 'https://flutter.dev';
    if (trimmed.startsWith('http://') ||
        trimmed.startsWith('https://') ||
        trimmed.startsWith('about:') ||
        trimmed.startsWith('apsara://')) {
      return trimmed;
    }
    if (trimmed.startsWith('localhost') || trimmed.startsWith('127.0.0.1')) {
      return 'http://$trimmed';
    }
    if (!trimmed.contains(' ') && trimmed.contains('.')) {
      return 'https://$trimmed';
    }
    return 'https://duckduckgo.com/?q=${Uri.encodeComponent(trimmed)}';
  }

  void seedDefaultTabs({bool notify = true}) {
    if (_tabs.isNotEmpty) return;
    openHtmlTab(
      title: 'localhost:3000 · App Preview',
      displayUrl: 'http://localhost:3000/preview',
      html: _demoInteractivePreviewHtml,
      initialLogs: const [
        BrowserConsoleEntry(
          level: ConsoleLogLevel.info,
          message: '[HMR] Connected to local dev server at ws://localhost:3000',
          timestamp: '08:04:12',
        ),
      ],
      notify: notify,
    );
    openUrlTab('https://flutter.dev', title: 'Flutter Docs', makeActive: false, notify: notify);
  }

  void toggleSplitPane({bool? open}) {
    final next = open ?? !_splitPaneOpen;
    if (_splitPaneOpen == next) return;
    _splitPaneOpen = next;
    if (_splitPaneOpen && _tabs.isEmpty) {
      seedDefaultTabs();
    }
    notifyListeners();
  }

  void toggleConsole() {
    _consoleOpen = !_consoleOpen;
    notifyListeners();
  }

  void toggleAgentPilot() {
    _agentPilotActive = !_agentPilotActive;
    final tab = activeTab;
    if (tab != null && _agentPilotActive) {
      _appendLog(
        tab,
        ConsoleLogLevel.info,
        '[Agent Pilot] Apsara attached to DOM & accessibility tree.',
      );
    }
    notifyListeners();
  }

  void setViewport(BrowserViewportMode mode) {
    if (_viewport == mode) return;
    _viewport = mode;
    notifyListeners();
  }

  void selectTab(String id) {
    if (_activeTabId == id) return;
    _activeTabId = id;
    notifyListeners();
  }

  void closeTab(String id) {
    final idx = _tabs.indexWhere((t) => t.id == id);
    if (idx < 0) return;
    _tabs.removeAt(idx);
    if (_activeTabId == id) {
      _activeTabId = _tabs.isEmpty ? null : _tabs[(idx - 1).clamp(0, _tabs.length - 1)].id;
    }
    if (_tabs.isEmpty) {
      openHtmlTab(
        title: 'New Tab',
        displayUrl: 'apsara://newtab',
        html: _demoInteractivePreviewHtml,
      );
      return;
    }
    notifyListeners();
  }

  BrowserTabState openUrlTab(
    String rawUrl, {
    String? title,
    bool makeActive = true,
    bool notify = true,
  }) {
    final url = normalizeInputToUrl(rawUrl);
    final id = 'tab-${++_tabSeq}';
    final tab = BrowserTabState(
      id: id,
      title: title ?? Uri.tryParse(url)?.host ?? url,
      url: url,
      controller: _createController(id, initialUrl: url),
    );
    _tabs.add(tab);
    if (makeActive || _activeTabId == null) {
      _activeTabId = id;
    }
    if (notify) notifyListeners();
    return tab;
  }

  BrowserTabState openHtmlTab({
    required String title,
    required String html,
    String displayUrl = 'apsara://artifact-preview',
    List<BrowserConsoleEntry> initialLogs = const [],
    bool makeActive = true,
    bool notify = true,
  }) {
    final id = 'tab-${++_tabSeq}';
    final tab = BrowserTabState(
      id: id,
      title: title,
      url: displayUrl,
      inlineHtml: html,
      controller: _createController(id, initialHtml: html),
      logs: List<BrowserConsoleEntry>.of(initialLogs),
    );
    _tabs.add(tab);
    if (makeActive || _activeTabId == null) {
      _activeTabId = id;
    }
    if (notify) notifyListeners();
    return tab;
  }

  Future<void> navigateActive(String rawInput) async {
    final tab = activeTab;
    if (tab == null) {
      openUrlTab(rawInput);
      return;
    }
    final url = normalizeInputToUrl(rawInput);
    tab.url = url;
    tab.inlineHtml = null;
    tab.title = Uri.tryParse(url)?.host.isNotEmpty == true ? Uri.parse(url).host : url;
    notifyListeners();
    if (tab.controller != null) {
      await tab.controller!.loadRequest(Uri.parse(url));
    }
  }

  Future<void> reloadActive() async {
    final tab = activeTab;
    if (tab == null) return;
    if (tab.inlineHtml != null && tab.controller != null) {
      await tab.controller!.loadHtmlString(tab.inlineHtml!);
    } else if (tab.controller != null) {
      await tab.controller!.reload();
    }
    notifyListeners();
  }

  Future<void> goBack() async {
    final ctrl = activeTab?.controller;
    if (ctrl != null && await ctrl.canGoBack()) {
      await ctrl.goBack();
    }
  }

  Future<void> goForward() async {
    final ctrl = activeTab?.controller;
    if (ctrl != null && await ctrl.canGoForward()) {
      await ctrl.goForward();
    }
  }

  void clearActiveLogs() {
    activeTab?.logs.clear();
    notifyListeners();
  }

  void recordSimulatedError() {
    final tab = activeTab;
    if (tab == null) return;
    _appendLog(
      tab,
      ConsoleLogLevel.error,
      'Uncaught TypeError: Cannot read properties of undefined (reading "sessionToken") at AuthBridge.ts:42',
    );
    _consoleOpen = true;
    notifyListeners();
  }

  WebViewController? _createController(String tabId, {String? initialUrl, String? initialHtml}) {
    if (!_nativeEnabled) return null;
    final ctrl = WebViewController();
    ctrl
      ..setJavaScriptMode(JavaScriptMode.unrestricted)
      ..addJavaScriptChannel(
        'ApsaraConsole',
        onMessageReceived: (msg) {
          final tab = _tabs.where((t) => t.id == tabId).firstOrNull;
          if (tab == null) return;
          try {
            final data = jsonDecode(msg.message) as Map<String, Object?>;
            final rawLevel = data['level'] as String? ?? 'info';
            final text = data['message'] as String? ?? msg.message;
            final level = switch (rawLevel) {
              'error' => ConsoleLogLevel.error,
              'warn' => ConsoleLogLevel.warn,
              _ => ConsoleLogLevel.info,
            };
            _appendLog(tab, level, text);
            if (level == ConsoleLogLevel.error) _consoleOpen = true;
            notifyListeners();
          } catch (_) {
            _appendLog(tab, ConsoleLogLevel.info, msg.message);
            notifyListeners();
          }
        },
      )
      ..setNavigationDelegate(
        NavigationDelegate(
          onPageStarted: (url) {
            final tab = _tabs.where((t) => t.id == tabId).firstOrNull;
            if (tab == null) return;
            tab.isLoading = true;
            tab.progress = 0.15;
            if (!url.startsWith('about:') && !url.startsWith('data:') && tab.inlineHtml == null) {
              tab.url = url;
            }
            notifyListeners();
          },
          onProgress: (p) {
            final tab = _tabs.where((t) => t.id == tabId).firstOrNull;
            if (tab == null) return;
            tab.progress = (p / 100.0).clamp(0.0, 1.0);
            notifyListeners();
          },
          onPageFinished: (url) async {
            final tab = _tabs.where((t) => t.id == tabId).firstOrNull;
            if (tab == null) return;
            tab.isLoading = false;
            tab.progress = 1.0;
            await ctrl.runJavaScript(_consoleHookScript);
            final title = await ctrl.getTitle();
            if (title != null && title.trim().isNotEmpty && tab.inlineHtml == null) {
              tab.title = title.trim();
            }
            notifyListeners();
          },
          onWebResourceError: (err) {
            final tab = _tabs.where((t) => t.id == tabId).firstOrNull;
            if (tab == null) return;
            tab.isLoading = false;
            _appendLog(tab, ConsoleLogLevel.error, '[Network] ${err.description}');
            notifyListeners();
          },
        ),
      );

    if (initialHtml != null) {
      ctrl.loadHtmlString(initialHtml);
    } else if (initialUrl != null) {
      ctrl.loadRequest(Uri.parse(initialUrl));
    }
    return ctrl;
  }

  void _appendLog(BrowserTabState tab, ConsoleLogLevel level, String message) {
    final now = DateTime.now();
    String two(int n) => n.toString().padLeft(2, '0');
    tab.logs.add(BrowserConsoleEntry(
      level: level,
      message: message,
      timestamp: '${two(now.hour)}:${two(now.minute)}:${two(now.second)}',
    ));
  }

  static const _consoleHookScript = '''
(function() {
  if (window.__apsaraHooked) return;
  window.__apsaraHooked = true;
  function forward(level, args) {
    try {
      var text = Array.prototype.slice.call(args).map(function(a) {
        return typeof a === 'object' ? JSON.stringify(a) : String(a);
      }).join(' ');
      if (window.ApsaraConsole) {
        window.ApsaraConsole.postMessage(JSON.stringify({level: level, message: text}));
      }
    } catch (e) {}
  }
  ['log', 'warn', 'error'].forEach(function(fn) {
    var orig = console[fn];
    console[fn] = function() {
      forward(fn === 'log' ? 'info' : fn, arguments);
      if (orig) orig.apply(console, arguments);
    };
  });
  window.addEventListener('error', function(e) {
    forward('error', [e.message + ' (' + (e.filename || 'inline') + ':' + e.lineno + ')']);
  });
})();
''';

  static const _demoInteractivePreviewHtml = '''
<!DOCTYPE html>
<html lang="en">
<head>
  <meta charset="UTF-8" />
  <meta name="viewport" content="width=device-width, initial-scale=1.0" />
  <title>Apsara Live Preview</title>
  <style>
    :root {
      --bg: #FAF9F5; --card: #FFFFFF; --ink: #141413; --muted: #6B6A63;
      --border: #E6E3D8; --accent: #C96442;
    }
    * { box-sizing: border-box; margin: 0; padding: 0; }
    body {
      font-family: -apple-system, BlinkMacSystemFont, "Inter", sans-serif;
      background: var(--bg); color: var(--ink); padding: 28px; line-height: 1.5;
    }
    .shell {
      max-width: 640px; margin: 0 auto; background: var(--card);
      border: 1px solid var(--border); border-radius: 18px; padding: 26px;
      box-shadow: 0 6px 24px rgba(0,0,0,0.04);
    }
    .pill {
      display: inline-flex; align-items: center; gap: 6px; font-size: 12px;
      background: #F3F1E9; padding: 4px 10px; border-radius: 999px; color: var(--muted);
    }
    .dot { width: 7px; height: 7px; border-radius: 50%; background: #2A7E52; }
    h1 { font-family: Georgia, serif; font-weight: 500; font-size: 26px; margin: 14px 0 8px; }
    p { color: var(--muted); font-size: 14px; margin-bottom: 18px; }
    .stats { display: grid; grid-template-columns: repeat(3, 1fr); gap: 10px; margin-bottom: 18px; }
    .stat { background: var(--bg); border: 1px solid var(--border); border-radius: 12px; padding: 12px; }
    .stat b { display: block; font-size: 20px; font-family: Georgia, serif; }
    .stat span { font-size: 11.5px; color: var(--muted); }
    .actions { display: flex; flex-wrap: wrap; gap: 8px; }
    button {
      cursor: pointer; border-radius: 10px; padding: 9px 14px; font-size: 13px;
      font-weight: 500; border: 1px solid var(--border); background: var(--card); color: var(--ink);
      transition: transform 0.1s ease, background 0.15s ease;
    }
    button:active { transform: scale(0.97); }
    button.primary { background: var(--accent); color: #fff; border-color: var(--accent); }
    #output {
      margin-top: 16px; padding: 11px 14px; border-radius: 10px;
      background: #F5F4EE; font-family: Menlo, monospace; font-size: 12px; color: var(--muted);
    }
  </style>
</head>
<body>
  <div class="shell">
    <div class="pill"><span class="dot"></span> WKWebView Live Sandbox · Ready</div>
    <h1>Built-in Browser & Dev Server Preview</h1>
    <p>Type any URL above (e.g. <b>localhost:3000</b> or <b>https://pub.dev</b>), switch between Desktop & Mobile viewports, or test the live JS Console bridge below.</p>
    <div class="stats">
      <div class="stat"><b id="counter">0</b><span>Interactive clicks</span></div>
      <div class="stat"><b>WKWebView</b><span>Native macOS engine</span></div>
      <div class="stat"><b>JS Bridge</b><span>Console capture active</span></div>
    </div>
    <div class="actions">
      <button class="primary" onclick="increment()">Increment counter (+1)</button>
      <button onclick="logInfo()">Emit console.log()</button>
      <button onclick="triggerBug()">Simulate console.error()</button>
    </div>
    <div id="output">Ready — click a button above to test live DOM & JS Console streaming.</div>
  </div>
  <script>
    let count = 0;
    function increment() {
      count++;
      document.getElementById('counter').textContent = count;
      document.getElementById('output').textContent = 'DOM updated: counter = ' + count;
      console.log('Counter incremented to ' + count);
    }
    function logInfo() {
      console.log('[Preview] Health check passed at ' + new Date().toLocaleTimeString());
      document.getElementById('output').textContent = 'Sent console.log() to Apsara DevConsole.';
    }
    function triggerBug() {
      console.error('TypeError: Cannot read property "user" of null at CheckoutCard.tsx:88');
      document.getElementById('output').textContent = 'Emitted console.error() — check the Console drawer below!';
    }
  </script>
</body>
</html>
''';
}
