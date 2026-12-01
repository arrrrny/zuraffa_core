import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:isolate';

import 'package:logging/logging.dart';
import 'package:test/test.dart';
import 'package:zuraffa_core/zuraffa_core.dart';
import 'package:zorphy_annotation/zorphy_annotation.dart';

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

void main() {
  group('LoopbackZfaLink', () {
    test('streams patches in order', () async {
      final link = LoopbackZfaLink<Product>(_decodeProduct);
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
      final link = LoopbackZfaLink<Product>(_decodeProduct);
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
      final link = LoopbackZfaLink<Product>(_decodeProduct);
      final done = Completer<void>();
      link.patches.listen((_) {}, onDone: () => done.complete());

      await link.send(_patch('a', 1));
      await link.close();
      await done.future.timeout(Duration(seconds: 5));

      await link.send(_patch('b', 2));
      await link.close();
    });

    test('close releases a send parked on the backpressure gate', () async {
      final link = LoopbackZfaLink<Product>(_decodeProduct);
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

    test('failOnOverflow surfaces an InterruptedFailure on overflow', () async {
      final link = LoopbackZfaLink<Product>(
        _decodeProduct,
        backpressure: StreamBackpressurePolicy.failOnOverflow(capacity: 2),
      );
      final failure = Completer<Object>();
      link.patches.listen((_) {}, onError: failure.complete);

      await link.send(_patch('a', 1));
      await link.send(_patch('b', 2));
      await link.send(_patch('c', 3));

      final error = await failure.future.timeout(Duration(seconds: 5));
      expect(
        error,
        isA<InterruptedFailure>().having(
          (f) => f.message,
          'message',
          contains('overflow'),
        ),
      );
      await link.close();
    });

    test(
      'a frame after a fail-on-overflow trip does not throw uncaught',
      () async {
        final link = LoopbackZfaLink<Product>(
          _decodeProduct,
          backpressure: StreamBackpressurePolicy.failOnOverflow(capacity: 2),
        );
        // A listener that records errors instead of letting them escape: the
        // post-overflow frame must be swallowed by the closed-controller guard,
        // never re-added as a StateError on the already-closed controller.
        final errors = <Object>[];
        link.patches.listen((_) {}, onError: errors.add);

        await link.send(_patch('a', 1));
        await link.send(_patch('b', 2));
        await link.send(
          _patch('c', 3),
        ); // trips overflow, closes the controller
        // A late in-flight frame (loopback `send` after overflow) re-enters
        // `receive`; the guard must no-op rather than throw.
        await link.send(_patch('d', 4));

        await Future<void>.delayed(Duration(milliseconds: 50));
        expect(errors, hasLength(1));
        expect(errors.single, isA<InterruptedFailure>());
        await link.close();
      },
    );

    test('dropOldest keeps the newest frames under overflow', () async {
      final link = LoopbackZfaLink<Product>(
        _decodeProduct,
        backpressure: StreamBackpressurePolicy.dropOldest(capacity: 2),
      );
      final received = <Map<String, Object?>>[];
      final done = Completer<void>();
      link.patches.listen(
        (patch) => received.add(patch.toWire()),
        onDone: done.complete,
      );

      await link.send(_patch('a', 1));
      await link.send(_patch('b', 2));
      await link.send(_patch('c', 3));
      await link.close();
      await done.future.timeout(Duration(seconds: 5));

      expect(received, <Map<String, Object?>>[_wire('b', 2), _wire('c', 3)]);
    });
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
      Isolate.spawn<SendPort>(
        (SendPort mainSend) {
          final worker = IsolateZfaLink<Product>(
            outgoing: mainSend,
            incoming: ReceivePort(),
            decoder: _decodeProduct,
          );
          worker
              .send(_patch('x', 9))
              .then((_) => worker.send(_patch('y', 8)))
              .then((_) => worker.close());
        },
        mainIncoming.sendPort,
        onError: errors.sendPort,
        errorsAreFatal: false,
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
      await server.close();
    });

    test('surfaces a malformed frame as a typed AppFailure', () async {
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
      expect(error, isA<AppFailure>());
      await client.close();
      await receiver.close();
      await server.close();
    });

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
      final sub = Logger(
        'zuraffa_core.failure',
      ).onRecord.listen(logged.complete);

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
      await server.close();
    });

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
      await server.close();
    });
  });
}
