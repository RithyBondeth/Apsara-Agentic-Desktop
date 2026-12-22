import 'dart:convert';

import 'package:apsara_desktop/data/repositories/engine_repository.dart';
import 'package:apsara_desktop/data/repositories/settings_repository.dart';
import 'package:apsara_desktop/data/services/mock_engine_transport.dart';
import 'package:apsara_desktop/domain/models/chat_message.dart';
import 'package:apsara_desktop/ui/features/chat/view_models/chat_view_model.dart';
import 'package:apsara_desktop/ui/features/workspace/view_models/workspace_view_model.dart';
import 'package:apsara_desktop/ui/features/workspace/views/workspace_sidebar.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:shared_preferences_platform_interface/in_memory_shared_preferences_async.dart';
import 'package:shared_preferences_platform_interface/shared_preferences_async_platform_interface.dart';

class _RecordingEngine extends MockEngineTransport {
  _RecordingEngine(this.starts, {super.workspace}) : super(tick: Duration.zero);

  final List<Map<String, Object?>> starts;

  @override
  void send(String line) {
    final message = jsonDecode(line) as Map<String, Object?>;
    if (message['method'] == 'turn/start') {
      starts.add({...message['params']! as Map<String, Object?>, 'workspace': workspace});
    }
    super.send(line);
  }
}

void main() {
  late List<Map<String, Object?>> starts;
  late EngineRepository engine;
  late SettingsRepository settings;
  late ChatViewModel chat;

  Future<void> send(String text) async {
    await chat.send(text);
    while (chat.isRunning) {
      await Future<void>.delayed(const Duration(milliseconds: 2));
    }
  }

  Future<void> idle(Future<void> action) async {
    await action;
    while (chat.isRunning) {
      await Future<void>.delayed(const Duration(milliseconds: 2));
    }
  }

  List<String>? history(int i) => (starts[i]['history'] as List<Object?>?)
      ?.map((m) => (m! as Map<String, Object?>)['content']! as String)
      .toList();

  Map<String, Object?> thread(String id, List<(String, String, String)> messages) => {
        'id': id,
        'title': id,
        'updatedAt': '2026-01-01T00:00:00',
        'messages': [
          for (final (mid, role, text) in messages)
            {'id': mid, 'role': role, 'text': text, if (role == 'assistant') 'outcome': 'completed'},
        ],
      };

  setUp(() async {
    SharedPreferencesAsyncPlatform.instance = InMemorySharedPreferencesAsync.empty();
    settings = SettingsRepository(SharedPreferencesAsync());
    starts = [];
    engine = EngineRepository(transportFactory: (ws) async => _RecordingEngine(starts, workspace: ws));
    // m0/m1 appear twice, as versions that reused ids after a restart saved them.
    await settings.setSavedThreadsJson(jsonEncode({
      '/a': [
        thread('ta', [
          ('m0', 'user', 'first'),
          ('m1', 'assistant', 'one'),
          ('m0', 'user', 'second'),
          ('m1', 'assistant', 'two'),
        ]),
      ],
      '/b': [
        thread('tb', [('m0', 'user', 'other'), ('m1', 'assistant', 'three')]),
      ],
    }));
    chat = ChatViewModel(engine: engine, settings: settings);
    await chat.loadSavedThreads();
    chat.switchWorkspace('/a');
    await engine.connect('/a');
  });
  tearDown(() async {
    chat.dispose();
    await engine.dispose();
  });

  test('restored chats send their history once per connection', () async {
    await send('third');
    await send('fourth');
    expect(history(0), ['first', 'one', 'second', 'two']);
    expect(history(1), isNull);

    await engine.connect('/a');
    await send('fifth');
    expect(history(2), hasLength(8));
  });

  test('editing the newest prompt keeps everything before it', () async {
    await send('third');
    final newest = chat.messages.lastWhere((m) => m.role == MessageRole.user);
    await idle(chat.editAndResend(newest.id, 'third, edited'));

    expect(chat.messages.where((m) => m.role == MessageRole.user).map((m) => m.text),
        ['first', 'second', 'third, edited']);
    expect(history(1), ['first', 'one', 'second', 'two']);
  });

  test('editing a prompt saved with a reused id cuts at the right place', () async {
    expect(chat.messages.map((m) => m.id).toSet(), hasLength(4));
    await idle(chat.editAndResend(chat.messages[2].id, 'second, edited'));
    expect(chat.messages.first.text, 'first');
    expect(history(0), ['first', 'one']);
  });

  test('editing the first prompt clears the engine session', () async {
    await idle(chat.editAndResend(chat.messages.first.id, 'restart'));
    expect(history(0), isEmpty);
  });

  test('retry and branch send the history they are based on', () async {
    await send('third');
    await idle(chat.retryLastTurn());
    expect(history(1), ['first', 'one', 'second', 'two']);

    chat.forkFromMessage(chat.messages[1].id);
    await send('branch');
    expect(history(2), ['first', 'one']);
  });

  test('opening a chat from another project moves the engine there', () async {
    final workspaces = WorkspaceViewModel(engine: engine, settings: settings);
    await workspaces.open('/a');
    await openThread(workspaces, chat, 'tb');
    expect(workspaces.current, '/b');
    await send('go on');
    expect(starts.single['workspace'], '/b');
    expect(history(0), ['other', 'three']);
  });

  test('a prompt is never sent to another project', () async {
    chat.selectThread('tb');
    await send('delete everything');
    expect(starts, isEmpty);
    expect(chat.messages.last.error, contains('belongs to /b'));
  });
}
