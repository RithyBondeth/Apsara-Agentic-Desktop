import 'package:apsara_desktop/data/repositories/engine_repository.dart';
import 'package:apsara_desktop/data/services/mock_engine_transport.dart';
import 'package:apsara_desktop/domain/models/engine_info.dart';
import 'package:apsara_desktop/domain/models/agent_event.dart';
import 'package:apsara_desktop/domain/models/approval_request.dart';
import 'package:apsara_desktop/domain/models/chat_message.dart';
import 'package:apsara_desktop/ui/features/chat/view_models/chat_view_model.dart';
import 'package:flutter_test/flutter_test.dart';

EngineRepository _mockEngine() => EngineRepository(
      transportFactory: (ws) async => MockEngineTransport(workspace: ws, tick: Duration.zero),
    );

Future<void> _waitFor(bool Function() condition) async {
  for (var i = 0; i < 500 && !condition(); i++) {
    await Future<void>.delayed(const Duration(milliseconds: 2));
  }
  expect(condition(), isTrue, reason: 'condition not reached');
}

void main() {
  group('EngineRepository with mock engine', () {
    test('initialize reports workspace and model', () async {
      final engine = _mockEngine();
      final info = await engine.connect('/tmp/project');
      expect(info.workspace, '/tmp/project');
      expect(info.model, isNotEmpty);
      final models = await engine.listModels();
      expect(models.map((m) => m.level), [
        ModelLevel.frontier,
        ModelLevel.balanced,
        ModelLevel.economy,
        ModelLevel.local,
      ]);
      expect(models.last.available, isFalse);
      expect(models.last.note, contains('not running'));
      await engine.dispose();
    });

    test('turn streams events (including early ones) and ends with done', () async {
      final engine = _mockEngine();
      await engine.connect('/tmp/project');
      final (_, events) = await engine.startTurn(sessionId: 's', text: 'hello');
      final all = await events.toList();
      expect(all.first, isA<RunStateEvent>()); // Emitted before the turn/start response.
      expect(all.whereType<TextDelta>(), isNotEmpty);
      expect((all.last as TurnDone).outcome, TurnOutcome.completed);
      await engine.dispose();
    });
  });

  group('ChatViewModel', () {
    test('send builds an assistant message from streamed events', () async {
      final engine = _mockEngine();
      await engine.connect('/tmp/project');
      final chat = ChatViewModel(engine: engine);

      await chat.send('hello');
      await _waitFor(() => !chat.isRunning);

      final reply = chat.messages.last;
      expect(chat.messages.first.role, MessageRole.user);
      expect(reply.text, contains('mock engine'));
      expect(reply.tools.single.status, ToolStatus.succeeded);
      expect(reply.outcome, TurnOutcome.completed);
      chat.dispose();
      await engine.dispose();
    });

    test('approval request pauses the turn until the user decides', () async {
      final engine = _mockEngine();
      await engine.connect('/tmp/project');
      final chat = ChatViewModel(engine: engine);

      await chat.send('please edit the readme');
      await _waitFor(() => chat.pendingApproval != null);
      expect(chat.pendingApproval!.allowAlways, isTrue);

      chat.respondToApproval(ApprovalDecision.approve);
      await _waitFor(() => !chat.isRunning);
      expect(chat.messages.last.tools.map((t) => t.name), contains('write_file'));
      expect(chat.messages.last.outcome, TurnOutcome.completedUnverified);
      chat.dispose();
      await engine.dispose();
    });

    test('denying an approval blocks the turn', () async {
      final engine = _mockEngine();
      await engine.connect('/tmp/project');
      final chat = ChatViewModel(engine: engine);

      await chat.send('fix the bug');
      await _waitFor(() => chat.pendingApproval != null);
      chat.respondToApproval(ApprovalDecision.deny);
      await _waitFor(() => !chat.isRunning);
      expect(chat.messages.last.outcome, TurnOutcome.blocked);
      chat.dispose();
      await engine.dispose();
    });

    test('send without a connection surfaces an error instead of hanging', () async {
      final chat = ChatViewModel(engine: _mockEngine());
      await chat.send('hello');
      expect(chat.isRunning, isFalse);
      expect(chat.messages.last.outcome, TurnOutcome.failed);
      expect(chat.messages.last.error, contains('not connected'));
      chat.dispose();
    });
  });
}
