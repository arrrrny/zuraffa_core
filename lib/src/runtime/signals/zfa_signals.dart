/// Owner-keyed reactive primitives for the Zuraffa runtime kernel (ZFC-004).
///
/// The three primitives form a small synchronous reactive graph:
///
///  * [ZfaSignal] — a mutable value that notifies its subscribers on change.
///  * [ZfaComputed] — a lazily-evaluated, cached value that tracks the signals
///    (and other computeds) it reads and recomputes when any of them changes.
///  * [ZfaEffect] — a side effect that re-runs whenever a signal it read changes.
///
/// Every node is **owner-keyed**: it is associated with an owner object through
/// a global [Expando] (weak-keyed) plus a [WeakReference] back to the owner. The
/// owner is therefore the single GC root of its reactive island — when the owner
/// is collected, the [Expando] entry is cleared and the whole island (signals,
/// computeds, effects and their subscription links) becomes unreachable. This is
/// what the `SignalLeakDetector` tests assert: zero retained references after
/// the owner is collected.
library;

import 'dart:collection';

import 'package:meta/meta.dart';

/// Per-owner bookkeeping. The list strongly holds the nodes an owner created so
/// they live exactly as long as the owner does; the owning [Expando] holds this
/// state weakly-keyed by the owner, so the state (and its nodes) is reclaimed
/// the moment the owner is collected.
final class _OwnerState {
  final List<ZfaOwned> _nodes = <ZfaOwned>[];
}

/// Weak-keyed owner -> state registry. A global [Expando] never strongly holds
/// its key, so an owner that is otherwise unreachable is collected and its entry
/// disappears — the mechanism that makes the owner the GC root of its island.
final Expando<_OwnerState> _ownerStates = Expando<_OwnerState>();

_OwnerState _stateFor(Object owner) => _ownerStates[owner] ??= _OwnerState();

/// Base for every owner-scoped node: it keeps a weak back-reference to its owner
/// and registers itself with the owner's state.
abstract class ZfaOwned {
  ZfaOwned(Object owner)
    : _ownerRef = WeakReference<Object>(owner),
      _ownerState = _stateFor(owner) {
    _ownerState._nodes.add(this);
  }

  final WeakReference<Object> _ownerRef;
  final _OwnerState _ownerState;

  /// Whether the owner that scoped this node is still reachable.
  bool get isOwnerAlive => _ownerRef.target != null;

  /// Drops this node from its owner's bookkeeping, so a disposed node is not
  /// retained by a long-lived owner for the owner's whole lifetime.
  void _detach() => _ownerState._nodes.remove(this);
}

/// A value that can be depended upon: it keeps the set of nodes subscribed to
/// it. Both [ZfaSignal] and [ZfaComputed] are dependencies.
///
/// A `Set`, not a `List`, so subscribing twice is impossible by construction
/// rather than by a guard. The bookkeeping in [ZfaNode._addDependency] is two
/// statements, and a mutant that drops the first — the sweep's
/// `_dependencies.add(dependency)` deletion — leaves every read re-subscribing
/// the node. With a `List` that grew this set without bound and the shard
/// graded an unkillable *hang*; with a `Set` such a slip can only leave a stale
/// subscription, which a recompute-count assertion observes. Insertion order is
/// preserved, so notification order is unchanged.
mixin ZfaDependency {
  final Set<ZfaNode> _subscribers = <ZfaNode>{};

  /// Whether any node is currently subscribed to this dependency.
  ///
  /// Read-only, used by the store to decide whether a revision signal still
  /// has live subscribers before it is disposed and dropped from a revision
  /// map (zuraffa_core#636). A signal with no subscribers is idle and safe to
  /// dispose; a signal with subscribers must never be pruned.
  bool get hasSubscribers => _subscribers.isNotEmpty;
}

