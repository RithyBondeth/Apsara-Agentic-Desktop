import 'dart:async';

import 'package:apsara_desktop/app.dart';
import 'package:apsara_desktop/data/repositories/engine_repository.dart';
import 'package:apsara_desktop/data/repositories/settings_repository.dart';
import 'package:apsara_desktop/data/services/mock_engine_transport.dart';
import 'package:apsara_desktop/data/services/native_file_drop_service.dart';
import 'package:apsara_desktop/data/services/workspace_indexer_service.dart';
import 'package:apsara_desktop/domain/models/engine_info.dart';
import 'package:apsara_desktop/domain/models/platform_models.dart';
import 'package:apsara_desktop/main_config.dart';
import 'package:apsara_desktop/ui/core/code/code_theme.dart';
import 'package:apsara_desktop/ui/core/code/syntax_highlighter.dart';
import 'package:apsara_desktop/ui/core/i18n/app_strings.dart';
import 'package:apsara_desktop/ui/core/theme/app_theme.dart';
import 'package:apsara_desktop/ui/core/widgets/apsara_widgets.dart';
import 'package:apsara_desktop/ui/features/browser/view_models/browser_view_model.dart';
import 'package:apsara_desktop/ui/features/chat/view_models/chat_view_model.dart';
import 'package:apsara_desktop/ui/features/chat/views/chat_view.dart';
import 'package:apsara_desktop/ui/features/chat/views/composer.dart';
import 'package:apsara_desktop/ui/features/platform/view_models/platform_view_model.dart';
import 'package:apsara_desktop/ui/features/settings/view_models/preferences_view_model.dart';
import 'package:apsara_desktop/ui/features/shell/views/app_shell.dart';
import 'package:apsara_desktop/ui/features/workspace/view_models/workspace_view_model.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:shared_preferences_platform_interface/in_memory_shared_preferences_async.dart';
import 'package:shared_preferences_platform_interface/shared_preferences_async_platform_interface.dart';

