import 'dart:async';

import '../../domain/models/agent_event.dart';
import '../../domain/models/approval_request.dart';
import '../../domain/models/engine_info.dart';
import '../../domain/models/platform_models.dart';
import '../../domain/models/workspace_changes.dart';
import '../services/engine_transport.dart';
import '../services/json_rpc_peer.dart';
import '../services/mock_engine_transport.dart';

typedef ApprovalHandler = Future<ApprovalDecision> Function(ApprovalRequest request);

/// How the app reaches an engine. Overridable for tests.
typedef TransportFactory = Future<EngineTransport> Function(String workspace);

enum EngineMode { process, mock }

/// `turn/start` error code for a missing provider key (docs/ENGINE_PROTOCOL.md).
const missingProviderKeyCode = -32001;

/// Single source of truth for the engine connection.
class EngineRepository {
  EngineRepository({
    required this._transportFactory,
    EngineMode initialMode = EngineMode.mock,
  }) : _mode = initialMode;

  /// Real engine: launches `apsara serve --stdio`, or the in-process preview engine.
  /// Supports switching between [EngineMode.mock] and [EngineMode.process] at runtime.
  factory EngineRepository.forMode(EngineMode mode, {Future<String?> Function()? executable}) {
    late EngineRepository repo;
    repo = EngineRepository(
      initialMode: mode,
      transportFactory: (workspace) async {
        if (repo.mode == EngineMode.mock) return MockEngineTransport(workspace: workspace);
        final path = await resolveEngineExecutable(configured: await executable?.call());
        if (path == null) {
          throw StateError(
            'Could not find the `apsara` CLI. Install it with pipx or set its path in Settings.',
          );
        }
        return ProcessEngineTransport.start(executable: path, workspace: workspace);
      },
    );
    return repo;
  }

  final TransportFactory _transportFactory;
  EngineMode _mode;
  EngineTransport? _transport;
  JsonRpcPeer? _peer;
  ApprovalHandler? _approvalHandler;
  final Map<String, StreamController<AgentEvent>> _turns = {};
  final Map<String, List<Map<String, Object?>>> _early = {};
  final _logs = StreamController<String>.broadcast();
  StreamSubscription<String>? _logSub;
  int _connectionId = 0;
  String? _workspace;
  List<Object?> _turnModes = const [];

  EngineMode get mode => _mode;
  bool get isMock => _mode == EngineMode.mock;
  Stream<String> get logs => _logs.stream;
  bool get isConnected => _peer != null && !_peer!.isClosed;

  /// Changes on every [connect]. Engine sessions live only as long as a connection.
  int get connectionId => _connectionId;

  /// Folder the connected engine works in, as passed to [connect].
  String? get workspace => isConnected ? _workspace : null;

  void setMode(EngineMode nextMode) {
    _mode = nextMode;
  }

  // ignore: use_setters_to_change_properties
  void setApprovalHandler(ApprovalHandler handler) => _approvalHandler = handler;

  Future<EngineInfo> connect(String workspace) async {
    await disconnect();
    final transport = await _transportFactory(workspace);
    final peer = JsonRpcPeer(incoming: transport.incoming, send: transport.send);
    _transport = transport;
    _peer = peer;
    _workspace = workspace;
    _connectionId++;
    _logSub = transport.logs.listen(_logs.add);

    peer
      ..registerNotification('turn/event', _onTurnEvent)
      ..registerMethod('approval/request', _onApprovalRequest);
    unawaited(peer.done.then((_) => _failOpenTurns('Engine stopped unexpectedly.')));

    final result = await peer.sendRequest('initialize', {
      'protocolVersion': 0,
      'client': {'name': 'apsara-desktop', 'version': '0.1.0'},
    }) as Map<String, Object?>;
    _turnModes = result['modes'] as List<Object?>? ?? const [];
    final engine = (result['engine'] as Map<String, Object?>?) ?? const {};
    return EngineInfo(
      name: engine['name'] as String? ?? 'apsara',
      version: engine['version'] as String? ?? '?',
      workspace: result['workspace'] as String? ?? workspace,
      model: result['model'] as String? ?? '',
    );
  }

  Future<List<EngineModel>> listModels() async {
    final result = await _requirePeer().sendRequest('models/list') as Map<String, Object?>;
    return [
      for (final m in (result['models'] as List<Object?>? ?? const []))
        EngineModel.fromJson(m! as Map<String, Object?>),
    ];
  }

  Future<String> selectModel(String id) async {
    final result = await _requirePeer().sendRequest('models/select', {'id': id}) as Map<String, Object?>;
    return result['model'] as String? ?? id;
  }

  /// Providers and their key status, or null when the CLI is too old to say.
  Future<List<EngineProvider>?> listProviders() async {
    final Object? result;
    try {
      result = await _requirePeer().sendRequest('providers/list');
    } on JsonRpcError catch (error) {
      if (error.code == -32601) return null;
      rethrow;
    }
    return [
      for (final p in ((result as Map<String, Object?>?)?['providers'] as List<Object?>? ?? const []))
        if (p is Map<String, Object?>) EngineProvider.fromJson(p),
    ];
  }

