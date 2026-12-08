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

/// Per-owner bookkeeping. The list strongly holds the nodes an owner created so
/// they live exactly as long as the owner does; the owning [Expando] holds this
/// state weakly-keyed by the owner, so the state (and its nodes) is reclaimed
/// the moment the owner is collected.
final class _OwnerState {
  final List<_Owned> _nodes = <_Owned>[];
}

/// Weak-keyed owner -> state registry. A global [Expando] never strongly holds
/// its key, so an owner that is otherwise unreachable is collected and its entry
/// disappears — the mechanism that makes the owner the GC root of its island.
final Expando<_OwnerState> _ownerStates = Expando<_OwnerState>();

_OwnerState _stateFor(Object owner) => _ownerStates[owner] ??= _OwnerState();

/// Base for every owner-scoped node: it keeps a weak back-reference to its owner
/// and registers itself with the owner's state.
abstract class _Owned {
  _Owned(Object owner) : _ownerRef = WeakReference<Object>(owner) {
    _stateFor(owner)._nodes.add(this);
  }

  final WeakReference<Object> _ownerRef;

  /// Whether the owner that scoped this node is still reachable.
  bool get isOwnerAlive => _ownerRef.target != null;
}

/// A value that can be depended upon: it keeps the list of nodes subscribed to
/// it. Both [ZfaSignal] and [ZfaComputed] are dependencies.
mixin _Dependency {
  final List<_Node> _subscribers = <_Node>[];
}

/// A node that tracks the dependencies it reads and is scheduled when one of
/// them changes.
mixin _Node {
  final List<_Dependency> _dependencies = <_Dependency>[];
  bool _queued = false;

  void _addDependency(_Dependency dependency) {
    if (!_dependencies.contains(dependency)) {
      _dependencies.add(dependency);
      dependency._subscribers.add(this);
    }
  }

  void _clearDependencies() {
    for (final dependency in _dependencies) {
      dependency._subscribers.remove(this);
    }
    _dependencies.clear();
  }

  void _schedule() {
    if (_queued) return;
    _queued = true;
    _queue.add(this);
    if (_batchDepth == 0) _drain();
  }

  void _process();
}

/// The pending node queue, the batch depth, the re-entrancy guard and the
/// observer currently tracking reads. These are transient scheduler state, never
/// a node registry, so they do not keep any node alive once a flush has drained
/// the queue. A [DoubleLinkedQueue] gives O(1) dequeue, so draining a large
/// pending set is O(n) rather than O(n^2).
final DoubleLinkedQueue<_Node> _queue = DoubleLinkedQueue<_Node>();
int _batchDepth = 0;

/// Guards re-entry into [_drain]: a node processed by the drain loop can write a
/// signal and call [_schedule] again, which would otherwise recurse once per
/// node in the cascade and grow the stack toward overflow. While a drain is in
/// flight, [_schedule] only enqueues and the outermost loop picks the node up.
bool _draining = false;
_Node? _currentObserver;

void _drain() {
  if (_draining) return;
  _draining = true;
  try {
    while (_queue.isNotEmpty) {
      final node = _queue.removeFirst();
      node._queued = false;
      node._process();
    }
  } finally {
    _draining = false;
  }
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

/// Releases [owner]'s reactive island: every signal, computed and effect the
/// owner created is dropped from the owner's node list, so those nodes become
/// collectible once the caller drops its own references to them.
///
/// This is the explicit counterpart of the owner being collected — an owner
/// that owns a whole island (a store, a controller) calls it to hand the nodes
/// back before the owner itself goes away. Existing subscription links are not
/// severed: a signal a caller still holds keeps notifying the nodes that still
/// read it. An owner that never minted a node has nothing to release, so
/// calling this for it is a no-op.
void zfaReleaseIsland(Object owner) {
  _ownerStates[owner]?._nodes.clear();
}

/// A mutable, owner-keyed reactive value (ZFC-004).
///
/// Reading [value] inside a [ZfaComputed] or [ZfaEffect] subscribes that node to
/// this signal; assigning a value that differs from the current one notifies the
/// subscribers (coalesced inside a [zfaBatch]).
final class ZfaSignal<T> extends _Owned with _Dependency {
  /// A signal owned by [owner], starting at [initial].
  ZfaSignal(super.owner, T initial) : _value = initial;

  T _value;

  /// The current value. Reading it inside a tracked node subscribes the node.
  T get value {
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
  set value(T value) {
    if (_value == value) return;
    _value = value;
    for (final subscriber in List<_Node>.of(_subscribers)) {
      subscriber._schedule();
    }
  }
}

/// A lazily-evaluated, cached, owner-keyed value that auto-tracks its reads.
///
/// The first [value] read runs [compute] and caches the result; the cached value
/// is returned until a dependency changes, at which point the next read
/// recomputes. Each recompute re-subscribes to exactly the dependencies read on
/// that run, so conditional reads switch dependencies correctly.
final class ZfaComputed<T> extends _Owned with _Node, _Dependency {
  /// A computed owned by [owner] that derives its value from [compute].
  ZfaComputed(super.owner, T Function() compute) : _compute = compute;

  final T Function() _compute;
  late T _cached;
  bool _dirty = true;

  /// The computed value, recomputing first when a dependency has changed.
  T get value {
    _currentObserver?._addDependency(this);
    if (_dirty) {
      final previous = _currentObserver;
      _currentObserver = this;
      _clearDependencies();
      try {
        _cached = _compute();
        _dirty = false;
      } finally {
        _currentObserver = previous;
      }
    }
    return _cached;
  }

  @override
  void _process() {
    if (_dirty) return;
    _dirty = true;
    for (final subscriber in List<_Node>.of(_subscribers)) {
      subscriber._schedule();
    }
  }
}

/// An owner-scoped reactive side effect (ZFC-004).
///
/// The effect runs once on creation and re-runs whenever a signal it read
/// changes, re-subscribing to exactly the dependencies read on each run. Inside
/// a [zfaBatch] several writes produce a single re-run.
final class ZfaEffect extends _Owned with _Node {
  /// An effect owned by [owner] that runs [run] now and on every change.
  ZfaEffect(super.owner, void Function() run) : _run = run {
    _schedule();
  }

  final void Function() _run;

  @override
  void _process() {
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
