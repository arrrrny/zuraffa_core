import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:isolate';
import 'dart:typed_data';

import 'package:logging/logging.dart';
import 'package:test/test.dart';
import 'package:zuraffa_core/zuraffa_core.dart';

import '../store/fixtures.dart';

/// Decodes a [Product] patch from its wire map — the test double for a
/// generated `<Entity>Patch.fromWire`. The [ProductPatch] fixture carries its
/// changes verbatim as the wire map, so the decoder rebuilds it directly.
ZorphyPatch<Product> _decodeProduct(Map<String, Object?> wire) =>
    ProductPatch(Map<String, Object?>.from(wire));

/// A [Product] patch carrying [name]/[price] — the unit of streaming here.
ProductPatch _patch(String name, double price) =>
    ProductPatch(<String, Object?>{'name': name, 'price': price});

/// The wire form a [_patch] produces, for order assertions.
Map<String, Object?> _wire(String name, double price) => <String, Object?>{
  'name': name,
  'price': price,
};

/// Collects [count] patch wire maps from [link], completing [done] once they
/// have all arrived (or on stream close, so a hang surfaces as a failed
/// assertion rather than a timeout).
void _collect(
  ZfaLink<Product> link,
  int count,
  List<Map<String, Object?>> into,
  Completer<void> done,
) {
  link.patches.listen(
    (patch) {
      into.add(patch.toWire());
      if (into.length >= count && !done.isCompleted) done.complete();
    },
    onDone: () {
      if (!done.isCompleted) done.complete();
    },
  );
}

/// Waits until [condition] holds or [timeout] elapses, failing the test with
/// [what] on timeout. Keeps positive assertions event-driven instead of
/// sleeping a fixed window.
Future<void> _waitUntil(
  bool Function() condition,
  String what, {
  Duration timeout = const Duration(seconds: 5),
}) async {
  final deadline = DateTime.now().add(timeout);
  while (!condition()) {
    if (DateTime.now().isAfter(deadline)) {
      fail('timed out waiting for: $what');
    }
    await Future<void>.delayed(const Duration(milliseconds: 10));
  }
}

/// A [Socket] whose incoming stream the test drives: only the members
/// [SocketZfaLink] uses are real, everything else is unsupported.
final class _FakeSocket extends Stream<Uint8List> implements Socket {
  final StreamController<Uint8List> _incoming = StreamController<Uint8List>();
  bool destroyed = false;

  /// Emits a transport error, as a reset peer connection would.
  void fail(Object error) => _incoming.addError(error);

  /// Emits one transport chunk, exactly as one socket read would deliver it.
  void emit(List<int> chunk) => _incoming.add(Uint8List.fromList(chunk));

  @override
  StreamSubscription<Uint8List> listen(
    void Function(Uint8List event)? onData, {
    Function? onError,
    void Function()? onDone,
    bool? cancelOnError,
  }) => _incoming.stream.listen(
    onData,
    onError: onError,
    onDone: onDone,
    cancelOnError: cancelOnError,
  );

  @override
  void add(List<int> data) {}

  @override
  Future<void> flush() async {}

  @override
  void destroy() {
    destroyed = true;
    unawaited(_incoming.close());
  }

  @override
  dynamic noSuchMethod(Invocation invocation) =>
      throw UnsupportedError('${invocation.memberName}');
}