  /// Hands [key] to the engine, which stores it. Returns a warning, or ''.
  Future<String> setProviderKey(String provider, String key) async {
    final result = await _requirePeer().sendRequest('providers/setKey', {'provider': provider, 'key': key});
    return (result as Map<String, Object?>?)?['warning'] as String? ?? '';
  }

  Future<void> removeProviderKey(String provider) async {
    await _requirePeer().sendRequest('providers/removeKey', {'provider': provider});
  }

  /// Starts a turn and returns its id plus the event stream. The stream
  /// closes after a [TurnDone] event. When given, [history] replaces what the
  /// engine remembers of the session. In `plan` [mode] the engine refuses to
  /// change files or run commands.
  Future<(String, Stream<AgentEvent>)> startTurn({
    required String sessionId,
    required String text,
    List<Map<String, String>>? history,
    AgentExecutionMode mode = AgentExecutionMode.chat,
  }) async {
    // An older CLI ignores the mode and would go ahead and edit files.
    if (mode == AgentExecutionMode.plan && !_turnModes.contains(mode.name)) {
      throw StateError('This version of the Apsara CLI cannot enforce Plan mode. Update the CLI and try again.');
    }
    final controller = StreamController<AgentEvent>();
    final Map<String, Object?> result;
    try {
      result = await _requirePeer().sendRequest('turn/start', {
        'sessionId': sessionId,
        'text': text,
        'history': ?history,
        'mode': mode.name,
      }) as Map<String, Object?>;
    } on JsonRpcError catch (error) {
      if (error.code == missingProviderKeyCode) {
        throw StateError('${error.message} You can also add a provider key in Settings (⌘,).');
      }
      rethrow;
    }
    final turnId = result['turnId'] as String;
    _turns[turnId] = controller;
    // Events may arrive before the turn/start response; replay them.
    for (final raw in _early.remove(turnId) ?? const <Map<String, Object?>>[]) {
      _dispatch(turnId, raw);
    }
    return (turnId, controller.stream);
  }

  Future<void> cancelTurn(String turnId) async {
    await _requirePeer().sendRequest('turn/cancel', {'turnId': turnId});
  }

  Future<Map<String, Object?>> undoTurn(String turnId) async {
    final result = await _requirePeer().sendRequest('turn/undo', {'turnId': turnId});
    return (result as Map<String, Object?>?) ?? const {};
  }

  /// File changes recorded per agent turn, newest first.
  Future<List<TurnCheckpointSnapshot>> listCheckpoints() async {
    final Object? result;
    try {
      result = await _requirePeer().sendRequest('checkpoints/list');
    } on JsonRpcError catch (error) {
      if (error.code == -32601) return const []; // CLI predates this method.
      rethrow;
    }
    final items = (result as Map<String, Object?>?)?['checkpoints'] as List<Object?>? ?? const [];
    return [
      for (final item in items)
        if (item is Map<String, Object?>) TurnCheckpointSnapshot.fromJson(item),
    ];
  }

  Future<void> disconnect() async {
    final peer = _peer;
    _peer = null;
    if (peer != null && !peer.isClosed) {
      await peer.close();
    }
    await _logSub?.cancel();
    await _transport?.close();
    _transport = null;
    _failOpenTurns('Disconnected.');
  }

  JsonRpcPeer _requirePeer() {
    final peer = _peer;
    if (peer == null || peer.isClosed) throw StateError('Engine is not connected.');
    return peer;
  }

  void _onTurnEvent(Map<String, Object?> params) {
    final turnId = params['turnId'];
    final raw = params['event'];
    if (turnId is! String || raw is! Map<String, Object?>) return;
    if (!_turns.containsKey(turnId)) {
      (_early[turnId] ??= []).add(raw);
      return;
    }
    _dispatch(turnId, raw);
  }

  void _dispatch(String turnId, Map<String, Object?> raw) {
    final controller = _turns[turnId];
    if (controller == null) return;
    final event = AgentEvent.fromJson(raw);
    controller.add(event);
    if (event is TurnDone) {
      _turns.remove(turnId);
      controller.close();
    }
  }

  Future<Object?> _onApprovalRequest(Map<String, Object?> params) async {
    final handler = _approvalHandler;
    final decision = handler == null ? ApprovalDecision.deny : await handler(ApprovalRequest.fromJson(params));
    return {'decision': decision.wire};
  }

  void _failOpenTurns(String message) {
    for (final controller in _turns.values) {
      controller
        ..add(ErrorEvent(message))
        ..add(const TurnDone(TurnOutcome.failed))
        ..close();
    }
    _turns.clear();
    _early.clear();
  }

  Future<void> dispose() async {
    await disconnect();
    await _logs.close();
  }
}
