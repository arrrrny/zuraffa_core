import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:isolate';

import 'package:zorphy_annotation/zorphy_annotation.dart';

import '../failure/app_failure.dart';
import '../usecase/zfa_usecase.dart';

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
/// - **Backpressure.** How a paused consumer propagates backpressure is
///   transport-specific: wire links ([SocketZfaLink]/[IsolateZfaLink]) pause
///   their transport subscription and never arm a send gate, so [send]
///   completes immediately while the consumer is paused; [InMemoryZfaLink]
///   arms a send gate, so a paused consumer does block [send] and a fast
///   producer is held back rather than buffering without bound. A transport
///   built with a [StreamBackpressurePolicy] is the exception: [patches] is
///   piped through the policy's own bounded buffer, the base pause gate never
///   fires, and [send] completes immediately — the policy bounds (and, per
///   its kind, drops or fails on) the buffered patches instead of holding the
///   producer back.
/// - **Close.** [close] completes [patches] and tears the transport down;
///   sending after close is a no-op and closing twice is a no-op.
///
/// This is an **interface**, not a `sealed` type: the Layer 3 link factory
/// (`zuraffa_codegen` #105) emits transports that `implements ZfaLink` from a
/// different library, which a `sealed` type forbids. It stays an `interface`
/// (not an open class) so an external type must implement the three members
/// rather than inherit the kernel's private transport base — the contract is
/// implementable across a library boundary, the base plumbing is not.
abstract interface class ZfaLink<T> {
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
///
/// [backpressure], when given, bounds the patches held for a consumer that
/// cannot keep up ([StreamBackpressurePolicy]); without one the incoming
/// stream buffers without bound while the consumer is paused for the loopback
/// link (which arms a send gate), while wire links pause their transport
/// subscription instead and never block [send].
abstract class ZfaLinkBase<T> implements ZfaLink<T> {
  ZfaLinkBase(this._decoder, {this._backpressure}) {
    _controller = StreamController<ZorphyPatch<T>>(
      // Pausing the consumer runs the transport hooks: the loopback link arms
      // the send gate (InMemoryZfaLink), a wire link pauses its transport
      // subscription instead (SocketZfaLink/IsolateZfaLink), so a paused
      // consumer never blocks the sender.
      onPause: _onPauseInput,
      onResume: _onResumeInput,
      // A cancelled consumer abandons the incoming stream. Release a send
      // parked on the pause gate, or it would wait forever for a resume that
      // can never arrive on a cancelled subscription.
      onCancel: _onCancelInput,
    );
  }

  final ZfaPatchDecoder<T> _decoder;
  final StreamBackpressurePolicy? _backpressure;
  late final StreamController<ZorphyPatch<T>> _controller;
  Completer<void>? _paused;
  bool _closed = false;
  Future<void>? _closing;

  /// Pauses the incoming transport when the consumer pauses [patches].
  ///
  /// Implemented per transport: the loopback link arms the send gate, a wire
  /// link pauses its subscription so the source stops buffering without bound.
  void _onPauseInput();

  /// Resumes the incoming transport after the consumer resumed [patches].
  /// Implemented per transport.
  void _onResumeInput();

  /// Releases a send parked on the send gate when the consumer cancels
  /// [patches]: the gate can never be resumed on a cancelled subscription.
  void _onCancelInput() {
    final gate = _paused;
    _paused = null;
    gate?.complete();
  }

  @override
  Stream<ZorphyPatch<T>> get patches {
    final policy = _backpressure;
    final stream = _controller.stream;
    // Single-listen: `_controller` is single-subscription, and with a policy
    // each access opens a fresh `policy.pipe(stream)` listen over it, so a
    // second access/listen throws `StateError`. Callers must obtain [patches]
    // once and listen once.
    return policy == null ? stream : policy.pipe(stream);
  }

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

  /// Closes the link once: concurrent callers await the same teardown future
  /// instead of returning before [_dispose] completes.
  @override
  Future<void> close() => _closing ??= _closeOnce();