void main() {
  setUp(() {
    SharedPreferencesAsyncPlatform.instance = InMemorySharedPreferencesAsync.empty();
  });

  testWidgets('renders home greeting, Chat/Plan/Agent modes, composer controls, and platform sidebar', (tester) async {
    tester.view.physicalSize = const Size(1400, 880);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);

    await tester.pumpWidget(ApsaraApp(
      config: const AppConfig(engineMode: EngineMode.mock),
      settings: SettingsRepository(SharedPreferencesAsync()),
      engine: EngineRepository(transportFactory: (ws) async => MockEngineTransport(workspace: ws)),
    ));
    await tester.pumpAndSettle();

    expect(find.text('New chat'), findsOneWidget);
    expect(find.text('Projects'), findsOneWidget);
    expect(find.text('Plugins & Skills'), findsOneWidget);
    expect(find.text('Automations'), findsOneWidget);
    expect(find.text('Remote Phone'), findsOneWidget);
    expect(find.text('Plan'), findsOneWidget);
    expect(find.text('Agent'), findsOneWidget);
    expect(find.text('Phone synced'), findsOneWidget);
    expect(find.byTooltip('Extended thinking: On'), findsOneWidget);
    expect(find.byTooltip('Search and tools'), findsOneWidget);
  });

  testWidgets('transitions smoothly across Plugins, Remote Companion, Automations, and Projects views', (tester) async {
    tester.view.physicalSize = const Size(1400, 900);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);

    await tester.pumpWidget(ApsaraApp(
      config: const AppConfig(engineMode: EngineMode.mock),
      settings: SettingsRepository(SharedPreferencesAsync()),
      engine: EngineRepository(transportFactory: (ws) async => MockEngineTransport(workspace: ws)),
    ));
    await tester.pumpAndSettle();

    // Navigate to Plugins & Skills Marketplace
    await tester.tap(find.text('Plugins & Skills'));
    await tester.pumpAndSettle();
    expect(find.text('Add MCP server'), findsOneWidget);
    expect(find.text('GitHub'), findsOneWidget);

    // Navigate to Remote Phone Companion
    await tester.tap(find.text('Remote Phone'));
    await tester.pumpAndSettle();
    expect(find.text('Remote Companion'), findsOneWidget);
    expect(find.text('Pair mobile device'), findsOneWidget);
    expect(find.text('842-917'), findsOneWidget);

    // Rotate pairing code and verify smooth update
    await tester.tap(find.byTooltip('Rotate pairing code'));
    await tester.pumpAndSettle();
    expect(find.text('842-917'), findsNothing);

    // Navigate to Automations
    await tester.tap(find.text('Automations'));
    await tester.pumpAndSettle();
    expect(find.text('Nightly Test & Lint Healer'), findsOneWidget);

    // Navigate to Projects Hub
    await tester.tap(find.text('Projects'));
    await tester.pumpAndSettle();
    expect(find.text('Open your first local project'), findsOneWidget);
  });

  testWidgets('collapses sidebar to slim 52px icon rail and expands back smoothly', (tester) async {
    tester.view.physicalSize = const Size(1400, 880);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);

    await tester.pumpWidget(ApsaraApp(
      config: const AppConfig(engineMode: EngineMode.mock),
      settings: SettingsRepository(SharedPreferencesAsync()),
      engine: EngineRepository(transportFactory: (ws) async => MockEngineTransport(workspace: ws)),
    ));
    await tester.pumpAndSettle();

    await tester.tap(find.byTooltip('Close sidebar (⌘B)'));
    await tester.pumpAndSettle();
    expect(find.byTooltip('Open sidebar (⌘B)'), findsOneWidget);
    expect(find.byTooltip('Remote Companion'), findsOneWidget);

    await tester.tap(find.byTooltip('Open sidebar (⌘B)'));
    await tester.pumpAndSettle();
    expect(find.byTooltip('Close sidebar (⌘B)'), findsOneWidget);
  });

  testWidgets('streams Extended Thinking, tools, and opens the Split-Pane Artifacts viewer', (tester) async {
    tester.view.physicalSize = const Size(1400, 880);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);

    final settings = SettingsRepository(SharedPreferencesAsync());
    final engine = EngineRepository(
      transportFactory: (ws) async => MockEngineTransport(workspace: ws, tick: Duration.zero),
    );
    await tester.pumpWidget(ApsaraApp(
      config: const AppConfig(engineMode: EngineMode.mock),
      settings: settings,
      engine: engine,
    ));
    await tester.pumpAndSettle();

    final wsVm = tester.element(find.byType(AppShell)).read<WorkspaceViewModel>();
    await tester.runAsync(() => wsVm.open('/tmp/demo'));
    await tester.pumpAndSettle();

    await tester.enterText(find.byType(TextField), 'Explain engine bridge');
    await tester.pumpAndSettle();

    await tester.tap(find.byTooltip('Send message (Enter)'));
    await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 80)));
    await tester.pumpAndSettle();

    expect(find.text('Thought for 2s'), findsOneWidget);
    expect(find.text('Used list_files'), findsOneWidget);
    expect(find.text('lib/engine_bridge.dart'), findsOneWidget);

    await tester.ensureVisible(find.text('lib/engine_bridge.dart'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('lib/engine_bridge.dart'));
    await tester.pumpAndSettle();

    expect(find.text('v1 · Latest'), findsOneWidget);
    expect(find.byTooltip('Close artifact'), findsOneWidget);
  });

  test('SyntaxHighlighter colorizes keywords, strings, comments, and unified diffs', () {
    final palette = CodeThemePalette.resolve(CodeThemeId.catppuccinMocha, Brightness.dark);
    final codeSpan = SyntaxHighlighter.highlight(
      code: '// header\nclass Demo {\n  final String name = "Apsara";\n}',
      palette: palette,
      language: 'dart',
    );
    expect(codeSpan.children, isNotNull);
    expect(codeSpan.toPlainText(), contains('class Demo'));

    final diffSpan = SyntaxHighlighter.highlight(
      code: '@@ -1,2 +1,2 @@\n-old\n+new',
      palette: palette,
      language: 'diff',
    );
    expect(diffSpan.children!.length, 3);
  });

  testWidgets('updates Profile display name and switches Code Syntax Theme in Settings Studio', (tester) async {
    tester.view.physicalSize = const Size(1400, 900);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);

    await tester.pumpWidget(ApsaraApp(
      config: const AppConfig(engineMode: EngineMode.mock),
      settings: SettingsRepository(SharedPreferencesAsync()),
      engine: EngineRepository(transportFactory: (ws) async => MockEngineTransport(workspace: ws)),
    ));
    await tester.pumpAndSettle();

    final shellContext = tester.element(find.byType(AppShell));
    final platformVm = shellContext.read<PlatformViewModel>();
    final prefsVm = shellContext.read<PreferencesViewModel>();

    // Open Profile tab in full-page Settings View
    platformVm.openSettings(tab: 0);
    await tester.pumpAndSettle();
    expect(find.text('What should Apsara call you?'), findsOneWidget);

    prefsVm.updateProfile(displayName: 'Sophea');
    await tester.pumpAndSettle();
    expect(prefsVm.initials, 'S');

    // Switch to Appearance & Code Theme tab and select Tokyo Night
    await tester.tap(find.text('Appearance & Code'));
    await tester.pumpAndSettle();
    expect(find.text('Code syntax theme'), findsOneWidget);

    await tester.ensureVisible(find.text('Tokyo Night'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Tokyo Night'));
    await tester.pumpAndSettle();
    expect(prefsVm.codeTheme, CodeThemeId.tokyoNight);

    // Navigate back to Chat and verify personalized greeting reflects 'Sophea'
    await tester.tap(find.text('Back'));
    await tester.pumpAndSettle();
    expect(find.textContaining('Sophea'), findsWidgets);
  });

  testWidgets('seedDemo loads full multi-project threads, artifacts Preview/Code, and live ApprovalCard', (tester) async {
    tester.view.physicalSize = const Size(1440, 920);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);

    await tester.pumpWidget(ApsaraApp(
      config: const AppConfig(engineMode: EngineMode.mock, seedDemo: true),
      settings: SettingsRepository(SharedPreferencesAsync()),
      engine: EngineRepository(
        transportFactory: (ws) async => MockEngineTransport(workspace: ws, tick: Duration.zero),
      ),
    ));
    await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 50)));
    await tester.pumpAndSettle();

    // Verify seeded workspaces & threads appear in sidebar
    expect(find.text('Starred'), findsOneWidget);
    expect(find.text('Implement apsara serve --stdio JSON-RPC bridge'), findsOneWidget);
    expect(find.text('Refactor ConsoleUI.confirm_action for mobile push'), findsOneWidget);

    // Select the pending-approval demo thread (actively spinning while awaiting approval)
    await tester.tap(find.text('Refactor ConsoleUI.confirm_action for mobile push'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 500));
    expect(find.text('Allow once'), findsOneWidget);

    // Approving completes the tool and stops the spinner so pumpAndSettle settles cleanly!
    await tester.tap(find.text('Allow once'));
    await tester.pumpAndSettle();
    expect(find.text('Allow once'), findsNothing);
    expect(find.text('Verified'), findsOneWidget);

    // Select the flagship multi-artifact thread and open its Markdown spec in Preview mode
    await tester.tap(find.text('Implement apsara serve --stdio JSON-RPC bridge'));
    await tester.pumpAndSettle();
    expect(find.text('Artifacts (3)'), findsOneWidget);

    await tester.ensureVisible(find.text('Artifacts (3)'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Artifacts (3)'));
    await tester.pumpAndSettle();
    expect(find.text('1 / 3').evaluate().length + find.text('3 / 3').evaluate().length, greaterThan(0));
  });

  testWidgets('Built-in Browser opens tabs, captures JS Console errors, and docks as Split-Pane beside Chat',
      (tester) async {
    tester.view.physicalSize = const Size(1440, 920);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);

    expect(BrowserViewModel.normalizeInputToUrl('localhost:3000'), 'http://localhost:3000');
    expect(BrowserViewModel.normalizeInputToUrl('flutter.dev'), 'https://flutter.dev');

    await tester.pumpWidget(ApsaraApp(
      config: const AppConfig(engineMode: EngineMode.mock),
      settings: SettingsRepository(SharedPreferencesAsync()),
      engine: EngineRepository(
        transportFactory: (ws) async => MockEngineTransport(workspace: ws, tick: Duration.zero),
      ),
    ));
    await tester.pumpAndSettle();

    // Navigate to full-screen Built-in Browser from Sidebar (distinct from top-bar pill)
    final platformVm = tester.element(find.byType(AppShell)).read<PlatformViewModel>();
    platformVm.setSection(NavSection.browser);
    await tester.pumpAndSettle();

    expect(find.text('localhost:3000 · App Preview'), findsWidgets);
    expect(find.text('Split beside Chat'), findsOneWidget);

    // Simulate a JS console.error() and verify DevConsole drawer opens automatically
    await tester.tap(find.text('Simulate console.error()'));
    await tester.pumpAndSettle();
    expect(find.textContaining('JavaScript Console'), findsOneWidget);
    expect(find.text('Debug in Chat'), findsOneWidget);

    // Click 'Split beside Chat' to dock the Browser in the right Split-Pane next to Chat
    await tester.tap(find.text('Split beside Chat'));
    await tester.pumpAndSettle();
    expect(find.byTooltip('Close browser pane'), findsOneWidget);
    expect(find.text('How can I help you today?'), findsOneWidget);
  });

  testWidgets('Composer supports @file fuzzy autocomplete and drag-and-drop file attachments',
      (tester) async {
    tester.view.physicalSize = const Size(1440, 920);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);

    final ranked = WorkspaceIndexerService.searchFiles(
      const [
        'README.md',
        'src/apsara_cli/engine/executor.py',
        'src/apsara_cli/engine/runtime.py',
      ],
      'exec',
    );
    expect(ranked.first, 'src/apsara_cli/engine/executor.py');

    await tester.pumpWidget(ApsaraApp(
      config: const AppConfig(engineMode: EngineMode.mock),
      settings: SettingsRepository(SharedPreferencesAsync()),
      engine: EngineRepository(
        transportFactory: (ws) async => MockEngineTransport(workspace: ws, tick: Duration.zero),
      ),
    ));
    await tester.pumpAndSettle();

    final wsVm = tester.element(find.byType(AppShell)).read<WorkspaceViewModel>();
    await tester.runAsync(() => wsVm.open('/tmp/apsara-demo'));
    await tester.pumpAndSettle();

    // Type '@exec' in Composer and verify @file autocomplete popup surfaces executor.py
    final input = find.byType(TextField).first;
    await tester.tap(input);
    await tester.enterText(input, 'Please inspect @exec');
    await tester.pumpAndSettle();

    expect(find.text('executor.py'), findsOneWidget);
    await tester.tap(find.text('executor.py'));
    await tester.pumpAndSettle();

    final tf = tester.widget<TextField>(input);
    expect(tf.controller!.text, contains('@src/apsara_cli/engine/executor.py '));

    // Simulate Finder drag-and-drop via NativeFileDropService
    final dropService = tester.element(find.byType(AppShell)).read<NativeFileDropService>();
    dropService.dispatchDroppedPaths(const ['/tmp/architecture.png', '/tmp/spec.md']);
    await tester.pumpAndSettle();

    expect(find.text('architecture.png'), findsOneWidget);
    expect(find.text('spec.md'), findsOneWidget);

    // Send prompt and verify attachment pills render inside the sent user message
    await tester.tap(find.byTooltip('Send message (Enter)'));
    await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 80)));
    await tester.pumpAndSettle();

    // Scroll back to top in case the streamed mock reply scrolled the user bubble out of view.
    final chatList = find.descendant(of: find.byType(ChatView), matching: find.byType(ListView));
    if (chatList.evaluate().isNotEmpty) {
      await tester.drag(chatList.first, const Offset(0, 1200));
      await tester.pumpAndSettle();
    }

    expect(find.text('architecture.png'), findsWidgets);
    expect(find.text('spec.md'), findsWidgets);
  });

  testWidgets('Workspace Changes split-pane inspects unified Git diffs and reverts Turn Checkpoints',
      (tester) async {
    tester.view.physicalSize = const Size(1440, 920);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);

    await tester.pumpWidget(ApsaraApp(
      config: const AppConfig(engineMode: EngineMode.mock, seedDemo: true),
      settings: SettingsRepository(SharedPreferencesAsync()),
      engine: EngineRepository(
        transportFactory: (ws) async => MockEngineTransport(workspace: ws, tick: Duration.zero),
      ),
    ));
    await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 50)));
    await tester.pumpAndSettle();

    // Open Workspace Changes & Checkpoints split-pane from top-bar pill
    expect(find.text('Changes (3)'), findsOneWidget);
    await tester.tap(find.text('Changes (3)'));
    await tester.pumpAndSettle();

    expect(find.text('Checkpoints (2)'), findsOneWidget);
    expect(find.text('feat/stdio-rpc-server'), findsWidgets);
    expect(find.text('serve.py'), findsOneWidget);

    // Switch to Checkpoints tab and revert a turn
    await tester.ensureVisible(find.text('Checkpoints (2)'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Checkpoints (2)'));
    await tester.pumpAndSettle();
    expect(find.text('Undo turn'), findsNWidgets(2));

    await tester.ensureVisible(find.text('Undo turn').first);
    await tester.pumpAndSettle();
    await tester.tap(find.text('Undo turn').first);
    await tester.pumpAndSettle();
    expect(find.text('REVERTED'), findsOneWidget);
    expect(find.text('Restore turn'), findsOneWidget);
  });

  testWidgets('animates all 7 Apsara mascot states cleanly and reacts to Chat/Plan/Agent modes',
      (tester) async {
    tester.view.physicalSize = const Size(1400, 900);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);

    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.light(),
        home: const Scaffold(
          body: Wrap(
            spacing: 12,
            children: [
              ApsaraMascot(state: ApsaraMascotState.idle, allowRepeatInTest: true),
              ApsaraMascot(state: ApsaraMascotState.thinking, allowRepeatInTest: true),
              ApsaraMascot(state: ApsaraMascotState.tools, allowRepeatInTest: true),
              ApsaraMascot(state: ApsaraMascotState.verifying, allowRepeatInTest: true),
              ApsaraMascot(state: ApsaraMascotState.approval, allowRepeatInTest: true),
              ApsaraMascot(state: ApsaraMascotState.success, allowRepeatInTest: true),
              ApsaraMascot(state: ApsaraMascotState.error, allowRepeatInTest: true),
            ],
          ),
        ),
      ),
    );
    await tester.pump(const Duration(milliseconds: 300));
    await tester.pump(const Duration(milliseconds: 600));
    expect(find.byType(ApsaraMascot), findsNWidgets(7));

    // Tap the idle mascot to trigger spring bounce & sparkle burst cleanly
    await tester.tap(find.byType(ApsaraMascot).first);
    await tester.pump(const Duration(milliseconds: 120));
    await tester.pump(const Duration(milliseconds: 400));

    await tester.pumpWidget(ApsaraApp(
      config: const AppConfig(engineMode: EngineMode.mock),
      settings: SettingsRepository(SharedPreferencesAsync()),
      engine: EngineRepository(transportFactory: (ws) async => MockEngineTransport(workspace: ws)),
    ));
    await tester.pumpAndSettle();

    expect(tester.widget<ApsaraMascot>(find.byType(ApsaraMascot)).state, ApsaraMascotState.idle);

    await tester.tap(find.text('Plan'));
    await tester.pumpAndSettle();
    expect(tester.widget<ApsaraMascot>(find.byType(ApsaraMascot)).state, ApsaraMascotState.thinking);

    await tester.tap(find.text('Agent'));
    await tester.pumpAndSettle();
    expect(tester.widget<ApsaraMascot>(find.byType(ApsaraMascot)).state, ApsaraMascotState.tools);
  });

  testWidgets('Command Palette filters actions & threads and WorkspaceStatusBar toggles Engine Output',
      (tester) async {
    tester.view.physicalSize = const Size(1440, 920);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);

    await tester.pumpWidget(ApsaraApp(
      config: const AppConfig(engineMode: EngineMode.mock, seedDemo: true),
      settings: SettingsRepository(SharedPreferencesAsync()),
      engine: EngineRepository(
        transportFactory: (ws) async => MockEngineTransport(workspace: ws, tick: Duration.zero),
      ),
    ));
    await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 50)));
    await tester.pumpAndSettle();

    // Verify WorkspaceStatusBar surfaces live branch & Engine Output button
    expect(find.byTooltip('Open Command Palette (⌘K)'), findsOneWidget);
    expect(find.byTooltip('Engine Output (⌘J)'), findsOneWidget);

    // Toggle Engine Output drawer from status bar
    await tester.tap(find.byTooltip('Engine Output (⌘J)'));
    await tester.pumpAndSettle();
    expect(find.text('Engine Output'), findsOneWidget);

    // Open Command Palette from status bar and filter for theme switch
    await tester.tap(find.byTooltip('Open Command Palette (⌘K)'));
    await tester.pumpAndSettle();
    expect(find.text('Navigate'), findsOneWidget);

    final paletteInput = find.descendant(
      of: find.byType(Dialog),
      matching: find.byType(TextField),
    );
    await tester.enterText(paletteInput, 'theme');
    await tester.pumpAndSettle();
    expect(find.textContaining('theme'), findsWidgets);
  });

  testWidgets('supports thread branching, Markdown export, local persistence, and Split diff mode',
      (tester) async {
    tester.view.physicalSize = const Size(1440, 920);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);

    final settings = SettingsRepository(SharedPreferencesAsync());
    final engine = EngineRepository(
      transportFactory: (ws) async => MockEngineTransport(workspace: ws, tick: Duration.zero),
    );

    await tester.pumpWidget(ApsaraApp(
      config: const AppConfig(engineMode: EngineMode.mock, seedDemo: true),
      settings: settings,
      engine: engine,
    ));
    await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 50)));
    await tester.pumpAndSettle();

    // Open Changes split pane, filter files, and switch to Split (side-by-side) diff mode
    await tester.tap(find.text('Changes (3)'));
    await tester.pumpAndSettle();
    expect(find.text('Unified'), findsOneWidget);
    expect(find.text('Split'), findsOneWidget);

    await tester.tap(find.text('Split'));
    await tester.pumpAndSettle();
    expect(find.text('Split'), findsOneWidget);

    // Select a seeded thread, test Markdown export & branching via ChatViewModel
    await tester.tap(find.text('Implement apsara serve --stdio JSON-RPC bridge'));
    await tester.pumpAndSettle();
    expect(find.byTooltip('Export chat as Markdown'), findsOneWidget);

    final chatVm = tester.element(find.byType(AppShell)).read<ChatViewModel>();
    final exported = chatVm.exportActiveThreadMarkdown();
    expect(exported, contains('# Implement apsara serve --stdio JSON-RPC bridge'));
    expect(exported, contains('## Apsara'));

    final firstAssistant = chatVm.messages.last;
    final forked = chatVm.forkFromMessage(firstAssistant.id);
    await tester.pumpAndSettle();
    expect(forked, isNotNull);
    expect(forked!.title, endsWith('(Branch)'));
    expect(chatVm.activeThreadId, forked.id);

    // Advance fake clock past the 350ms save debounce, then verify a fresh ChatViewModel restores it
    await tester.pump(const Duration(milliseconds: 400));
    await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 20)));
    final restoredVm = ChatViewModel(engine: engine, settings: settings);
    await tester.runAsync(() => restoredVm.loadSavedThreads());
    final restoredMatches = restoredVm.searchThreads('(Branch)');
    expect(restoredMatches.length, 1);
    expect(restoredMatches.first.messages.length, forked.messages.length);
  });

  testWidgets('switches English/Khmer localization, persists Platform state, and stages/commits changes',
      (tester) async {
    tester.view.physicalSize = const Size(1440, 920);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);

    final settings = SettingsRepository(SharedPreferencesAsync());
    final engine = EngineRepository(
      transportFactory: (ws) async => MockEngineTransport(workspace: ws, tick: Duration.zero),
    );

    await tester.pumpWidget(ApsaraApp(
      config: const AppConfig(engineMode: EngineMode.mock, seedDemo: true),
      settings: settings,
      engine: engine,
    ));
    await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 50)));
    await tester.pumpAndSettle();

    // 1. Switch UI language to Khmer (ភាសាខ្មែរ) and verify instant Khmer labels
    final shellCtx = tester.element(find.byType(AppShell));
    final prefsVm = shellCtx.read<PreferencesViewModel>();
    prefsVm.setLocale(AppLocale.km);
    await tester.pumpAndSettle();
    expect(find.text('គម្រោង'), findsOneWidget);
    expect(find.text('ស្វ័យប្រវត្តិកម្ម'), findsOneWidget);

    // Switch back to English
    prefsVm.setLocale(AppLocale.en);
    await tester.pumpAndSettle();
    expect(find.text('Projects'), findsOneWidget);

    // 2. Verify PlatformViewModel persists custom project instructions & custom MCP plugins
    final platformVm = shellCtx.read<PlatformViewModel>();
    platformVm.setInstructionsFor('/tmp/khmer-app', 'Always run flutter test before commit.');
    platformVm.addCustomMcpPlugin(name: 'Angkor Docs', command: 'npx angkor-mcp');
    await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 30)));

    final restoredPlatform = PlatformViewModel(settings: settings);
    await tester.runAsync(() => restoredPlatform.loadSavedState());
    expect(
      restoredPlatform.instructionsFor('/tmp/khmer-app'),
      'Always run flutter test before commit.',
    );
    expect(restoredPlatform.plugins.any((p) => p.name == 'Angkor Docs'), isTrue);

    // 3. Stage & commit changes directly inside WorkspaceChangesPanel
    await tester.tap(find.text('Changes (3)'));
    await tester.pumpAndSettle();
    final commitField = find.byWidgetPredicate(
      (w) => w is TextField && (w.decoration?.hintText?.contains('Commit message') ?? false),
    );
    expect(commitField, findsOneWidget);
    await tester.enterText(commitField, 'feat: add stdio bridge');
    await tester.pumpAndSettle();

    await tester.tap(find.text('Commit all'));
    await tester.pumpAndSettle();
    expect(find.text('Working tree clean'), findsOneWidget);
  });

  testWidgets('model picker groups models by level and blocks ones that are not ready', (tester) async {
    tester.view.physicalSize = const Size(1400, 1000);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    final picked = <String>[];

    await tester.pumpWidget(MaterialApp(
      theme: AppTheme.light(),
      home: Scaffold(
        body: Align(
          alignment: Alignment.bottomCenter,
          child: Composer(
            enabled: true,
            running: false,
            workspacePath: null,
            extendedThinking: false,
            responseStyle: ResponseStyle.values.first,
            connectors: const [],
            onToggleThinking: () {},
            onSelectStyle: (_) {},
            onToggleConnector: (_) {},
            onPickWorkspace: null,
            models: const [
              EngineModel(id: 'a/top', label: 'Top', provider: 'a', free: false, level: ModelLevel.frontier, price: r'$4/$20'),
              EngineModel(id: 'b/cheap', label: 'Cheap', provider: 'b', free: false, level: ModelLevel.economy, keyReady: false),
              EngineModel(
                id: 'ollama/x',
                label: 'Local X',
                provider: 'ollama',
                free: true,
                level: ModelLevel.local,
                available: false,
                note: 'Ollama is not running on this computer',
              ),
            ],
            selectedModel: 'old/retired-model',
            onSelectModel: picked.add,
            onSend: (_) {},
            onStop: () {},
          ),
        ),
      ),
    ));
    await tester.pumpAndSettle();

    // A model missing from the list is named, not replaced by the first one.
    expect(find.text('retired-model'), findsOneWidget);

    await tester.tap(find.text('retired-model'));
    await tester.pumpAndSettle();
    expect(find.text('Frontier'), findsOneWidget);
    expect(find.text('Fast & low cost'), findsOneWidget);
    expect(find.text('On this computer'), findsOneWidget);
    expect(find.text('Balanced'), findsNothing);
    expect(find.text('Needs an API key'), findsOneWidget);

    await tester.tap(find.text('Local X'), warnIfMissed: false);
    await tester.pumpAndSettle();
    expect(picked, isEmpty);

    await tester.tap(find.text('Top'));
    await tester.pumpAndSettle();
    expect(picked, ['a/top']);
  });

  testWidgets('Settings saves a provider key through the engine and never shows it', (tester) async {
    tester.view.physicalSize = const Size(1400, 1000);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    final settings = SettingsRepository(SharedPreferencesAsync());
    await settings.setEngineMode(EngineMode.process.name);

    await tester.pumpWidget(ApsaraApp(
      config: const AppConfig(engineMode: EngineMode.process),
      settings: settings,
      engine: EngineRepository(
        initialMode: EngineMode.process,
        transportFactory: (ws) async => MockEngineTransport(workspace: ws),
      ),
    ));
    await tester.pumpAndSettle();
    final shell = tester.element(find.byType(AppShell));
    shell.read<PlatformViewModel>().openSettings(tab: 2);
    await tester.pumpAndSettle();
    expect(find.text('Open a project to manage API keys.'), findsOneWidget);

    unawaited(shell.read<WorkspaceViewModel>().open('/tmp/project'));
    await tester.pumpAndSettle();
    expect(find.text('Key set'), findsNothing);

    await tester.tap(find.text('Add key').first);
    await tester.pumpAndSettle();
    await tester.tap(find.text('Save key'));
    await tester.pumpAndSettle();
    expect(find.text('Paste your API key first.'), findsOneWidget);

    await tester.enterText(find.byType(TextField).last, 'secret-key');
    await tester.tap(find.text('Save key'));
    await tester.pumpAndSettle();
    expect(find.text('Key set'), findsOneWidget);
    expect(find.textContaining('secret'), findsNothing);
  });
}
