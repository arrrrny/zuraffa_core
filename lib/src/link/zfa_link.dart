import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:isolate';

import 'package:zorphy_annotation/zorphy_annotation.dart';

import '../failure/app_failure.dart';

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
  _ZfaLinkBase(this._decoder) {
    _controller = StreamController<ZorphyPatch<T>>(
      onPause: () => _paused = Completer<void>(),
      onResume: () {
        _paused?.complete();
        _paused = null;
      },
    );
  }

  final ZfaPatchDecoder<T> _decoder;
  late final StreamController<ZorphyPatch<T>> _controller;
  Completer<void>? _paused;
  bool _closed = false;

  @override
  Stream<ZorphyPatch<T>> get patches => _controller.stream;

  @override
  Future<void> send(ZorphyPatch<T> patch) async {
    if (_closed) return;
    final gate = _paused;
    if (gate != null) await gate.future;
    await _writeFrame(patch.toWire());
  }

  @override
  Future<void> close() async {
    if (_closed) return;
    _closed = true;
    await _dispose();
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
  void receive(Object? wire) {
    try {
      final decoded = wire is String ? jsonDecode(wire) : wire;
      _controller.add(_decoder((decoded as Map).cast<String, Object?>()));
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
  LoopbackZfaLink(super.decoder);

  @override
  Future<void> _writeFrame(Map<String, Object?> frame) async => receive(frame);

  @override
  Future<void> _dispose() async {}
}

/// An [ZfaLink] over a pair of isolate ports (ZFC-011).
final class IsolateZfaLink<T> extends _ZfaLinkBase<T> {
  /// Creates a link that sends on [outgoing] and receives on [incoming],
  /// decoding frames through [decoder].
  IsolateZfaLink({
    required SendPort outgoing,
    required ReceivePort incoming,
    required ZfaPatchDecoder<T> decoder,
  }) : _outgoing = outgoing,
       super(decoder) {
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
  SocketZfaLink({required Socket socket, required ZfaPatchDecoder<T> decoder})
    : _socket = socket,
      super(decoder) {
    final buffer = <int>[];
    _subscription = socket.listen((List<int> chunk) {
      buffer.addAll(chunk);
      var newline = buffer.indexOf(10);
      while (newline >= 0) {
        final line = buffer.sublist(0, newline);
        buffer.removeRange(0, newline + 1);
        receive(utf8.decode(line));
        newline = buffer.indexOf(10);
      }
    });
  }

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
