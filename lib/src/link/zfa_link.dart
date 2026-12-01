import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:isolate';

import 'package:zorphy_annotation/zorphy_annotation.dart';

import '../failure/app_failure.dart';
import '../stream/stream_backpressure.dart';

/// Decodes a patch's wire map back into a typed [ZorphyPatch].
///
/// The kernel is reflection-free (AGENTS.md rule 1), so a link cannot rebuild
/// a patch from a runtime type: the caller supplies the same seam a generated
/// `<Entity>Patch.fromWire` is, and every transport decodes incoming frames
/// through it.
typedef ZfaPatchDecoder<T> = ZorphyPatch<T> Function(Map<String, Object?> wire);

/// A full-duplex streaming transport for [ZorphyPatch] deltas across a
/// boundary (ZFC-011).
///
/// A link carries patches — never entities — so a replica applies the same
/// deltas the origin did, in the order they were sent. The contract every
/// implementation honours:
///
/// - **In order.** [send] calls on one link are delivered on [patches] in the
///   same order.
/// - **Backpressure.** [send] completes only when the transport has accepted
///   the frame; while the consumer has paused [patches], a pending [send] does
///   not complete, so a fast producer is held back rather than buffering
///   without bound.
/// - **Bounded overflow.** When a [StreamBackpressurePolicy] is supplied, a
///   producer that outruns the consumer is bounded by the policy: drop-oldest /
///   drop-latest trim the buffer, and fail-on-overflow surfaces a typed
///   [AppFailure] on [patches] instead of buffering without bound.
/// - **Close.** [close] completes [patches] and tears the transport down;
///   sending after close is a no-op and closing twice is a no-op.
sealed class ZfaLink<T> {
  /// The stream of patches received on this link, in send order.
  Stream<ZorphyPatch<T>> get patches;

  /// Sends [patch] over the link, completing when it is accepted.
  Future<void> send(ZorphyPatch<T> patch);

  /// Closes the link: completes [patches] and releases the transport.
  Future<void> close();
}

/// The shared plumbing every [ZfaLink] transport reuses: the incoming stream,
/// the backpressure gate and graceful close. A concrete transport supplies only
/// [_writeFrame] (hand one wire frame to the wire) and [_dispose] (tear the
/// wire down), and feeds received frames back through [receive].
abstract class _ZfaLinkBase<T> implements ZfaLink<T> {
  _ZfaLinkBase(this._decoder, {StreamBackpressurePolicy? backpressure})
    : _backpressure = backpressure {
    if (backpressure != null) {
      _buffer = ZfaBackpressureBuffer<ZorphyPatch<T>>(backpressure);
    }
    _controller = StreamController<ZorphyPatch<T>>(
      onPause: () => _paused = Completer<void>(),
      onResume: () {
        _paused?.complete();
        _paused = null;
      },
    );
  }

  final ZfaPatchDecoder<T> _decoder;
  final StreamBackpressurePolicy? _backpressure;
  late final StreamController<ZorphyPatch<T>> _controller;
  Completer<void>? _paused;
  ZfaBackpressureBuffer<ZorphyPatch<T>>? _buffer;
  bool _closed = false;

  @override
  Stream<ZorphyPatch<T>> get patches => _controller.stream;

  @override
  Future<void> send(ZorphyPatch<T> patch) async {
    if (_closed) return;
    final gate = _paused;
    if (gate != null) await gate.future;
    // `close()` may have run while this send was parked on the backpressure
    // gate; re-check so a frame is never written to a disposed transport.
    if (_closed) return;
    await _writeFrame(patch.toWire());
  }

  @override
  Future<void> close() async {
    if (_closed) return;
    _closed = true;
    // Release any send parked on the backpressure gate: its `onResume` may
    // never fire once the stream is closed, so completing the gate here lets
    // the suspended send re-check `_closed` and no-op instead of hanging.
    _paused?.complete();
    _paused = null;
    await _dispose();
    // Flush any values still held by the overflow buffer, in order, before the
    // stream completes: a drop policy's surviving window is delivered on close.
    // A fail-on-overflow buffer already errored the stream, so it is not flushed.
    final buffer = _buffer;
    if (buffer != null && !buffer.overflowed) {
      for (final ZorphyPatch<T> patch in buffer.drain()) {
        _controller.add(patch);
      }
    }
    // Complete the incoming stream. Its close future is intentionally not
    // awaited: a single-subscription controller with no listener never drains
    // the done event, so awaiting it would hang a sender-side close. A
    // consumer that is listening gets the done on the next microtask.
    _controller.close();
  }

