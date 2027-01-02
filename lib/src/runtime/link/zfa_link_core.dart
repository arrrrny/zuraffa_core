import 'dart:async';
import 'dart:convert';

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
///   transport-specific: wire links (`SocketZfaLink`/`IsolateZfaLink`) pause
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
/// how it writes a frame ([writeFrame]), how it pauses/resumes its source
/// ([onPauseInput]/[onResumeInput]) and how it releases its resource
/// ([disposeTransport]).
///
/// **Backpressure policy.** Supply a [StreamBackpressurePolicy] when a consumer
/// cannot keep up; without one the incoming stream buffers without bound while
/// the consumer is paused for the loopback link (which arms a send gate), while
/// wire links pause their transport subscription instead and never block
/// [send].
abstract class ZfaLinkBase<T> implements ZfaLink<T> {
  ZfaLinkBase(this._decoder, {this._backpressure}) {
    _controller = StreamController<ZorphyPatch<T>>(
      // Pausing the consumer runs the transport hooks: the loopback link arms
      // the send gate (InMemoryZfaLink), a wire link pauses its transport
      // subscription instead (SocketZfaLink/IsolateZfaLink), so a paused
      // consumer never blocks the sender.
      onPause: onPauseInput,
      onResume: onResumeInput,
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

  /// Whether [close] has started tearing this link down.
  @protected
  bool get isClosed => _closed;

  /// The incoming patch stream controller for transport subclasses.
  @protected
  StreamController<ZorphyPatch<T>> get controller => _controller;

  /// Pauses the incoming transport when the consumer pauses [patches].
  ///
  /// Implemented per transport: the loopback link arms the send gate, a wire
  /// link pauses its subscription so the source stops buffering without bound.
  @protected
  void onPauseInput();

  /// Resumes the incoming transport after the consumer resumed [patches].
  /// Implemented per transport.
  @protected
  void onResumeInput();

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
    await writeFrame(patch.toWire());
  }

  /// Closes the link once: concurrent callers await the same teardown future
  /// instead of returning before [disposeTransport] completes.
  @override
  Future<void> close() => _closing ??= _closeOnce();

  Future<void> _closeOnce() async {
    _closed = true;
    // Release any send parked on the backpressure gate: its `onResume` may
    // never fire once the stream is closed, so completing the gate here lets
    // the suspended send re-check `_closed` and no-op instead of hanging.
    _paused?.complete();
    _paused = null;
    await disposeTransport();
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
  @protected
  Future<void> writeFrame(Map<String, Object?> frame);

  /// Releases the underlying transport.
  @protected
  Future<void> disposeTransport();
}

/// An in-memory [ZfaLink] that loops every sent frame back on its own
/// [patches] stream — the same-isolate transport.
final class InMemoryZfaLink<T> extends ZfaLinkBase<T> {
  /// Creates a loopback link that decodes incoming frames through [decoder],
  /// bounding their delivery with [backpressure] when given.
  InMemoryZfaLink(super.decoder, {super.backpressure});

  @override
  void onPauseInput() => _paused ??= Completer<void>();

  @override
  void onResumeInput() {
    _paused?.complete();
    _paused = null;
  }

  @override
  Future<void> writeFrame(Map<String, Object?> frame) async => receive(frame);

  @override
  Future<void> disposeTransport() async {}
}
