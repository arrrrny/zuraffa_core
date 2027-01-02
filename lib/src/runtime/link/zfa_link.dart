import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:isolate';

import '../failure/app_failure.dart';
import '../usecase/zfa_usecase.dart';
import 'zfa_link_core.dart';

export 'zfa_link_core.dart';

/// A [ZfaLink] over a pair of isolate ports (ZFC-011).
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
  Future<void> writeFrame(Map<String, Object?> frame) async =>
      _outgoing.send(frame);

  @override
  void onPauseInput() {
    _subscription.pause();
  }

  @override
  void onResumeInput() {
    _subscription.resume();
  }

  @override
  Future<void> disposeTransport() async => _subscription.cancel();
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
        if (!isClosed) {
          controller.addError(AppFailure.from(error, stackTrace));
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

  /// How long [disposeTransport] waits for the write chain to drain before it
  /// gives up and destroys the socket.
  static const Duration _writeDrainTimeout = Duration(seconds: 5);

  final Socket _socket;
  late final StreamSubscription<List<int>> _subscription;

  /// Serializes frame writes: `Socket.flush()` may not run concurrently with
  /// itself (it throws a `StateError`), so each write waits for the previous
  /// one to settle. A failed write does not poison the chain for later sends.
  Future<void> _writeChain = Future<void>.value();

  @override
  Future<void> writeFrame(Map<String, Object?> frame) {
    final write = _writeChain.then((_) async {
      // `close()` may have run while this write queued behind an in-flight
      // flush: a send after close is a no-op, not a write to a destroyed
      // socket that would fail its caller.
      if (isClosed) return;
      _socket.add(utf8.encode('${jsonEncode(frame)}\n'));
      await _socket.flush();
    });
    _writeChain = write.then<void>((_) {}, onError: (Object _) {});
    return write;
  }

  @override
  void onPauseInput() {
    _subscription.pause();
  }

  @override
  void onResumeInput() {
    _subscription.resume();
  }

  /// Drops the oversized bytes and tears the link down with the typed
  /// failure on `patches`.
  void _failFrameTooLarge(List<int> buffer) {
    // A frame still arriving after teardown must not write to the closed
    // controller (that would throw `StateError`); the link is already down.
    if (isClosed) return;
    buffer.clear();
    controller.addError(
      AppFailure.from(
        StateError('incoming frame exceeds $_maxFrameBytes bytes'),
        StackTrace.current,
      ),
    );
    unawaited(close());
  }

  @override
  Future<void> disposeTransport() async {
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