void main() {
  group('InMemoryZfaLink', () {
    test('streams patches in order', () async {
      final link = InMemoryZfaLink<Product>(_decodeProduct);
      final received = <Map<String, Object?>>[];
      final done = Completer<void>();
      _collect(link, 3, received, done);

      await link.send(_patch('a', 1));
      await link.send(_patch('b', 2));
      await link.send(_patch('c', 3));
      await done.future.timeout(Duration(seconds: 5));

      expect(received, <Map<String, Object?>>[
        _wire('a', 1),
        _wire('b', 2),
        _wire('c', 3),
      ]);
      await link.close();
    });

    test('send awaits while the consumer is paused (backpressure)', () async {
      final link = InMemoryZfaLink<Product>(_decodeProduct);
      final received = <ZorphyPatch<Product>>[];
      final subscription = link.patches.listen(received.add);
      await Future<void>.delayed(Duration.zero);
      subscription.pause();
      await Future<void>.delayed(Duration.zero);

      var sent = false;
      final pending = link.send(_patch('a', 1)).then((_) => sent = true);
      await Future<void>.delayed(Duration(milliseconds: 50));
      expect(sent, isFalse);
      expect(received, isEmpty);

      subscription.resume();
      await pending.timeout(Duration(seconds: 5));
      expect(sent, isTrue);
      await subscription.cancel();
      await link.close();
    });

    test('close completes the stream and later sends are a no-op', () async {
      final link = InMemoryZfaLink<Product>(_decodeProduct);
      final done = Completer<void>();
      link.patches.listen((_) {}, onDone: () => done.complete());

      await link.send(_patch('a', 1));
      await link.close();
      await done.future.timeout(Duration(seconds: 5));

      await link.send(_patch('b', 2));
      await link.close();
    });

    test('close releases a send parked on the backpressure gate', () async {
      final link = InMemoryZfaLink<Product>(_decodeProduct);
      final received = <ZorphyPatch<Product>>[];
      final subscription = link.patches.listen(received.add);
      await Future<void>.delayed(Duration.zero);
      subscription.pause();
      await Future<void>.delayed(Duration.zero);

      // Park a send on the paused gate, then close while it is suspended.
      final pending = link.send(_patch('a', 1));
      await Future<void>.delayed(Duration(milliseconds: 50));
      await link.close();

      // The send must complete (not hang) and never write to the closed link.
      await pending.timeout(Duration(seconds: 5));
      expect(received, isEmpty);
      await subscription.cancel();
    });
    test('cancelling the patches subscription releases a parked send', () async {
      final link = InMemoryZfaLink<Product>(_decodeProduct);
      final subscription = link.patches.listen((_) {});
      await Future<void>.delayed(Duration.zero);
      subscription.pause();
      await Future<void>.delayed(Duration.zero);

      // The send parks on the pause gate; cancelling the consumer must release
      // it instead of wedging it forever on a resume that cannot arrive.
      final send = link.send(_patch('a', 1));
      await subscription.cancel();
      await send.timeout(Duration(seconds: 5));
      await link.close();
    });

    // Characterization, not a red-first regression: Dart delivers onPause and
    // onResume strictly alternately (a repeated pause() only bumps the pause
    // count), so this passes on the pre-fix code too. It pins the gate
    // lifecycle around a parked send; the `_paused ??=` guard itself is
    // defensive and has no distinguishing test.
    test(
      'an interleaved pause/resume cycle keeps a parked send live',
      () async {
        final link = InMemoryZfaLink<Product>(_decodeProduct);
        final received = <ZorphyPatch<Product>>[];
        final subscription = link.patches.listen(received.add);
        await Future<void>.delayed(Duration.zero);

        subscription.pause();
        await Future<void>.delayed(Duration.zero);
        final send = link.send(_patch('a', 1));
        await Future<void>.delayed(Duration.zero);

        // Resume and pause again before the parked send wakes: the second pause
        // must never replace the gate that send is parked on.
        subscription.resume();
        subscription.pause();
        await Future<void>.delayed(Duration.zero);
        subscription.resume();

        await send.timeout(const Duration(seconds: 5));
        expect(received, hasLength(1));
        await subscription.cancel();
        await link.close();
      },
    );
  });

  group('IsolateZfaLink', () {
    test('streams patches in order across a port pair', () async {
      final incoming = ReceivePort();
      final link = IsolateZfaLink<Product>(
        outgoing: incoming.sendPort,
        incoming: incoming,
        decoder: _decodeProduct,
      );
      final received = <Map<String, Object?>>[];
      final done = Completer<void>();
      _collect(link, 3, received, done);

      await link.send(_patch('a', 1));
      await link.send(_patch('b', 2));
      await link.send(_patch('c', 3));
      await done.future.timeout(Duration(seconds: 5));

      expect(received, <Map<String, Object?>>[
        _wire('a', 1),
        _wire('b', 2),
        _wire('c', 3),
      ]);
      await link.close();
    });

    test('receives patches produced by a spawned isolate', () async {
      final mainIncoming = ReceivePort();
      final link = IsolateZfaLink<Product>(
        outgoing: mainIncoming.sendPort,
        incoming: mainIncoming,
        decoder: _decodeProduct,
      );
      final received = <Map<String, Object?>>[];
      final done = Completer<void>();
      _collect(link, 2, received, done);

      final errors = ReceivePort();
      unawaited(
        Isolate.spawn<SendPort>(
          (SendPort mainSend) {
            final worker = IsolateZfaLink<Product>(
              outgoing: mainSend,
              incoming: ReceivePort(),
              decoder: _decodeProduct,
            );
            unawaited(
              worker
                  .send(_patch('x', 9))
                  .then((_) => worker.send(_patch('y', 8)))
                  .then((_) => worker.close()),
            );
          },
          mainIncoming.sendPort,
          onError: errors.sendPort,
          errorsAreFatal: false,
        ),
      );

      await done.future.timeout(Duration(seconds: 10));
      expect(received, <Map<String, Object?>>[_wire('x', 9), _wire('y', 8)]);
      await link.close();
      errors.close();
    });

    test('close completes the stream', () async {
      final incoming = ReceivePort();
      final link = IsolateZfaLink<Product>(
        outgoing: incoming.sendPort,
        incoming: incoming,
        decoder: _decodeProduct,
      );
      final done = Completer<void>();
      link.patches.listen((_) {}, onDone: () => done.complete());

      await link.close();
      await done.future.timeout(Duration(seconds: 5));
    });

    test('decodes a raw JSON string frame into a patch', () async {
      final incoming = ReceivePort();
      final link = IsolateZfaLink<Product>(
        outgoing: incoming.sendPort,
        incoming: incoming,
        decoder: _decodeProduct,
      );
      final received = <Map<String, Object?>>[];
      final done = Completer<void>();
      _collect(link, 1, received, done);

      // A JSON string frame takes the String branch of `receive`, decoding the
      // text into a wire map before the decoder rebuilds the patch.
      incoming.sendPort.send(jsonEncode(_wire('a', 1)));

      await done.future.timeout(Duration(seconds: 5));
      expect(received, <Map<String, Object?>>[_wire('a', 1)]);
      await link.close();
    });

    test(
      'surfaces a non-object port frame as a BoundaryViolationFailure',
      () async {
        final incoming = ReceivePort();
        final link = IsolateZfaLink<Product>(
          outgoing: incoming.sendPort,
          incoming: incoming,
          decoder: _decodeProduct,
        );
        final errors = <Object>[];
        final failed = Completer<void>();
        link.patches.listen(
          (_) {},
          onError: (Object error) {
            errors.add(error);
            if (!failed.isCompleted) failed.complete();
          },
        );

        incoming.sendPort.send(42);

        await failed.future.timeout(Duration(seconds: 5));
        final failure = errors.single as BoundaryViolationFailure;
        expect(failure.violations, hasLength(1));
        expect(failure.violations.single.path, '');
        expect(failure.violations.single.expected, 'object');
        expect(failure.violations.single.actual, 'int');
        await link.close();
        incoming.close();
      },
    );

    test('surfaces a port frame with non-string keys as a '
        'BoundaryViolationFailure', () async {
      final incoming = ReceivePort();
      final link = IsolateZfaLink<Product>(
        outgoing: incoming.sendPort,
        incoming: incoming,
        decoder: _decodeProduct,
      );
      final errors = <Object>[];
      final failed = Completer<void>();
      link.patches.listen(
        (_) {},
        onError: (Object error) {
          errors.add(error);
          if (!failed.isCompleted) failed.complete();
        },
      );

      incoming.sendPort.send(<int, String>{1: 'not a wire map'});

      await failed.future.timeout(Duration(seconds: 5));
      final failure = errors.single as BoundaryViolationFailure;
      expect(failure.violations, hasLength(1));
      expect(failure.violations.single.expected, 'object');
      expect(failure.violations.single.actual, contains('Map'));
      await link.close();
      incoming.close();
    });

    test('pausing patches pauses the port transport without blocking outgoing send', () async {
      // Two links cross-wired on one port pair: `link` is the one whose
      // consumer pauses, `peer` feeds it and receives its outgoing frames.
      final portA = ReceivePort(); // link receives here, peer sends here
      final portB = ReceivePort(); // peer receives here, link sends here
      final link = IsolateZfaLink<Product>(
        outgoing: portB.sendPort,
        incoming: portA,
        decoder: _decodeProduct,
      );
      final peer = IsolateZfaLink<Product>(
        outgoing: portA.sendPort,
        incoming: portB,
        decoder: _decodeProduct,
      );
      StreamSubscription<ZorphyPatch<Product>>? sub;
      StreamSubscription<ZorphyPatch<Product>>? peerSub;
      try {
        final received = <Map<String, Object?>>[];
        final peerReceived = <Map<String, Object?>>[];
        sub = link.patches.listen((p) => received.add(p.toWire()));
        peerSub = peer.patches.listen((p) => peerReceived.add(p.toWire()));
        await Future<void>.delayed(Duration.zero);

        sub.pause();
        await Future<void>.delayed(const Duration(milliseconds: 200));

        // Outgoing send on the paused link completes: the pause gates the
        // transport, not the sender (the old code blocked send() here and
        // deadlocked a full-duplex peer).
        await link.send(_patch('r', 2)).timeout(const Duration(seconds: 5));
        await peer.send(_patch('a', 1));
        await Future<void>.delayed(const Duration(milliseconds: 300));

        // The paused port transport has not delivered peer's frame...
        expect(
          received,
          isEmpty,
          reason: 'the paused transport does not deliver',
        );
        // ...while the paused link's own outgoing frame reached the peer.
        await _waitUntil(() => peerReceived.length == 1, 'peer received r');
        expect(peerReceived, [_wire('r', 2)]);

        sub.resume();
        await _waitUntil(() => received.length == 1, 'link received a');
        expect(received, [_wire('a', 1)]);
      } finally {
        await sub?.cancel();
        await peerSub?.cancel();
        await link.close();
        await peer.close();
        portA.close();
        portB.close();
      }
    });
  });

  group('SocketZfaLink', () {
    test('streams patches in order across a socket', () async {
      final server = await ServerSocket.bind(InternetAddress.loopbackIPv4, 0);
      final client = await Socket.connect(
        InternetAddress.loopbackIPv4,
        server.port,
      );
      final accepted = await server.first;
      final sender = SocketZfaLink<Product>(
        socket: client,
        decoder: _decodeProduct,
      );
      final receiver = SocketZfaLink<Product>(
        socket: accepted,
        decoder: _decodeProduct,
      );
      final received = <Map<String, Object?>>[];
      final done = Completer<void>();
      _collect(receiver, 3, received, done);

      await sender.send(_patch('a', 1));
      await sender.send(_patch('b', 2));
      await sender.send(_patch('c', 3));
      await done.future.timeout(Duration(seconds: 5));

      expect(received, <Map<String, Object?>>[
        _wire('a', 1),
        _wire('b', 2),
        _wire('c', 3),
      ]);
      await sender.close();
      await receiver.close();
      await client.close();
      await accepted.close();
      await server.close();
    });

    test(
      'pausing patches pauses the transport without blocking outgoing send',
      () async {
        final server = await ServerSocket.bind(InternetAddress.loopbackIPv4, 0);
        final client = await Socket.connect(
          InternetAddress.loopbackIPv4,
          server.port,
        );
        final accepted = await server.first;
        final receiver = SocketZfaLink<Product>(
          socket: accepted,
          decoder: _decodeProduct,
        );
        final sender = SocketZfaLink<Product>(
          socket: client,
          decoder: _decodeProduct,
        );
        StreamSubscription<ZorphyPatch<Product>>? sub;
        StreamSubscription<ZorphyPatch<Product>>? senderSub;
        try {
          final received = <Map<String, Object?>>[];
          final senderReceived = <Map<String, Object?>>[];
          sub = receiver.patches.listen((p) => received.add(p.toWire()));
          senderSub = sender.patches.listen(
            (p) => senderReceived.add(p.toWire()),
          );
          await Future<void>.delayed(Duration.zero);

          sub.pause();
          await Future<void>.delayed(const Duration(milliseconds: 200));

          // Outgoing send on the paused link completes: the pause gates the
          // transport, not the sender (the old code blocked send() here and
          // deadlocked a full-duplex peer).
          await receiver
              .send(_patch('r', 2))
              .timeout(const Duration(seconds: 5));

          // The paused socket has not read peer's frame yet...
          await sender.send(_patch('a', 1));
          await Future<void>.delayed(const Duration(milliseconds: 300));
          expect(
            received,
            isEmpty,
            reason: 'the paused transport does not deliver',
          );

          // ...while the paused link's own outgoing frame reached the peer.
          await _waitUntil(() => senderReceived.length == 1, 'peer received r');
          expect(senderReceived, [_wire('r', 2)]);

          sub.resume();
          await _waitUntil(() => received.length == 1, 'link received a');
          expect(received, [_wire('a', 1)]);
        } finally {
          await sub?.cancel();
          await senderSub?.cancel();
          await sender.close();
          await receiver.close();
          await client.close();
          await accepted.close();
          await server.close();
        }
      },
    );

    test(
      'surfaces a non-object JSON frame as a BoundaryViolationFailure',
      () async {
        final server = await ServerSocket.bind(InternetAddress.loopbackIPv4, 0);
        final client = await Socket.connect(
          InternetAddress.loopbackIPv4,
          server.port,
        );
        final accepted = await server.first;
        final receiver = SocketZfaLink<Product>(
          socket: accepted,
          decoder: _decodeProduct,
        );
        final failure = Completer<Object>();
        receiver.patches.listen((_) {}, onError: failure.complete);

        client.write('[1,2,3]\n');
        await client.flush();

        final error = await failure.future.timeout(Duration(seconds: 5));
        expect(error, isA<BoundaryViolationFailure>());
        await client.close();
        await receiver.close();
        await accepted.close();
        await server.close();
      },
    );

    test('surfaces invalid UTF-8 as a typed AppFailure', () async {
      final server = await ServerSocket.bind(InternetAddress.loopbackIPv4, 0);
      final client = await Socket.connect(
        InternetAddress.loopbackIPv4,
        server.port,
      );
      final accepted = await server.first;
      final receiver = SocketZfaLink<Product>(
        socket: accepted,
        decoder: _decodeProduct,
      );
      final failure = Completer<Object>();
      receiver.patches.listen((_) {}, onError: failure.complete);

      // 0xFF is not a valid UTF-8 start byte; the decode must be guarded.
      client.add(<int>[0xFF, 0xFF, 10]);
      await client.flush();

      final error = await failure.future.timeout(Duration(seconds: 5));
      expect(error, isA<AppFailure>());
      await client.close();
      await receiver.close();
      await accepted.close();
      await server.close();
    });

    test('tears the link down when a frame exceeds the size bound', () async {
      final server = await ServerSocket.bind(InternetAddress.loopbackIPv4, 0);
      final client = await Socket.connect(
        InternetAddress.loopbackIPv4,
        server.port,
      );
      final accepted = await server.first;
      final receiver = SocketZfaLink<Product>(
        socket: accepted,
        decoder: _decodeProduct,
      );
      final failure = Completer<Object>();
      final done = Completer<void>();
      receiver.patches.listen(
        (_) {},
        onError: failure.complete,
        onDone: () => done.complete(),
      );

      // The size-bound teardown normalizes a StateError through
      // AppFailure.from, which surfaces the throw-site StackTrace.current on
      // the structured failure log. Capture that record so the stack trace
      // argument is pinned (a dropped StackTrace.current must fail here).
      final logged = Completer<LogRecord>();
      final sub = Logger('zuraffa_core.failure').onRecord
          .listen(logged.complete);

      // A frame with no newline larger than the 1 MiB reassembly bound.
      client.add(List<int>.filled(1024 * 1024 + 16, 0x41));
      await client.flush();

      final error = await failure.future.timeout(Duration(seconds: 5));
      expect(error, isA<AppFailure>());
      final record = await logged.future.timeout(Duration(seconds: 5));
      expect(record.stackTrace, isNotNull);
      await sub.cancel();
      await done.future.timeout(Duration(seconds: 5));
      await client.close();
      await accepted.close();
      await server.close();
    });

    test('peer close completes the patches stream', () async {
      final server = await ServerSocket.bind(InternetAddress.loopbackIPv4, 0);
      final client = await Socket.connect(
        InternetAddress.loopbackIPv4,
        server.port,
      );
      final accepted = await server.first;
      final receiver = SocketZfaLink<Product>(
        socket: accepted,
        decoder: _decodeProduct,
      );
      final done = Completer<void>();
      receiver.patches.listen((_) {}, onDone: () => done.complete());

      // The peer hanging up must complete `patches`; without an `onDone` the
      // consumer waits forever on a socket that will never speak again.
      await client.close();
      await done.future.timeout(Duration(seconds: 5));
      await receiver.close();
      await accepted.close();
      await server.close();
    });

    test('a socket error surfaces as a typed AppFailure and tears the link '
        'down', () async {
      final socket = _ErroringSocket();
      final link = SocketZfaLink<Product>(
        socket: socket,
        decoder: _decodeProduct,
      );
      final failure = Completer<Object?>();
      final done = Completer<void>();
      link.patches.listen(
        (_) {},
        onError: (Object error) => failure.complete(error),
        onDone: () => done.complete(),
      );

      socket.fail(StateError('socket boom'), StackTrace.current);

      final error = await failure.future.timeout(Duration(seconds: 5));
      expect(error, isA<AppFailure>());
      await done.future.timeout(Duration(seconds: 5));
      expect(
        socket.destroyed,
        isTrue,
        reason: 'the transport is released after the error',
      );
      await socket.close();
    });

    test('serializes concurrent sends so flushes never overlap', () async {
      final socket = _FlushRaceSocket();
      final link = SocketZfaLink<Product>(
        socket: socket,
        decoder: _decodeProduct,
      );

      await Future.wait(<Future<void>>[
        link.send(_patch('a', 1)),
        link.send(_patch('b', 2)),
        link.send(_patch('c', 3)),
      ]);

      // `Socket.flush()` must not run concurrently with itself: without the
      // write chain the second send flushes while the first is still pending.
      expect(socket.flushOverlapped, isFalse);
      expect(socket.written, hasLength(3));
      await link.close();
      await socket.close();
    });

    test(
      'a write queued behind close is a no-op, not a destroyed-socket error',
      () async {
        final socket = _SlowFlushSocket();
        final link = SocketZfaLink<Product>(
          socket: socket,
          decoder: _decodeProduct,
        );

        // The first send holds the flush open; the second queues behind it.
        final first = link.send(_patch('a', 1));
        final second = link.send(_patch('b', 2));
        await Future<void>.delayed(Duration.zero);

        // Closing disposes the socket: the queued write must complete as a
        // no-op (its caller sees success) instead of running after destroy.
        final closing = link.close();
        socket.release.complete();

        await Future.wait<void>(<Future<void>>[first, second, closing]);
        expect(socket.written, hasLength(1));
        await socket.close();
      },
    );

    test('close completes the stream', () async {
      final server = await ServerSocket.bind(InternetAddress.loopbackIPv4, 0);
      final client = await Socket.connect(
        InternetAddress.loopbackIPv4,
        server.port,
      );
      final accepted = await server.first;
      final link = SocketZfaLink<Product>(
        socket: accepted,
        decoder: _decodeProduct,
      );
      final done = Completer<void>();
      link.patches.listen((_) {}, onDone: () => done.complete());

      await link.close();
      await done.future.timeout(Duration(seconds: 5));
      await client.close();
      await accepted.close();
      await server.close();
    });

    test(
      'a socket error surfaces a typed failure and tears the link down',
      () async {
        final socket = _FakeSocket();
        final link = SocketZfaLink<Product>(
          socket: socket,
          decoder: _decodeProduct,
        );
        final errors = <Object>[];
        final done = Completer<void>();
        link.patches.listen((_) {}, onError: errors.add, onDone: done.complete);

        socket.fail(StateError('connection reset'));
        await done.future.timeout(const Duration(seconds: 5));

        expect(errors, hasLength(1));
        expect(errors.single, isA<AppFailure>());
        expect(
          socket.destroyed,
          isTrue,
          reason: 'the link released the socket',
        );
        // The link already destroyed it; the second call is a no-op and tells
        // the analyzer this Socket is not leaked.
        socket.destroy();
      },
    );

    test(
      'rejects a newline-terminated frame over the size bound before decoding',
      () async {
        final socket = _FakeSocket();
        var decoded = 0;
        final link = SocketZfaLink<Product>(
          socket: socket,
          decoder: (wire) {
            decoded++;
            return _decodeProduct(wire);
          },
        );
        final patches = <ZorphyPatch<Product>>[];
        final failure = Completer<Object>();
        final done = Completer<void>();
        link.patches.listen(
          patches.add,
          onError: failure.complete,
          onDone: () => done.complete(),
        );

        // One valid JSON frame larger than the 1 MiB reassembly bound, its
        // newline in the SAME chunk: the cap is judged per frame, so it must
        // be enforced before the frame is decoded.
        final oversized = utf8.encode(
          '${jsonEncode(_wire('A' * (1 << 20), 1.0))}\n',
        );
        socket.emit(oversized);

        final error = await failure.future.timeout(const Duration(seconds: 5));
        expect(error, isA<AppFailure>());
        expect((error as AppFailure).message, contains('exceeds'));
        expect(decoded, 0, reason: 'the cap is enforced before decoding');
        expect(patches, isEmpty);
        await done.future.timeout(const Duration(seconds: 5));
        // The link already destroyed it; the second call is a no-op and tells
        // the analyzer this Socket is not leaked.
        socket.destroy();
      },
    );

    test('streams a dense multi-frame chunk in order', () async {
      final socket = _FakeSocket();
      final link = SocketZfaLink<Product>(
        socket: socket,
        decoder: _decodeProduct,
      );
      // More than the 1 MiB reassembly cap in ONE chunk: the consumed prefix
      // must be trimmed once at the end, or the cap check trips on bytes that
      // were already delivered.
      const count = 40000;
      final received = <Map<String, Object?>>[];
      final errors = <Object>[];
      final done = Completer<void>();
      link.patches.listen(
        (patch) {
          received.add(patch.toWire());
          if (received.length >= count && !done.isCompleted) done.complete();
        },
        onError: errors.add,
        onDone: () {
          if (!done.isCompleted) done.complete();
        },
      );

      final frames = <String>[
        for (var i = 0; i < count; i++) jsonEncode(_wire('n$i', i.toDouble())),
      ];
      socket.emit(utf8.encode('${frames.join('\n')}\n'));

      await done.future.timeout(const Duration(seconds: 10));
      // A teardown triggered by this chunk cancels the subscription, which
      // discards its own queued error event: the observable is the destroyed
      // socket, judged after the teardown's microtasks have run.
      await Future<void>.delayed(const Duration(milliseconds: 10));
      expect(errors, isEmpty);
      expect(
        socket.destroyed,
        isFalse,
        reason: 'a chunk of complete frames must never trip the frame cap',
      );
      expect(received, hasLength(count));
      expect(received.first, _wire('n0', 0));
      expect(received[1], _wire('n1', 1));
      expect(received.last, _wire('n${count - 1}', (count - 1).toDouble()));
      await link.close();
      // The link already destroyed it; the second call is a no-op and tells
      // the analyzer this Socket is not leaked.
      socket.destroy();
    });

    test(
      'close completes within the drain timeout when the peer stops reading',
      () async {
        final socket = _SlowFlushSocket();
        final link = SocketZfaLink<Product>(
          socket: socket,
          decoder: _decodeProduct,
        );

        // The peer stopped reading: this flush never completes on its own.
        final send = link.send(_patch('a', 1));
        await Future<void>.delayed(Duration.zero);

        await link.close().timeout(const Duration(seconds: 15));

        // Release the flush so the parked send settles instead of leaking.
        socket.release.complete();
        await send.timeout(const Duration(seconds: 5));
        await socket.close();
      },
    );

    test(
      'close drains an in-flight write before destroying the socket',
      () async {
        final socket = _DestroyAwareSocket();
        final link = SocketZfaLink<Product>(
          socket: socket,
          decoder: _decodeProduct,
        );
        final send = link.send(_patch('a', 1));
        await Future<void>.delayed(Duration.zero);

        // The flush is slow but alive: close must wait for it (well inside the
        // drain bound) instead of destroying the socket under a live write.
        final closing = link.close();
        await Future<void>.delayed(const Duration(milliseconds: 50));
        socket.release.complete();

        await closing.timeout(const Duration(seconds: 5));
        await send.timeout(const Duration(seconds: 5));
        expect(socket.written, hasLength(1));
        await socket.close();
      },
    );

    test('a post-close oversized chunk does not throw StateError', () async {
      // The inbound controller is test-owned; the socket retains its stream so a
      // chunk in flight when the link closed still arrives, and the test closes
      // the controller at the end. The lint does not track that close across
      // the test double, so it is suppressed here.
      final incoming = StreamController<Uint8List>();
      final socket = _LateSocket(incoming.stream); // ignore: close_sinks
      final errors = <Object>[];
      await runZonedGuarded(() async {
        final link = SocketZfaLink<Product>(
          socket: socket,
          decoder: _decodeProduct,
        );
        link.patches.listen((_) {}, onError: errors.add);
        await link.close(); // teardown completes: the controller is closed
        await Future<void>.delayed(const Duration(milliseconds: 100));

        // A frame still in flight when the link closed must be a no-op, not
        // a StateError from writing to the closed controller.
        incoming.add(
          Uint8List.fromList(List<int>.filled((1 << 20) + 16, 0x41)),
        );
        await Future<void>.delayed(const Duration(milliseconds: 200));
      }, (error, stackTrace) => errors.add(error));

      expect(
        errors,
        isEmpty,
        reason: 'no error may escape a post-close oversized chunk',
      );
      await incoming.close();
    });

    test('concurrent close() calls await the same teardown', () async {
      final socket = _SlowFlushSocket();
      final link = SocketZfaLink<Product>(
        socket: socket,
        decoder: _decodeProduct,
      );
      // Hold a write in flight so _dispose's drain is still running when the
      // second close() arrives.
      final send = link.send(_patch('a', 1));
      await Future<void>.delayed(Duration.zero);

      final first = link.close();
      var secondDone = false;
      final second = link.close().then((_) => secondDone = true);

      // While the first teardown is still draining, the second close must
      // still be pending: it awaits the same teardown instead of returning
      // early on the _closed flag.
      await Future<void>.delayed(const Duration(milliseconds: 300));
      expect(
        secondDone,
        isFalse,
        reason: 'the second close waits for the teardown',
      );

      socket.release.complete();
      await Future.wait<void>([first, second]);
      await send.timeout(const Duration(seconds: 5));
      expect(socket.written, hasLength(1));
      await socket.close();
    });
  });

  group('ZfaLink backpressure policy', () {
    test('a dropOldest policy bounds the incoming patches on pause', () async {
      final link = InMemoryZfaLink<Product>(
        _decodeProduct,
        backpressure: StreamBackpressurePolicy.dropOldest(capacity: 1),
      );
      final received = <Map<String, Object?>>[];
      final subscription = link.patches.listen((patch) {
        received.add(patch.toWire());
      });
      await Future<void>.delayed(Duration.zero);
      subscription.pause();
      await Future<void>.delayed(Duration.zero);

      // Sends complete immediately: the policy buffers (and drops) instead of
      // gating the sender, so capacity 1 keeps only the newest patch.
      await link.send(_patch('a', 1));
      await link.send(_patch('b', 2));
      await link.send(_patch('c', 3));
      await Future<void>.delayed(Duration.zero);
      subscription.resume();
      await Future<void>.delayed(Duration(milliseconds: 50));

      expect(received, <Map<String, Object?>>[_wire('c', 3)]);
      await subscription.cancel();
      await link.close();
    });

    test('a failOnOverflow policy fails the link stream on overflow', () async {
      final link = InMemoryZfaLink<Product>(
        _decodeProduct,
        backpressure: StreamBackpressurePolicy.failOnOverflow(capacity: 1),
      );
      final failed = Completer<Object?>();
      final subscription = link.patches.listen(
        (_) {},
        onError: (Object error) {
          if (!failed.isCompleted) failed.complete(error);
        },
      );
      await Future<void>.delayed(Duration.zero);
      subscription.pause();
      await Future<void>.delayed(Duration.zero);

      await link.send(_patch('a', 1));
      await Future<void>.delayed(Duration.zero);
      await link.send(_patch('b', 2));
      await Future<void>.delayed(Duration.zero);
      subscription.resume();

      final failure = await failed.future.timeout(Duration(seconds: 5));
      expect(failure, isA<InterruptedFailure>());
      await subscription.cancel();
      await link.close();
    });
  });

  group('external ZfaLink implementation', () {
    test('a host outside this library can implement the link contract', () async {
      // The Layer 3 link factory (zuraffa_codegen#105) emits transports that
      // `implements ZfaLink` from a DIFFERENT library. That is only legal when
      // ZfaLink is an interface, not a `sealed` type — this test is the seam.
      final link = _ExternalZfaLink<Product>(_decodeProduct);
      expect(link, isA<ZfaLink<Product>>());

      final received = <Map<String, Object?>>[];
      final done = Completer<void>();
      _collect(link, 1, received, done);
      await link.send(_patch('ext', 1));
      await done.future.timeout(Duration(seconds: 5));
      expect(received, <Map<String, Object?>>[_wire('ext', 1)]);
      await link.close();
    });
  });
}

