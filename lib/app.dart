import 'dart:async';

import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import 'data/repositories/engine_repository.dart';
import 'data/repositories/settings_repository.dart';
import 'data/services/demo_seed_data.dart';
import 'data/services/native_file_drop_service.dart';
import 'main_config.dart';
import 'ui/core/theme/app_theme.dart';
import 'ui/features/browser/view_models/browser_view_model.dart';
import 'ui/features/changes/view_models/workspace_changes_view_model.dart';
import 'ui/features/chat/view_models/chat_view_model.dart';
import 'ui/features/platform/view_models/platform_view_model.dart';
import 'ui/features/settings/view_models/preferences_view_model.dart';
import 'ui/features/shell/views/app_shell.dart';
import 'ui/features/workspace/view_models/workspace_view_model.dart';

class ApsaraApp extends StatelessWidget {
  const ApsaraApp({
    super.key,
    required this.config,
    required this.settings,
    required this.engine,
  });

  final AppConfig config;
  final SettingsRepository settings;
  final EngineRepository engine;

  @override
  Widget build(BuildContext context) {
    final seed = config.seedDemo;
    return MultiProvider(
      providers: [
        Provider.value(value: config),
        Provider.value(value: settings),
        Provider.value(value: engine),
        ChangeNotifierProvider(create: (_) => NativeFileDropService()),
        ChangeNotifierProvider(
          create: (_) {
            final prefs = PreferencesViewModel(settings: settings);
            unawaited(
              prefs
                  .load(
                    defaultPersonalPrefs: seed ? DemoSeedData.defaultPersonalPreferences : null,
                    initialEngineMode: config.engineMode,
                  )
                  .then((_) => engine.setMode(prefs.engineMode)),
            );
            return prefs;
          },
        ),
        ChangeNotifierProvider(create: (_) => BrowserViewModel()),
        ChangeNotifierProvider(
          create: (_) => WorkspaceChangesViewModel(
            demoFallback: config.engineMode == EngineMode.mock,
            engine: engine,
          )..refresh(seed ? DemoSeedData.cliWorkspace : null),
        ),
        ChangeNotifierProvider(
          create: (_) {
            final vm = PlatformViewModel(settings: settings);
            if (seed) vm.seedProjectInstructions(DemoSeedData.projectInstructions);
            unawaited(vm.loadSavedState());
            return vm;
          },
        ),
        ChangeNotifierProvider(
          create: (_) => WorkspaceViewModel(engine: engine, settings: settings)
            ..load(
              demoSeedPaths: seed ? DemoSeedData.demoWorkspaces : null,
              autoOpenPath: seed ? DemoSeedData.cliWorkspace : null,
            ),
        ),
        ChangeNotifierProvider(
          create: (_) {
            final vm = ChatViewModel(engine: engine, settings: settings);
            if (seed) {
              vm.seedDemoData(
                threadsByWorkspace: DemoSeedData.buildWorkspaceThreads(),
                initialWorkspace: DemoSeedData.cliWorkspace,
                approvalThreadId: 'demo-cli-approval',
                demoApproval: DemoSeedData.demoPendingApproval(),
              );
            }
            unawaited(vm.loadSavedThreads());
            return vm;
          },
        ),
      ],
      child: Consumer<PreferencesViewModel>(
        builder: (context, prefs, _) {
          AppTheme.activeFontStyle = prefs.fontStyle;
          return MaterialApp(
            title: 'Apsara Agentic',
            debugShowCheckedModeBanner: false,
            theme: AppTheme.light(),
            darkTheme: AppTheme.dark(),
            themeMode: prefs.themeMode,
            builder: (context, child) {
              final media = MediaQuery.of(context);
              return MediaQuery(
                data: media.copyWith(textScaler: TextScaler.linear(prefs.uiScale)),
                child: child ?? const SizedBox.shrink(),
              );
            },
            home: const AppShell(),
          );
        },
      ),
    );
  }
}