  /// Feeds one received frame into the stream.
  ///
  /// A frame is either an already-decoded wire map (loopback, isolate) or a
  /// raw JSON line (socket); both are decoded here. A frame that does not
  /// decode becomes a typed [AppFailure] on the stream rather than a raw cast
  /// or parse error crossing the boundary (AGENTS.md rule 4).
  ///
  /// When a [StreamBackpressurePolicy] was supplied, a frame arriving while the
  /// buffer is full is bounded by the policy: drop-oldest / drop-latest trim
  /// the buffer, and fail-on-overflow surfaces a typed [AppFailure] instead of
  /// buffering without bound.
  void receive(Object? wire) {
    // A fail-on-overflow trip closes the controller but leaves [_closed] false;
    // a frame arriving after that (socket/isolate) — or a `send` after overflow
    // on loopback — must not re-enter decode/addError on the closed controller,
    // whose StateError would be caught below and re-added, escaping uncaught.
    if (_closed || _controller.isClosed) return;
    try {
      final Object? decoded;
      if (wire is String) {
        decoded = jsonDecode(wire);
      } else if (wire is List<int>) {
        // Raw socket bytes are decoded inside this guard so invalid UTF-8
        // becomes a typed [AppFailure] on the stream rather than a raw
        // `FormatException` escaping the listener (AGENTS.md rule 4).
        decoded = jsonDecode(utf8.decode(wire));
      } else {
        decoded = wire;
      }
      final ZorphyPatch<T> patch = _decoder(
        (decoded as Map).cast<String, Object?>(),
      );
      final policy = _backpressure;
      if (policy == null) {
        _controller.add(patch);
        return;
      }
      final buffer = _buffer!;
      buffer.add(patch);
      if (buffer.overflowed) {
        _controller.addError(
          AppFailure.interrupted(message: 'link backpressure overflow'),
        );
        _controller.close();
      }
    } on Object catch (error, stackTrace) {
      _controller.addError(AppFailure.from(error, stackTrace));
    }
  }

  /// Writes one wire frame to the underlying transport.
  Future<void> _writeFrame(Map<String, Object?> frame);

  /// Releases the underlying transport.
  Future<void> _dispose();
}

/// An in-memory [ZfaLink] that loops every sent frame back on its own
/// [patches] stream — the same-isolate transport.
final class LoopbackZfaLink<T> extends _ZfaLinkBase<T> {
  /// Creates a loopback link that decodes incoming frames through [decoder].
  ///
  /// When [backpressure] is given, a producer that outruns the consumer is
  /// bounded by the policy rather than buffering without bound.
  LoopbackZfaLink(super.decoder, {super.backpressure});

  @override
  Future<void> _writeFrame(Map<String, Object?> frame) async => receive(frame);

  @override
  Future<void> _dispose() async {}
}

/// An [ZfaLink] over a pair of isolate ports (ZFC-011).
final class IsolateZfaLink<T> extends _ZfaLinkBase<T> {
  /// Creates a link that sends on [outgoing] and receives on [incoming],
  /// decoding frames through [decoder].
  ///
  /// When [backpressure] is given, a producer that outruns the consumer is
  /// bounded by the policy rather than buffering without bound.
  IsolateZfaLink({
    required SendPort outgoing,
    required ReceivePort incoming,
    required ZfaPatchDecoder<T> decoder,
    StreamBackpressurePolicy? backpressure,
  }) : _outgoing = outgoing,
       super(decoder, backpressure: backpressure) {
    _subscription = incoming.listen(receive);
  }

  final SendPort _outgoing;
  late final StreamSubscription<Object?> _subscription;

  @override
  Future<void> _writeFrame(Map<String, Object?> frame) async =>
      _outgoing.send(frame);

  @override
  Future<void> _dispose() async => _subscription.cancel();
}

/// A [ZfaLink] over a `dart:io` socket — the cross-process transport (ZFC-011).
final class SocketZfaLink<T> extends _ZfaLinkBase<T> {
  /// Creates a link over [socket], decoding frames through [decoder].
  ///
  /// Frames are newline-delimited JSON: each sent patch is one JSON line, and
  /// the receiver splits its byte stream on the newline so a frame that spans
  /// several reads is reassembled before it is decoded.
  ///
  /// When [backpressure] is given, a producer that outruns the consumer is
  /// bounded by the policy rather than buffering without bound.
  SocketZfaLink({
    required Socket socket,
    required ZfaPatchDecoder<T> decoder,
    StreamBackpressurePolicy? backpressure,
  }) : _socket = socket,
       super(decoder, backpressure: backpressure) {
    final buffer = <int>[];
    _subscription = socket.listen((List<int> chunk) {
      buffer.addAll(chunk);
      var newline = buffer.indexOf(10);
      while (newline >= 0) {
        final line = buffer.sublist(0, newline);
        buffer.removeRange(0, newline + 1);
        // Hand the raw line bytes to the guarded `receive`, which decodes
        // UTF-8 inside its try/catch so a malformed frame surfaces as an
        // `AppFailure` rather than throwing from this listener.
        receive(line);
        newline = buffer.indexOf(10);
      }
      // A peer that never sends a newline would grow `buffer` without bound;
      // cap the reassembly buffer and tear the link down instead.
      if (buffer.length > _maxFrameBytes) {
        buffer.clear();
        _controller.addError(
          AppFailure.from(
            StateError('incoming frame exceeds $_maxFrameBytes bytes'),
            StackTrace.current,
          ),
        );
        close();
      }
    });
  }

  /// The largest reassembly buffer a single newline-delimited frame may reach
  /// before the link is torn down (1 MiB).
  static const int _maxFrameBytes = 1 << 20;

  final Socket _socket;
  late final StreamSubscription<List<int>> _subscription;

  @override
  Future<void> _writeFrame(Map<String, Object?> frame) async {
    _socket.add(utf8.encode('${jsonEncode(frame)}\n'));
    await _socket.flush();
  }

  @override
  Future<void> _dispose() async {
    await _subscription.cancel();
    _socket.destroy();
  }
}