/// A [ZfaLink] implemented OUTSIDE the kernel's own library — the shape the
/// Layer 3 link factory emits. It forwards to a loopback delegate so the test
/// exercises a real round trip rather than a no-op.
final class _ExternalZfaLink<T> implements ZfaLink<T> {
  _ExternalZfaLink(ZfaPatchDecoder<T> decoder)
    : _delegate = InMemoryZfaLink<T>(decoder);

  final InMemoryZfaLink<T> _delegate;

  @override
  Stream<ZorphyPatch<T>> get patches => _delegate.patches;

  @override
  Future<void> send(ZorphyPatch<T> patch) => _delegate.send(patch);

  @override
  Future<void> close() => _delegate.close();
}

/// A [Socket] double whose [flush] yields to the event loop, so two overlapping
/// flushes are observable: the second sees the first still pending.
///
/// Every member the link does not touch is answered by [noSuchMethod].
final class _FlushRaceSocket implements Socket {
  final List<List<int>> written = <List<int>>[];
  bool _flushing = false;
  bool flushOverlapped = false;

  @override
  void add(List<int> data) => written.add(data);

  @override
  Future<void> flush() async {
    if (_flushing) flushOverlapped = true;
    _flushing = true;
    await Future<void>.delayed(Duration.zero);
    _flushing = false;
  }

