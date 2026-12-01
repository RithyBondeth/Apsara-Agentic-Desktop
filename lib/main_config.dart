import 'data/repositories/engine_repository.dart';

/// Build-time configuration.
///
/// `flutter run -d macos --dart-define=APSARA_ENGINE=process` talks to the real
/// `apsara serve`; the default `mock` engine runs in-process with rich showcase data.
class AppConfig {
  const AppConfig({
    required this.engineMode,
    this.seedDemo = false,
  });

  factory AppConfig.fromEnvironment() {
    const raw = String.fromEnvironment('APSARA_ENGINE', defaultValue: 'mock');
    const demoOverride = bool.fromEnvironment('APSARA_DEMO', defaultValue: true);
    final mode = raw == 'process' ? EngineMode.process : EngineMode.mock;
    return AppConfig(
      engineMode: mode,
      seedDemo: mode == EngineMode.mock && demoOverride,
    );
  }

  final EngineMode engineMode;
  final bool seedDemo;
}
