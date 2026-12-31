import 'dart:async';

import 'package:meta/meta.dart';

import 'package:zuraffa_core/runtime.dart';

/// A hierarchical, cooperative cancellation signal (ZFC-003).
///
/// Cancellation is **cooperative**: [throwIfCancelled] is the explicit
/// checkpoint a caller places at an async boundary; nothing is aborted behind
/// the callee's back. A token is cancelled either directly through [cancel] or
/// because an ancestor was cancelled — cancellation propagates **down** the
/// tree to every descendant, never up.
///
/// A token is a single, mutable coordination primitive (like a [Completer]),
/// so it is intentionally **not** immutable and carries no `@immutable`
/// annotation; the value it coordinates is the cancellation state, observed
/// through [isCancelled].
///
/// Equality is **identity-based** (no `==`/`hashCode` override). This is the
/// correct semantic for a mutable coordination primitive: value-based equality
/// over `(isCancelled, reason)` would be unsound because two tokens that are
/// equal at one instant diverge the moment either is cancelled.
class CancellationToken {
  CancellationToken._({
    required this.parent,
    required bool cancelled,
    required this._reason,
  }) : _isCancelled = cancelled;

  /// A fresh, independent root token that is not cancelled.
  factory CancellationToken() =>
      CancellationToken._(parent: null, cancelled: false, reason: null);

  /// A child of [parent]. The child is born cancelled when the parent already
  /// is, so a subtree attached to a cancelled parent starts cancelled.
  ///
  /// The child is registered in [parent]'s descendant list unless the parent is
  /// already cancelled, so a later [parent.cancel] propagates down to it.
  factory CancellationToken.childOf(CancellationToken parent) {
    final child = CancellationToken._(
      parent: parent,
      cancelled: parent.isCancelled,
      reason: parent.isCancelled ? parent._reason : null,
    );
    if (!parent.isCancelled) {
      parent._children.add(child);
    }
    return child;
  }

  final CancellationToken? parent;

  bool _isCancelled;
  Object? _reason;
  final List<CancellationToken> _children = <CancellationToken>[];
  Completer<void>? _cancellation;
  final List<void Function()> _cancelListeners = <void Function()>[];

  /// Whether this token has been cancelled, directly or via an ancestor.
  bool get isCancelled => _isCancelled;

  /// The value passed to [cancel], or the ancestor's reason when cancelled
  /// through propagation; `null` when not cancelled or cancelled with no reason.
  Object? get reason => _reason;

  /// Fires [onCancel] exactly once, immediately if already cancelled.
  ///
  /// The returned future completes when cancellation reaches this token. The
  /// same future is shared by every read, and a Dart future may be awaited any
  /// number of times.
  Future<void> get onCancel {
    if (_isCancelled) return Future<void>.value();
    // One completer per token, not one per read: a hot path that reads
    // `onCancel` repeatedly must not allocate a future that is never released
    // until cancellation.
    return (_cancellation ??= Completer<void>()).future;
  }

  /// Registers [listener] to run exactly once when this token is cancelled,
  /// and returns a function that detaches it.
  ///
  /// Unlike [onCancel] — a future that can be awaited but never withdrawn —
  /// this registration is removable. A stream that attaches a cancellation
  /// callback for its own lifetime detaches it when it closes, so a
  /// long-lived parent token never accumulates listeners from short-lived
  /// streams.
  ///
  /// The returned detach is idempotent and safe to call at any time: calling
  /// it twice, calling it after [cancel] already ran the listener, or calling
  /// it on a registration that has already been detached all leave the token
  /// in the same state and never fire [listener] again. A listener detached
  /// before [cancel] never runs; a listener registered on an already-cancelled
  /// token runs immediately and its detach is a no-op, matching [onCancel]'s
  /// immediate completion.
  void Function() addCancelListener(void Function() listener) {
    if (_isCancelled) {
      listener();
      return () {};
    }
    _cancelListeners.add(listener);
    // One flag per registration: the detach is idempotent for THIS
    // registration, so a double detach cannot remove a duplicate registration
    // of the same listener that belongs to someone else (issue #685).
    var detached = false;
    return () {
      if (detached) return;
      detached = true;
      _cancelListeners.remove(listener);
    };
  }

  /// The number of detachable cancellation listeners currently attached.
  ///
  /// A probe for tests that prove a stream detaches its listener when it
  /// closes; production code has no reason to read it.
  @visibleForTesting
  int get cancelListenerCount => _cancelListeners.length;

  /// Cancels this token and every descendant, notifying listeners.
  ///
  /// Idempotent: the first [reason] wins and later calls are no-ops. A child
  /// cancelled directly is unaffected by a later ancestor [reason] change.
  void cancel([Object? reason]) {
    if (_isCancelled) return;
    _cancelSelf(reason);
  }

  void _cancelSelf(Object? reason) {
    _isCancelled = true;
    _reason = reason;
    final cancellation = _cancellation;
    if (cancellation != null && !cancellation.isCompleted) {
      cancellation.complete();
    }
    _cancellation = null;
    // A listener may detach itself (or another) while it runs, so iterate a
    // snapshot and clear the registry first: the removal never mutates the
    // list being walked.
    final listeners = List<void Function()>.of(_cancelListeners);
    _cancelListeners.clear();
    for (final listener in listeners) {
      // One throwing listener must not abort cancellation of the token's other
      // listeners or of its descendants.
      try {
        listener();
      } on Object catch (error, stackTrace) {
        Zone.current.handleUncaughtError(error, stackTrace);
      }
    }
    // The descendants are cancelled through their own guarded entry point, and
    // each detaches from this token as it goes: a cancelled subtree is no
    // longer retained by its parent.
    detach();
    final children = List<CancellationToken>.of(_children);
    _children.clear();
    for (final child in children) {
      child._cancelSelf(reason);
    }
  }

  /// Throws the typed cancellation failure when cancelled; otherwise returns.
  ///
  /// This is the cooperative checkpoint: place it at an async boundary so a
  /// cancelled subtree unwinds with a [AppFailure] (AGENTS.md rule 4 — typed
  /// failures only), never a raw exception.
  void throwIfCancelled() {
    if (_isCancelled) {
      throw AppFailure.cancelled(
        message: _reason?.toString() ?? 'Operation cancelled',
      );
    }
  }

  /// A child token that is cancelled with this one. The child is registered so
  /// [cancel] reaches it; prefer [CancellationToken.childOf] at construction.
  CancellationToken newChild() => CancellationToken.childOf(this);

  /// Removes this child token from its [parent]'s descendant list so a
  /// short-lived child is not retained by a long-lived parent.
  ///
  /// Idempotent and safe on a root token or after cancellation.
  void detach() {
    parent?._children.remove(this);
  }
}