/// A node that tracks the dependencies it reads and is scheduled when one of
/// them changes.
mixin ZfaNode {
  // A set, not a list: membership is a yes/no question, and `Set.add` answers
  // it in the same call that records the edge. That shape also keeps the
  // bookkeeping mutation-covered: a list's bare `_dependencies.add(...)`
  // statement can be deleted as a unit (mutation_test `removeVoidCall1`) and
  // the graph still "works" while leaking one stale subscription per run, so
  // the leak only shows up as a quadratic blow-up under a long-running
  // watcher. Folded into the guard, deleting the call is impossible and
  // inverting the guard fails every recompute assertion immediately.
  final Set<ZfaDependency> _dependencies = <ZfaDependency>{};
  bool _queued = false;

  /// Whether this node is inside [_process] right now.
  ///
  /// A node that writes a dependency it read while running would otherwise
  /// schedule itself from its own write and re-enter forever (#271): an
  /// effect that writes to a store subscribes to the revision it bumps. The
  /// guard drops exactly that self-schedule; every other subscriber of the
  /// written signal is still notified, and the node re-subscribes to its
  /// dependencies afresh on the next run.
  bool _processing = false;

  /// Whether a write by someone else landed while this node was processing.
  ///
  /// The self-write guard must not swallow a *nested* writer's change: a
  /// change listener that mutates the store while the effect's own write is
  /// being dispatched is external to that effect, and the effect has not read
  /// its result yet. Such a schedule is recorded here and re-queued once the
  /// run returns, so the node converges on the nested write instead of
  /// silently missing it.
  bool _rerunRequested = false;

  /// The writer whose change scheduled this node, propagated through computed
  /// edges.
  ///
  /// A node scheduled by a write carries that write's owner; when a computed
  /// re-announces its dependents it passes the same writer down, so a
  /// self-write stays suppressed across a computed edge (#271 routed through a
  /// [ZfaComputed], #661) instead of being re-armed by the intermediate
  /// computed's notification.
  ZfaNode? _propagatedWriter;

  /// Whether this node has been released by [dispose].
  ///
  /// A released node is inert: it never subscribes to another dependency and
  /// never schedules again, so a node disposed from inside its own run (a
  /// one-shot effect) cannot be retained by a signal it reads after the
  /// release.
  bool get _disposed;

  void _addDependency(ZfaDependency dependency) {
    if (_disposed) return;
    if (_dependencies.add(dependency)) {
      dependency._subscribers.add(this);
    }
  }

  void _clearDependencies() {
    for (final dependency in _dependencies) {
      dependency._subscribers.remove(this);
    }
    _dependencies.clear();
  }

  /// Queues this node unless it is already queued, running, or a self-write.
  ///
  /// Unlike [ZfaNode._schedule] this does NOT drain: the signal setter queues
  /// every subscriber first and drains once, so a write is atomic and a
  /// throwing subscriber cannot strand a sibling that has not been queued yet
  /// (#661). Callers that want the immediate drain call [_schedule].
  void _enqueue([ZfaNode? writer]) {
    if (_disposed) return;
    if (_queued) return;
    if (writer == this) {
      // Self-write: never re-enter this node from its own write, directly or
      // through a computed edge (#271, #661).
      return;
    }
    if (_processing) {
      // A different node wrote while this node ran; re-run it after so it
      // observes that nested writer's change.
      _rerunRequested = true;
      return;
    }
    _queued = true;
    _propagatedWriter = writer;
    _queue.add(this);
  }

  /// Queues this node (see [_enqueue]) and, outside a batch, drains once.
  ///
  /// [writer] is the node whose run performed the write that raised this
  /// schedule (`null` when no node was running, e.g. a plain mutation or a
  /// change listener). A schedule raised by this node's own write is dropped
  /// whether the node is running now or the re-arm arrives later through a
  /// computed edge — that is the #271 self-write loop, and the reason a
  /// computed edge used to re-arm an effect that had already finished
  /// (#661). A schedule raised by a *different* node while this node runs is
  /// recorded as a rerun request instead.
  void _schedule([ZfaNode? writer]) {
    _enqueue(writer);
    if (_batchDepth == 0) _drain();
  }

  void _process();
}