  /// A stream that never completes: an empty one would fire `onDone` at once
  /// and close the link out from under the sends this fake exists to queue.
  @override
  StreamSubscription<Uint8List> listen(
    void Function(Uint8List)? onData, {
    Function? onError,
    void Function()? onDone,
    bool? cancelOnError,
  }) => StreamController<Uint8List>().stream.listen(
    onData,
    onError: onError,
    onDone: onDone,
    cancelOnError: cancelOnError,
  );

  @override
  void destroy() {}

  @override
  Future<void> close() async {}

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

/// A socket whose incoming stream is driven by the test, so a transport error
/// can be injected: the link's `onError` handler is otherwise unreachable.
final class _ErroringSocket implements Socket {
  final StreamController<Uint8List> _incoming = StreamController<Uint8List>();
  bool destroyed = false;

  void fail(Object error, StackTrace stackTrace) =>
      _incoming.addError(error, stackTrace);

  @override
  StreamSubscription<Uint8List> listen(
    void Function(Uint8List)? onData, {
    Function? onError,
    void Function()? onDone,
    bool? cancelOnError,
  }) => _incoming.stream.listen(
    onData,
    onError: onError,
    onDone: onDone,
    cancelOnError: cancelOnError,
  );

  @override
  void destroy() => destroyed = true;

