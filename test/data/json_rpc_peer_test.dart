import 'dart:async';
import 'dart:convert';

import 'package:apsara_desktop/data/services/json_rpc_peer.dart';
import 'package:flutter_test/flutter_test.dart';

/// Two peers wired back to back.
(JsonRpcPeer, JsonRpcPeer) _pair() {
  final aToB = StreamController<String>();
  final bToA = StreamController<String>();
  final a = JsonRpcPeer(incoming: bToA.stream, send: aToB.add);
  final b = JsonRpcPeer(incoming: aToB.stream, send: bToA.add);
  return (a, b);
}

void main() {
  test('request/response round trip in both directions', () async {
    final (client, server) = _pair();
    server.registerMethod('add', (p) => (p['a']! as int) + (p['b']! as int));
    client.registerMethod('ping', (_) => 'pong');

    expect(await client.sendRequest('add', {'a': 2, 'b': 3}), 5);
    expect(await server.sendRequest('ping'), 'pong');
  });

  test('unknown method returns -32601', () async {
    final (client, _) = _pair();
    expect(
      client.sendRequest('nope'),
      throwsA(isA<JsonRpcError>().having((e) => e.code, 'code', -32601)),
    );
  });

  test('handler JsonRpcError is forwarded with code and data', () async {
    final (client, server) = _pair();
    server.registerMethod('key', (_) => throw JsonRpcError(-32001, 'Missing key', {'provider': 'groq'}));
    await expectLater(
      client.sendRequest('key'),
      throwsA(isA<JsonRpcError>()
          .having((e) => e.code, 'code', -32001)
          .having((e) => e.data, 'data', {'provider': 'groq'})),
    );
  });

  test('notifications reach handlers and non-JSON lines are ignored', () async {
    final incoming = StreamController<String>();
    final peer = JsonRpcPeer(incoming: incoming.stream, send: (_) {});
    final received = Completer<Map<String, Object?>>();
    peer.registerNotification('turn/event', received.complete);

    incoming
      ..add('engine log line, not JSON')
      ..add(jsonEncode({'jsonrpc': '2.0', 'method': 'turn/event', 'params': {'turnId': 't1'}}));
    expect(await received.future, {'turnId': 't1'});
  });

  test('pending requests fail when the connection closes', () async {
    final incoming = StreamController<String>();
    final peer = JsonRpcPeer(incoming: incoming.stream, send: (_) {});
    final pending = peer.sendRequest('slow');
    await incoming.close();
    await expectLater(pending, throwsA(isA<StateError>()));
    expect(peer.isClosed, isTrue);
  });
}
