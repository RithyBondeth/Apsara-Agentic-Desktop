import 'dart:async';
import 'dart:convert';

/// Error returned by the remote side of a JSON-RPC call.
class JsonRpcError implements Exception {
  JsonRpcError(this.code, this.message, [this.data]);

  final int code;
  final String message;
  final Object? data;

  @override
  String toString() => 'JsonRpcError($code): $message';
}

typedef RequestHandler = FutureOr<Object?> Function(Map<String, Object?> params);
typedef NotificationHandler = void Function(Map<String, Object?> params);

/// Bidirectional JSON-RPC 2.0 over newline-delimited JSON.
///
/// Both sides may issue requests: the desktop sends turns to the engine and
/// the engine sends approval requests back.
class JsonRpcPeer {
  JsonRpcPeer({required Stream<String> incoming, required this._send}) {
    _subscription = incoming.listen(_onLine, onDone: _onDone, onError: (_) => _onDone());
  }

  final void Function(String line) _send;
  late final StreamSubscription<String> _subscription;
  final Map<int, Completer<Object?>> _pending = {};
  final Map<String, RequestHandler> _requestHandlers = {};
  final Map<String, NotificationHandler> _notificationHandlers = {};
  final Completer<void> _closed = Completer<void>();
  int _nextId = 1;

  Future<void> get done => _closed.future;
  bool get isClosed => _closed.isCompleted;

  void registerMethod(String method, RequestHandler handler) => _requestHandlers[method] = handler;
  void registerNotification(String method, NotificationHandler handler) =>
      _notificationHandlers[method] = handler;

  Future<Object?> sendRequest(String method, [Map<String, Object?> params = const {}]) {
    if (isClosed) return Future.error(StateError('Engine connection is closed.'));
    final id = _nextId++;
    final completer = Completer<Object?>();
    _pending[id] = completer;
    _write({'jsonrpc': '2.0', 'id': id, 'method': method, 'params': params});
    return completer.future;
  }

  void sendNotification(String method, [Map<String, Object?> params = const {}]) {
    if (isClosed) return;
    _write({'jsonrpc': '2.0', 'method': method, 'params': params});
  }

  Future<void> close() async {
    await _subscription.cancel();
    _onDone();
  }

  void _write(Map<String, Object?> message) => _send(jsonEncode(message));

  Future<void> _onLine(String line) async {
    if (line.trim().isEmpty) return;
    final Object? decoded;
    try {
      decoded = jsonDecode(line);
    } on FormatException {
      return; // Not protocol traffic; ignore.
    }
    if (decoded is! Map<String, Object?>) return;

    final id = decoded['id'];
    final method = decoded['method'];
    if (method is String) {
      final params = (decoded['params'] as Map<String, Object?>?) ?? const {};
      if (id == null) {
        _notificationHandlers[method]?.call(params);
      } else {
        await _handleRequest(id, method, params);
      }
      return;
    }
    if (id is int) {
      final completer = _pending.remove(id);
      if (completer == null) return;
      final error = decoded['error'];
      if (error is Map<String, Object?>) {
        completer.completeError(JsonRpcError(
          (error['code'] as num?)?.toInt() ?? -32603,
          error['message'] as String? ?? 'Unknown error',
          error['data'],
        ));
      } else {
        completer.complete(decoded['result']);
      }
    }
  }

  Future<void> _handleRequest(Object id, String method, Map<String, Object?> params) async {
    final handler = _requestHandlers[method];
    if (handler == null) {
      _write({
        'jsonrpc': '2.0',
        'id': id,
        'error': {'code': -32601, 'message': 'Method not found: $method'},
      });
      return;
    }
    try {
      final result = await handler(params);
      _write({'jsonrpc': '2.0', 'id': id, 'result': result});
    } on JsonRpcError catch (e) {
      _write({
        'jsonrpc': '2.0',
        'id': id,
        'error': {'code': e.code, 'message': e.message, 'data': e.data},
      });
    } catch (e) {
      _write({
        'jsonrpc': '2.0',
        'id': id,
        'error': {'code': -32603, 'message': e.toString()},
      });
    }
  }

  void _onDone() {
    if (_closed.isCompleted) return;
    for (final completer in _pending.values) {
      completer.completeError(StateError('Engine connection closed.'));
    }
    _pending.clear();
    _closed.complete();
  }
}