  @override
  Future<void> close() async {
    if (!_incoming.isClosed) await _incoming.close();
  }

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

/// A socket whose flush completes on [release], or fails the moment the
/// socket is destroyed first: an in-flight write the link must drain before
/// it destroys the transport.
final class _DestroyAwareSocket implements Socket {
  final List<List<int>> written = <List<int>>[];
  final Completer<void> release = Completer<void>();
  final Completer<void> _destroyed = Completer<void>();

  @override
  void add(List<int> data) => written.add(data);

  @override
  Future<void> flush() {
    final flushed = Completer<void>();
    unawaited(
      release.future.then((_) {
        if (!flushed.isCompleted) flushed.complete();
      }),
    );
    unawaited(
      _destroyed.future.then((_) {
        if (!flushed.isCompleted) {
          flushed.completeError(
            StateError('destroyed before the flush drained'),
          );
        }
      }),
    );
    return flushed.future;
  }

  @override
  void destroy() {
    if (!_destroyed.isCompleted) _destroyed.complete();
  }

  @override
  StreamSubscription<Uint8List> listen(
    void Function(Uint8List)? onData, {
    Function? onError,
    void Function()? onDone,
    bool? cancelOnError,
  }) => StreamController<Uint8List>().stream.listen(
    onData,
    onError: onError,
    onDone: onDone,
    cancelOnError: cancelOnError,
  );