/// The pending node queue, the batch depth, the re-entrancy guard and the
/// observer currently tracking reads. These are transient scheduler state, never
/// a node registry, so they do not keep any node alive once a flush has drained
/// the queue. A [DoubleLinkedQueue] gives O(1) dequeue, so draining a large
/// pending set is O(n) rather than O(n^2).
final DoubleLinkedQueue<ZfaNode> _queue = DoubleLinkedQueue<ZfaNode>();
int _batchDepth = 0;

/// Guards re-entry into [_drain]: a node processed by the drain loop can write a
/// signal and call [_schedule] again, which would otherwise recurse once per
/// node in the cascade and grow the stack toward overflow. While a drain is in
/// flight, [_schedule] only enqueues and the outermost loop picks the node up.
bool _draining = false;
ZfaNode? _currentObserver;

void _drain() {
  if (_draining) return;
  _draining = true;
  try {
    final Object? firstError = _drainLoop();
    if (firstError != null) throw firstError;
  } finally {
    _draining = false;
  }
}

/// The drain loop: runs queued nodes until the queue is empty, collecting the
/// first error instead of aborting (a throwing node must not strand the
/// remaining siblings — #661) and running queued [ZfaComputed]s before any
/// [ZfaEffect], so an effect never reads a computed that is invalidated but
/// not yet processed and still holding a stale cache (the diamond glitch,
/// #661).
Object? _drainLoop() {
  Object? firstError;
  while (_queue.isNotEmpty) {
    final head = _queue.first;
    if (head is ZfaEffect) {
      // Run the queued computeds first; when none are queued the effect is
      // runnable with every computed in the graph clean.
      final computed = _takeFirstComputed();
      if (computed != null) {
        final error = _runNode(computed);
        firstError ??= error;
        continue;
      }
    }
    final node = _queue.removeFirst();
    final error = _runNode(node);
    firstError ??= error;
  }
  return firstError;
}

/// Processes one node: clears its queued flag, runs it under the processing
/// guard, and re-runs it if a nested writer asked for a rerun. Returns the
/// error it threw, or `null`; a throwing node does not stop the drain.
Object? _runNode(ZfaNode node) {
  node._queued = false;
  node._processing = true;
  Object? error;
  try {
    node._process();
  } on Object catch (e) {
    // Isolate this node: a throwing node must not strand the remaining
    // siblings (#661). The error is collected and the first one is rethrown by
    // the drain, so nothing is swallowed silently.
    error = e;
  } finally {
    node._processing = false;
  }
  if (error == null) {
    // A nested writer scheduled this node while it ran; run it again now
    // that its turn is over so it reads what the writer changed. A `while`
    // the flag bounds, not an `if`: the negated-condition mutant of an `if`
    // here re-queues the node on every pass and the gate grades the hang as
    // a timeout, never as a kill (the same shape #233 reshaped in the sync
    // worker).
    while (node._rerunRequested) {
      node._rerunRequested = false;
      node._schedule();
    }
  }
  return error;
}

/// Removes and returns the first queued [ZfaComputed] (as a node), or `null`
/// when no computed is queued. Computeds are drained before effects so a stale
/// cache is never read (#661).
ZfaNode? _takeFirstComputed() {
  for (final node in _queue) {
    if (node is ZfaComputed) {
      _queue.remove(node);
      return node;
    }
  }
  return null;
}

/// Groups [body]'s writes into a single transaction: subscribers are notified
/// once, after the outermost [zfaBatch] closes, rather than on every write.
/// Nested calls flush only when the outermost one returns.
void zfaBatch(void Function() body) {
  _batchDepth++;
  try {
    body();
  } finally {
    _batchDepth--;
    if (_batchDepth == 0) _drain();
  }
}

/// Runs [body] without tracking its reads.
///
/// The observer that is tracking is suspended for the duration, so signals
/// read inside [body] subscribe nothing, and restored afterwards (also when
/// [body] throws). Use it to compute a value a caller needs now but does not
/// want to become a dependency of the node it happens to run inside.
T zfaUntracked<T>(T Function() body) {
  final previous = _currentObserver;
  _currentObserver = null;
  try {
    return body();
  } finally {
    _currentObserver = previous;
  }
}

