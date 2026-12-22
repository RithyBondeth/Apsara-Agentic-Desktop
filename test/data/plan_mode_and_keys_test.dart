import 'package:apsara_desktop/data/repositories/engine_repository.dart';
import 'package:apsara_desktop/data/repositories/settings_repository.dart';
import 'package:apsara_desktop/data/services/engine_transport.dart';
import 'package:apsara_desktop/data/services/mock_engine_transport.dart';
import 'package:apsara_desktop/domain/models/approval_request.dart';
import 'package:apsara_desktop/domain/models/platform_models.dart';
import 'package:apsara_desktop/ui/features/chat/view_models/chat_view_model.dart';
import 'package:apsara_desktop/ui/features/workspace/view_models/workspace_view_model.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:shared_preferences_platform_interface/in_memory_shared_preferences_async.dart';
import 'package:shared_preferences_platform_interface/shared_preferences_async_platform_interface.dart';

/// A CLI from before Plan mode and key management existed.
class _OldEngine implements EngineTransport {
  _OldEngine(this._inner);

  final EngineTransport _inner;

  @override
  Stream<String> get incoming => _inner.incoming.map((line) => line.replaceFirst('"modes"', '"unused"'));

  @override
  Stream<String> get logs => _inner.logs;

  @override
  void send(String line) => _inner.send(line.replaceFirst('providers/list', 'providers/missing'));

  @override
  Future<void> close() => _inner.close();
}

void main() {
  late SettingsRepository settings;

  setUp(() {
    SharedPreferencesAsyncPlatform.instance = InMemorySharedPreferencesAsync.empty();
    settings = SettingsRepository(SharedPreferencesAsync());
  });

  EngineRepository engineWith({bool old = false}) => EngineRepository(
        initialMode: EngineMode.process,
        transportFactory: (ws) async {
          final mock = MockEngineTransport(workspace: ws, tick: Duration.zero);
          return old ? _OldEngine(mock) : mock;
        },
      );

  Future<ChatViewModel> run(EngineRepository engine, AgentExecutionMode mode) async {
    await engine.connect('/tmp/project');
    final chat = ChatViewModel(engine: engine)..setExecutionMode(mode);
    engine.setApprovalHandler((_) async => ApprovalDecision.approve);
    await chat.send('fix the readme');
    for (var i = 0; i < 500 && chat.isRunning; i++) {
      await Future<void>.delayed(const Duration(milliseconds: 2));
    }
    return chat;
  }

  test('the chosen mode reaches the engine', () async {
    final plan = await run(engineWith(), AgentExecutionMode.plan);
    expect(plan.messages.last.tools.map((t) => t.name), isNot(contains('write_file')));

    final agent = await run(engineWith(), AgentExecutionMode.agent);
    expect(agent.messages.last.tools.map((t) => t.name), contains('write_file'));
  });

  test('plan turns are never sent to an engine that would ignore the mode', () async {
    final chat = await run(engineWith(old: true), AgentExecutionMode.plan);
    expect(chat.messages.last.error, contains('cannot enforce Plan mode'));
    expect(chat.messages.last.tools, isEmpty);
  });

  test('saving a key updates provider status and can be undone', () async {
    final workspaces = WorkspaceViewModel(engine: engineWith(), settings: settings);
    await workspaces.open('/tmp/project');
    final anthropic = workspaces.providers!.firstWhere((p) => p.id == 'anthropic');
    expect(anthropic.ready, isFalse);

    expect(await workspaces.saveProviderKey(anthropic, 'secret'), 'Anthropic key saved.');
    expect(workspaces.providers!.firstWhere((p) => p.id == 'anthropic').ready, isTrue);

    await workspaces.removeProviderKey(anthropic);
    expect(workspaces.providers!.firstWhere((p) => p.id == 'anthropic').ready, isFalse);
  });

  test('an older CLI reports that keys cannot be managed', () async {
    final workspaces = WorkspaceViewModel(engine: engineWith(old: true), settings: settings);
    await workspaces.open('/tmp/project');
    expect(workspaces.status, ConnectionStatus.connected);
    expect(workspaces.providers, isNull);
  });

  test('the picked model is used again after a restart', () async {
    final first = WorkspaceViewModel(engine: engineWith(), settings: settings);
    await first.open('/tmp/project');
    await first.selectModel('anthropic/claude-sonnet-5-6');

    final second = WorkspaceViewModel(engine: engineWith(), settings: settings);
    await second.open('/tmp/other');
    expect(second.model, 'anthropic/claude-sonnet-5-6');
  });
}
