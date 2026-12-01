import 'dart:async';

import 'engine_transport.dart';
import 'json_rpc_peer.dart';

/// In-memory engine that implements docs/ENGINE_PROTOCOL.md, including
/// Extended Thinking streams, MCP/workspace tool calls, approvals, and multi-line
/// code artifacts so the full Claude Desktop experience works out of the box.
class MockEngineTransport implements EngineTransport {
  MockEngineTransport({
    this.workspace = '/mock/workspace',
    this.tick = const Duration(milliseconds: 32),
  }) {
    _server = JsonRpcPeer(incoming: _toServer.stream, send: _toClient.add);
    _registerHandlers();
  }

  final String workspace;
  final Duration tick;
  final _toServer = StreamController<String>();
  final _toClient = StreamController<String>.broadcast();
  final _logs = StreamController<String>.broadcast();
  late final JsonRpcPeer _server;
  final Map<String, bool> _cancelled = {};
  int _turnCounter = 0;
  String _model = 'opencode/space-bunny-free';

  @override
  Stream<String> get incoming => _toClient.stream;

  @override
  Stream<String> get logs => _logs.stream;

  @override
  void send(String line) => _toServer.add(line);

  @override
  Future<void> close() async {
    await _server.close();
    await _toServer.close();
    await _toClient.close();
    await _logs.close();
  }

  void _registerHandlers() {
    _server
      ..registerMethod('initialize', (_) => {
            'protocolVersion': 0,
            'engine': {'name': 'apsara-mock', 'version': '0.1.0'},
            'workspace': workspace,
            'model': _model,
          })
      ..registerMethod('models/list', (_) => {
            'models': [
              {
                'id': 'opencode/space-bunny-free',
                'label': 'Space Bunny',
                'provider': 'OpenCode · Fast everyday coding',
                'free': true,
              },
              {
                'id': 'anthropic/claude-sonnet-4',
                'label': 'Claude Sonnet 4',
                'provider': 'Anthropic · Smart, balanced reasoning',
                'free': false,
              },
              {
                'id': 'anthropic/claude-opus-4',
                'label': 'Claude Opus 4',
                'provider': 'Anthropic · Deepest coding & architecture',
                'free': false,
              },
              {
                'id': 'gemini/gemini-2.5-pro',
                'label': 'Gemini 2.5 Pro',
                'provider': 'Google · Long-context repository analysis',
                'free': false,
              },
            ],
          })
      ..registerMethod('models/select', (params) {
        _model = params['id'] as String? ?? _model;
        return {'model': _model};
      })
      ..registerMethod('turn/start', (params) {
        final turnId = 'turn-${++_turnCounter}';
        unawaited(_runTurn(turnId, params['text'] as String? ?? ''));
        return {'turnId': turnId};
      })
      ..registerMethod('turn/cancel', (params) {
        final turnId = params['turnId'] as String? ?? '';
        _cancelled[turnId] = true;
        return {'cancelled': true};
      })
      ..registerMethod('shutdown', (_) => const <String, Object?>{});
  }

  void _emit(String turnId, Map<String, Object?> event) =>
      _server.sendNotification('turn/event', {'turnId': turnId, 'event': event});

  Future<bool> _step(String turnId) async {
    await Future<void>.delayed(tick);
    return _cancelled[turnId] != true && !_server.isClosed;
  }

  Future<void> _runTurn(String turnId, String text) async {
    _logs.add('[mock] turn $turnId: $text');
    _emit(turnId, {'type': 'state', 'state': 'planning'});
    if (!await _step(turnId)) return _finish(turnId, 'cancelled');

    const thought = 'Inspecting workspace structure first to ground the response in actual files. '
        'Checking repository entrypoints, configuration, and whether any file mutations require explicit approval.';
    for (final chunk in thought.split(' ')) {
      if (!await _step(turnId)) return _finish(turnId, 'cancelled');
      _emit(turnId, {'type': 'thinking_delta', 'text': '$chunk ', 'durationSeconds': 2});
    }

    _emit(turnId, {'type': 'state', 'state': 'executing'});
    _emit(turnId, {'type': 'tool_call', 'callId': 'c1', 'name': 'list_files', 'summary': 'Scanning workspace root'});
    if (!await _step(turnId)) return _finish(turnId, 'cancelled');
    _emit(turnId, {'type': 'tool_result', 'callId': 'c1', 'ok': true, 'summary': '12 files indexed'});

    final wantsEdit = RegExp(r'\b(edit|write|fix|change|create)\b', caseSensitive: false).hasMatch(text);
    if (wantsEdit) {
      final result = await _server.sendRequest('approval/request', {
        'turnId': turnId,
        'action': 'write_file',
        'title': 'Update README.md in workspace',
        'detail': '@@ -1,4 +1,8 @@\n # Project\n+\n+## Getting Started\n+Run `apsara` inside any local repository to begin.',
        'allowAlways': true,
      });
      final decision = (result as Map<String, Object?>?)?['decision'];
      if (decision == 'deny') {
        _emit(turnId, {'type': 'text_delta', 'text': 'Understood — I left `README.md` untouched.'});
        return _finish(turnId, 'blocked');
      }
      _emit(turnId, {'type': 'tool_call', 'callId': 'c2', 'name': 'write_file', 'summary': 'README.md'});
      if (!await _step(turnId)) return _finish(turnId, 'cancelled');
      _emit(turnId, {'type': 'tool_result', 'callId': 'c2', 'ok': true, 'summary': 'Updated README.md (+4 lines)'});
    }

    const reply = 'Here is an overview from the **mock engine**. Once `apsara serve` is wired up, '
        'Apsara will execute directly against your local Python runtime using your own provider key.\n\n'
        '```dart\n'
        '// lib/engine_bridge.dart\n'
        'Future<EngineInfo> connectWorkspace(String path) async {\n'
        '  final transport = await ProcessEngineTransport.start(\n'
        '    executable: "apsara",\n'
        '    workspace: path,\n'
        '  );\n'
        '  return EngineRepository.attach(transport);\n'
        '}\n'
        '```\n\n'
        'Click the **artifact card** below to inspect the code side-by-side in the right pane, '
        'or expand the **Thought** and **Used tools** disclosures above.\n\n'
        'សួស្តី — Khmer variable typography is active as well.';

    for (final word in reply.split(' ')) {
      if (!await _step(turnId)) return _finish(turnId, 'cancelled');
      _emit(turnId, {'type': 'text_delta', 'text': '$word '});
    }
    if (wantsEdit) {
      _emit(turnId, {'type': 'state', 'state': 'verifying'});
      await _step(turnId);
    }
    _finish(turnId, wantsEdit ? 'completed_unverified' : 'completed');
  }

  void _finish(String turnId, String outcome) {
    _cancelled.remove(turnId);
    if (!_server.isClosed) _emit(turnId, {'type': 'done', 'outcome': outcome});
  }
}