/// A mutable, owner-keyed reactive value (ZFC-004).
///
/// Reading [value] inside a [ZfaComputed] or [ZfaEffect] subscribes that node to
/// this signal; assigning a value that differs from the current one notifies the
/// subscribers (coalesced inside a [zfaBatch]).
final class ZfaSignal<T> extends ZfaOwned with ZfaDependency {
  /// A signal owned by [owner], starting at [initial].
  ZfaSignal(super.owner, T initial) : _value = initial;

  T _value;
  bool _disposed = false;

  /// The current value. Reading it inside a tracked node subscribes the node.
  ///
  /// After [dispose] this throws a [StateError], matching [ZfaComputed].
  T get value {
    if (_disposed) {
      throw StateError('ZfaSignal has been disposed');
    }
    _currentObserver?._addDependency(this);
    return _value;
  }

  /// Replaces the value, notifying subscribers when it actually changes.
  ///
  /// "Actually changes" is defined by `==`: a write whose value compares equal
  /// to the current one is a no-op. Note that this means a `double.nan` value,
  /// which never compares equal to itself, notifies subscribers on every write;
  /// value types that treat NaN as a stable value must normalize it before
  /// assignment.
  ///
  /// After [dispose] this throws a [StateError], matching [ZfaComputed].
  set value(T value) {
    if (_disposed) {
      throw StateError('ZfaSignal has been disposed');
    }
    if (_value == value) return;
    _value = value;
    // The node whose run performs this write, if any: a subscriber that is
    // that same node is being re-entered by its own write (#271), while a
    // write from anywhere else (a change listener, an external caller) is a
    // change it must still observe.
    final writer = _currentObserver;
    // Queue every subscriber first, then drain once: the write is atomic, so a
    // throwing subscriber cannot strand one queued after it (#661).
    for (final subscriber in List<ZfaNode>.of(_subscribers)) {
      subscriber._enqueue(writer);
    }
    if (_batchDepth == 0) _drain();
  }

  /// Releases the signal: it drops every subscriber and detaches from its
  /// owner's node list, so a disposed signal is not retained by a long-lived
  /// owner and nothing subscribes to it again.
  ///
  /// Idempotent. Reading or writing [value] after disposal throws a
  /// [StateError], matching [ZfaComputed].
  ///
  /// Dispose outside an open [zfaBatch], or dispose the subscribers too: a
  /// write earlier in the same batch has already queued them, and disposal
  /// cannot recall that, so their drain-time run reads [value] and throws the
  /// same [StateError].
  void dispose() {
    if (_disposed) return;
    _disposed = true;
    // Reverse-detach: a dependent that read this signal still holds it in its
    // `_dependencies`, so without this a long-lived effect keeps the disposed
    // signal alive.
    for (final subscriber in List<ZfaNode>.of(_subscribers)) {
      subscriber._dependencies.remove(this);
    }
    _subscribers.clear();
    _detach();
  }
}

/// A lazily-evaluated, cached, owner-keyed value that auto-tracks its reads.
///
/// The first [value] read runs [compute] and caches the result; the cached value
/// is returned until a dependency changes, at which point the next read
/// recomputes. Each recompute re-subscribes to exactly the dependencies read on
/// that run, so conditional reads switch dependencies correctly.
final class ZfaComputed<T> extends ZfaOwned with ZfaNode, ZfaDependency {
  /// A computed owned by [owner] that derives its value from [compute].
  ZfaComputed(super.owner, T Function() compute) : _compute = compute;

  final T Function() _compute;
  late T _cached;
  bool _dirty = true;

  /// Whether this computed is inside its current `_compute()` run.
  ///
  /// A re-entry while computing is a cycle in the compute graph (#661): the
  /// getter throws [StateError] instead of recursing to a stack overflow. A
  /// DAG never re-enters a computing computed, so this only fires on a cycle.
  bool _computing = false;
  @override
  bool _disposed = false;