  @override
  Future<void> close() async {}

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

/// A socket whose flush hangs until [release] completes, so a test can hold
/// one write in flight and queue the next behind it.
final class _SlowFlushSocket implements Socket {
  final List<List<int>> written = <List<int>>[];
  final Completer<void> release = Completer<void>();

  @override
  void add(List<int> data) => written.add(data);

  @override
  Future<void> flush() => release.future;

  @override
  StreamSubscription<Uint8List> listen(
    void Function(Uint8List)? onData, {
    Function? onError,
    void Function()? onDone,
    bool? cancelOnError,
  }) => StreamController<Uint8List>().stream.listen(
    onData,
    onError: onError,
    onDone: onDone,
    cancelOnError: cancelOnError,
  );

  @override
  void destroy() {}

  @override
  Future<void> close() async {}

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

/// A [Socket] over an externally owned stream that keeps delivering after
/// teardown: it models a frame that was in flight when the link closed, so an
/// oversized chunk still reaches the link's reader after the controller
/// closed. The subscription ignores cancel and [destroy] does not close the
/// stream; the stream itself is owned and closed by the test that creates it.
final class _LateSocket implements Socket {
  _LateSocket(this._incoming);

  final Stream<Uint8List> _incoming;

  @override
  StreamSubscription<Uint8List> listen(
    void Function(Uint8List)? onData, {
    Function? onError,
    void Function()? onDone,
    bool? cancelOnError,
  }) => _LateSubscription(
    _incoming.listen(
      onData,
      onError: onError,
      onDone: onDone,
      cancelOnError: cancelOnError,
    ),
  );

  @override
  void add(List<int> data) {}

  @override
  Future<void> flush() async {}

  @override
  void destroy() {} // the late chunk still arrives after teardown

  @override
  Future<void> close() async {}

  @override
  dynamic noSuchMethod(Invocation invocation) =>
      throw UnsupportedError('${invocation.memberName}');
}

/// A subscription that ignores [cancel]: the in-flight chunk still arrives.
final class _LateSubscription<T> implements StreamSubscription<T> {
  _LateSubscription(this._inner);

  final StreamSubscription<T> _inner;

  @override
  Future<void> cancel() async {}

  @override
  void onData(void Function(T)? onData) => _inner.onData(onData);

  @override
  void onError(Function? onError) => _inner.onError(onError);

  @override
  void onDone(void Function()? onDone) => _inner.onDone(onDone);

  @override
  void pause([Future<void>? signal]) => _inner.pause(signal);

  @override
  void resume() => _inner.resume();

  @override
  bool get isPaused => _inner.isPaused;

  @override
  Future<E> asFuture<E>([E? futureValue]) => _inner.asFuture(futureValue);
}