  Future<void> _closeOnce() async {
    _closed = true;
    // Release any send parked on the backpressure gate: its `onResume` may
    // never fire once the stream is closed, so completing the gate here lets
    // the suspended send re-check `_closed` and no-op instead of hanging.
    _paused?.complete();
    _paused = null;
    await _dispose();
    // Complete the incoming stream. Its close future is intentionally not
    // awaited: a single-subscription controller with no listener never drains
    // the done event, so awaiting it would hang a sender-side close. A
    // consumer that is listening gets the done on the next microtask.
    unawaited(_controller.close());
  }

  /// Feeds one received frame into the stream.
  ///
  /// A frame is either an already-decoded wire map (loopback, isolate) or a
  /// raw JSON line (socket); both are decoded here. A frame that does not
  /// decode becomes a typed [AppFailure] on the stream rather than a raw cast
  /// or parse error crossing the boundary (AGENTS.md rule 4).
  void receive(Object? wire) {
    // Frames may still arrive from the transport after `close()` (a socket
    // reads one last chunk, an isolate port drains its queue): adding to a
    // closed controller throws, so a late frame is dropped.
    if (_closed) return;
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
      if (decoded is! Map<String, Object?>) {
        _controller.addError(
          AppFailure.boundaryViolation(
            message: 'incoming frame is not a JSON object with string keys',
            violations: <FieldViolation>[
              FieldViolation(
                path: '',
                expected: 'object',
                actual: decoded.runtimeType.toString(),
              ),
            ],
          ),
        );
        return;
      }
      _controller.add(_decoder(decoded));
    } on Object catch (error, stackTrace) {
      if (_closed) return;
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
final class InMemoryZfaLink<T> extends ZfaLinkBase<T> {
  /// Creates a loopback link that decodes incoming frames through [decoder],
  /// bounding their delivery with [backpressure] when given.
  InMemoryZfaLink(super.decoder, {super.backpressure});

  @override
  void _onPauseInput() => _paused ??= Completer<void>();

  @override
  void _onResumeInput() {
    _paused?.complete();
    _paused = null;
  }

  @override
  Future<void> _writeFrame(Map<String, Object?> frame) async => receive(frame);

  @override
  Future<void> _dispose() async {}
}

/// An [ZfaLink] over a pair of isolate ports (ZFC-011).
final class IsolateZfaLink<T> extends ZfaLinkBase<T> {
  /// Creates a link that sends on [_outgoing] and receives on [incoming],
  /// decoding frames through [decoder], bounding their delivery with
  /// [backpressure] when given.
  IsolateZfaLink({
    required this._outgoing,
    required ReceivePort incoming,
    required ZfaPatchDecoder<T> decoder,
    StreamBackpressurePolicy? backpressure,
  }) : super(decoder, backpressure: backpressure) {
    _subscription = incoming.listen(receive);
  }

  final SendPort _outgoing;
  late final StreamSubscription<Object?> _subscription;

  @override
  Future<void> _writeFrame(Map<String, Object?> frame) async =>
      _outgoing.send(frame);

  @override
  void _onPauseInput() {
    _subscription.pause();
  }

  @override
  void _onResumeInput() {
    _subscription.resume();
  }

  @override
  Future<void> _dispose() async => _subscription.cancel();
}

/// A [ZfaLink] over a `dart:io` socket — the cross-process transport (ZFC-011).
final class SocketZfaLink<T> extends ZfaLinkBase<T> {
  /// Creates a link over [socket], decoding frames through [decoder].
  ///
  /// Frames are newline-delimited JSON: each sent patch is one JSON line, and
  /// the receiver splits its byte stream on the newline so a frame that spans
  /// several reads is reassembled before it is decoded.
  SocketZfaLink({
    required Socket socket,
    required ZfaPatchDecoder<T> decoder,
    StreamBackpressurePolicy? backpressure,
  }) : _socket = socket,
       super(decoder, backpressure: backpressure) {
    final buffer = <int>[];
    // The first unconsumed byte: everything before it was already handed to
    // `receive`. Trimming the consumed prefix once per chunk (instead of once
    // per frame) keeps a dense chunk linear instead of quadratic.
    var start = 0;
    _subscription = socket.listen(
      (List<int> chunk) {
        buffer.addAll(chunk);
        var newline = buffer.indexOf(10, start);
        while (newline >= 0) {
          // Enforce the frame cap BEFORE decoding: a single multi-MB
          // newline-terminated frame must be rejected, not decoded.
          if (newline - start > _maxFrameBytes) {
            _failFrameTooLarge(buffer);
            return;
          }
          final line = buffer.sublist(start, newline);
          start = newline + 1;
          // Hand the raw line bytes to the guarded `receive`, which decodes
          // UTF-8 inside its try/catch so a malformed frame surfaces as an
          // `AppFailure` rather than throwing from this listener.
          receive(line);
          newline = buffer.indexOf(10, start);
        }
        if (start > 0) {
          buffer.removeRange(0, start);
          start = 0;
        }
        // A peer that never sends a newline would grow `buffer` without bound;
        // cap the reassembly buffer and tear the link down instead.
        if (buffer.length > _maxFrameBytes) {
          _failFrameTooLarge(buffer);
        }
      },
      // A socket error is a transport failure: surface it as the typed
      // failure on `patches`, then tear the link down.
      onError: (Object error, StackTrace stackTrace) {
        if (!_closed) {
          _controller.addError(AppFailure.from(error, stackTrace));
        }
        unawaited(close());
      },
      // The peer closing its end must complete `patches`: without this a
      // consumer waiting for the next patch would hang forever on a dead
      // socket.
      onDone: () => unawaited(close()),
      cancelOnError: true,
    );
  }

  /// The largest reassembly buffer a single newline-delimited frame may reach
  /// before the link is torn down (1 MiB).
  static const int _maxFrameBytes = 1 << 20;

  /// How long [_dispose] waits for the write chain to drain before it gives
  /// up and destroys the socket.
  static const Duration _writeDrainTimeout = Duration(seconds: 5);

  final Socket _socket;
  late final StreamSubscription<List<int>> _subscription;

  /// Serializes frame writes: `Socket.flush()` may not run concurrently with
  /// itself (it throws a `StateError`), so each write waits for the previous
  /// one to settle. A failed write does not poison the chain for later sends.
  Future<void> _writeChain = Future<void>.value();

  @override
  Future<void> _writeFrame(Map<String, Object?> frame) {
    final write = _writeChain.then((_) async {
      // `close()` may have run while this write queued behind an in-flight
      // flush: a send after close is a no-op, not a write to a destroyed
      // socket that would fail its caller.
      if (_closed) return;
      _socket.add(utf8.encode('${jsonEncode(frame)}\n'));
      await _socket.flush();
    });
    _writeChain = write.then<void>((_) {}, onError: (Object _) {});
    return write;
  }

  @override
  void _onPauseInput() {
    _subscription.pause();
  }

  @override
  void _onResumeInput() {
    _subscription.resume();
  }

  /// Drops the oversized bytes and tears the link down with the typed
  /// failure on `patches`.
  void _failFrameTooLarge(List<int> buffer) {
    // A frame still arriving after teardown must not write to the closed
    // controller (that would throw `StateError`); the link is already down.
    if (_closed) return;
    buffer.clear();
    _controller.addError(
      AppFailure.from(
        StateError('incoming frame exceeds $_maxFrameBytes bytes'),
        StackTrace.current,
      ),
    );
    unawaited(close());
  }

  @override
  Future<void> _dispose() async {
    await _subscription.cancel();
    // Drain the write chain before destroying the socket: a write already
    // queued behind an in-flight flush would otherwise run after `destroy()`
    // and fail, where the close contract promises a no-op. The chain swallows
    // write errors (their send callers already received them), so awaiting it
    // cannot throw here. The drain is bounded: a peer that stopped reading
    // blocks `flush()` forever, and `close()` must still complete.
    try {
      await _writeChain.timeout(_writeDrainTimeout);
    } on TimeoutException {
      // The peer is not reading; destroying the socket below releases the
      // blocked flush.
    }
    _socket.destroy();
  }
}
