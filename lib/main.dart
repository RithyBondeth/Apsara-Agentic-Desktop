import 'dart:io';

import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:window_manager/window_manager.dart';

import 'app.dart';
import 'data/repositories/engine_repository.dart';
import 'data/repositories/settings_repository.dart';
import 'main_config.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await windowManager.ensureInitialized();
  await windowManager.waitUntilReadyToShow(
    const WindowOptions(
      title: 'Apsara Agentic',
      size: Size(1200, 800),
      minimumSize: Size(820, 560),
      center: true,
      titleBarStyle: TitleBarStyle.hidden,
    ),
    () async {
      if (Platform.isLinux) {
        await windowManager.setIcon('assets/brand/app-icon.png');
      }
      await windowManager.show();
      await windowManager.focus();
    },
  );

  final config = AppConfig.fromEnvironment();
  final settings = SettingsRepository(SharedPreferencesAsync());
  // The CLI path is re-read on every connect so Settings changes apply.
  final engine = EngineRepository.forMode(config.engineMode, executable: settings.engineExecutable);

  runApp(ApsaraApp(config: config, settings: settings, engine: engine));
}
