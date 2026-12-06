import 'dart:async';
import 'dart:convert';
import 'dart:io';

/// A line-oriented duplex channel to an engine.
abstract class EngineTransport {
  Stream<String> get incoming;
  Stream<String> get logs;
  void send(String line);
  Future<void> close();
}

/// Launches `apsara serve --stdio` for a workspace and speaks over its stdio.
class ProcessEngineTransport implements EngineTransport {
  ProcessEngineTransport._(this._process)
      : incoming = _process.stdout
            .transform(utf8.decoder)
            .transform(const LineSplitter())
            .asBroadcastStream(),
        logs = _process.stderr
            .transform(utf8.decoder)
            .transform(const LineSplitter())
            .asBroadcastStream();

  final Process _process;

  @override
  final Stream<String> incoming;

  @override
  final Stream<String> logs;

  Future<int> get exitCode => _process.exitCode;

  static Future<ProcessEngineTransport> start({
    required String executable,
    required String workspace,
  }) async {
    final process = await Process.start(
      executable,
      ['serve', '--stdio', '--workspace', workspace],
      workingDirectory: workspace,
      environment: {'PYTHONUNBUFFERED': '1', 'APSARA_CLIENT': 'desktop'},
    );
    return ProcessEngineTransport._(process);
  }

  @override
  void send(String line) => _process.stdin.writeln(line);

  @override
  Future<void> close() async {
    await _process.stdin.close();
    try {
      await _process.exitCode.timeout(const Duration(seconds: 3));
    } on TimeoutException {
      _process.kill();
    }
  }
}

/// Resolves the `apsara` executable: explicit setting, then common locations,
/// then PATH. GUI apps on macOS do not inherit the shell PATH, so pipx and
/// Homebrew locations are checked explicitly.
Future<String?> resolveEngineExecutable({String? configured}) async {
  if (configured != null && configured.isNotEmpty) {
    return File(configured).existsSync() ? configured : null;
  }
  final home = Platform.environment['HOME'] ?? '';
  final cwd = Directory.current.path;
  final candidates = <String>[
    '$home/.local/bin/apsara',
    '/opt/homebrew/bin/apsara',
    '/usr/local/bin/apsara',
    '$cwd/../Apsara-Agentic-Cli/.venv/bin/apsara',
    '$home/Projects/Apsara Agentic/Apsara-Agentic-Cli/.venv/bin/apsara',
  ];
  for (final path in candidates) {
    if (File(path).existsSync()) return path;
  }
  try {
    final which = await Process.run(Platform.isWindows ? 'where' : 'which', ['apsara']);
    final out = (which.stdout as String).trim();
    if (which.exitCode == 0 && out.isNotEmpty) return out.split('\n').first.trim();
  } on ProcessException {
    // Fall through.
  }
  return null;
}