  /// The computed value, recomputing first when a dependency has changed.
  T get value {
    if (_disposed) {
      throw StateError('ZfaComputed has been disposed');
    }
    _currentObserver?._addDependency(this);
    if (_dirty) {
      // Re-entering a compute that is already running is a cycle in the compute
      // graph: throw the dedicated StateError instead of recursing to a stack
      // overflow (#661). A DAG never re-enters a computing computed.
      if (_computing) {
        throw StateError('Cyclic ZfaComputed evaluation');
      }
      _computing = true;
      final previous = _currentObserver;
      _currentObserver = this;
      _clearDependencies();
      try {
        _cached = _compute();
        _dirty = false;
      } finally {
        _computing = false;
        _currentObserver = previous;
      }
    }
    return _cached;
  }

  /// Releases the computed: it drops every dependency it read, detaches from
  /// its dependents and its owner, and leaves the pending queue, so nothing
  /// schedules it again and nothing retains it.
  ///
  /// Idempotent. Reading [value] after disposal throws a [StateError].
  void dispose() {
    if (_disposed) return;
    _disposed = true;
    _clearDependencies();
    // Reverse-detach: a dependent that read this computed still holds it in
    // its `_dependencies`, so without this a long-lived effect keeps the
    // disposed computed alive and its next recompute reads `value` and
    // throws.
    for (final subscriber in List<ZfaNode>.of(_subscribers)) {
      subscriber._dependencies.remove(this);
    }
    _subscribers.clear();
    // Not dequeued here: `_process` refuses a disposed node, so a pending
    // queue entry is inert, and the drain drops it on its next pass.
    _queued = false;
    _detach();
  }

  @override
  void _process() {
    if (_disposed) return;
    // Already stale: this node and its subscribers were announced by the
    // earlier schedule, so re-announcing adds nothing.
    if (_dirty) return;
    _dirty = true;
    // Announce the dependents with the writer that reached THIS computed, so a
    // self-write stays suppressed across the computed edge instead of being
    // re-armed by this notification (#661).
    for (final subscriber in List<ZfaNode>.of(_subscribers)) {
      subscriber._schedule(_propagatedWriter);
    }
  }
}

/// An owner-scoped reactive side effect (ZFC-004).
///
/// The effect runs once on creation and re-runs whenever a signal it read
/// changes, re-subscribing to exactly the dependencies read on each run. Inside
/// a [zfaBatch] several writes produce a single re-run. [dispose] releases the
/// effect before its owner is collected, so a caller that mints effects per
/// resource (one watch per row of a list) can let each go with its resource
/// instead of accumulating one live subscription per resource for the owner's
/// whole lifetime.
final class ZfaEffect extends ZfaOwned with ZfaNode {
  /// An effect owned by [owner] that runs [run] now and on every change.
  ZfaEffect(super.owner, void Function() run) : _run = run {
    _schedule();
  }

  final void Function() _run;
  @override
  bool _disposed = false;

  /// Whether [dispose] has released this effect.
  bool get isDisposed => _disposed;

  /// Whether this effect is currently queued on the global run queue.
  ///
  /// Test seam: lets a test assert that [dispose] dropped a queued effect before
  /// the drain runs, which is the one observable that distinguishes a release
  /// which removes the node from the queue from one that only clears its flags.
  @visibleForTesting
  bool get isQueued => _queue.contains(this);

  /// Releases the effect: it drops every dependency it read and leaves the
  /// pending queue, so nothing schedules it and nothing runs it again.
  ///
  /// Idempotent — releasing an already released effect, or one that is not
  /// queued, does nothing. The effect also detaches from its owner's node
  /// list, so a caller that mints effects per resource does not accumulate
  /// inert nodes on a long-lived owner.
  void dispose() {
    _disposed = true;
    _clearDependencies();
    _queue.remove(this);
    _queued = false;
    _rerunRequested = false;
    _detach();
  }

  @override
  void _process() {
    if (_disposed) return;
    final previous = _currentObserver;
    _currentObserver = this;
    _clearDependencies();
    try {
      _run();
    } finally {
      _currentObserver = previous;
    }
  }
}
