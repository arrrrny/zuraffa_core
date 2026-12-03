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

  group('ZfaLink backpressure policy', () {
    test('a dropOldest policy bounds the incoming patches on pause', () async {
      final link = LoopbackZfaLink<Product>(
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
      final link = LoopbackZfaLink<Product>(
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
    test(
      'a host outside this library can implement the link contract',
      () async {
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
      },
    );
  });
}

/// A [ZfaLink] implemented OUTSIDE the kernel's own library — the shape the
/// Layer 3 link factory emits. It forwards to a loopback delegate so the test
/// exercises a real round trip rather than a no-op.
final class _ExternalZfaLink<T> implements ZfaLink<T> {
  _ExternalZfaLink(ZfaPatchDecoder<T> decoder)
    : _delegate = LoopbackZfaLink<T>(decoder);

  final LoopbackZfaLink<T> _delegate;

  @override
  Stream<ZorphyPatch<T>> get patches => _delegate.patches;

  @override
  Future<void> send(ZorphyPatch<T> patch) => _delegate.send(patch);

  @override
  Future<void> close() => _delegate.close();
}
