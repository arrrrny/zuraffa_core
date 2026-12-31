part of 'zfa_store.dart';

/// The revision counters and notification dispatch of a [ZfaStore].
///
/// Every mutation bumps an owner-keyed [ZfaSignal] revision at three scopes:
/// the store-wide counter, a per-type revision and a per-key revision. A scope
/// is minted lazily by the first scoped read/watch of it, and a mutation
/// notifies only the scopes an entry already exists for.
///
/// Index scopes (per index and per index tuple) are minted the same way. Index
/// maintenance queues the tuples that GAIN a key here instead of stamping them
/// directly, so the mutation's own signal batch flushes them before any
/// watcher can run. A tuple that loses a key is queued nowhere: its watchers
/// already subscribe to that key's revision (see [queueIndexTouch]).
final class _StoreRevisions {
  _StoreRevisions(this._owner, this._telemetry, this._telemetryClock)
    : _revision = ZfaSignal<int>(_owner, 0);

  final Object _owner;

  /// The store-wide revision signal, read by the store-wide reads and bumped
  /// by every mutation.
  final ZfaSignal<int> _revision;

  /// Receives one metric record per mutation, or `null` for none
  /// (zuraffa_core#346).
  final TelemetryInstrumentation? _telemetry;

  /// The time source the telemetry timestamps are read from.
  final ZfaClock _telemetryClock;

  /// Detachable subscriptions to [_revision], registered through [onChange].
  ///
  /// A separate list, not the signal graph: a [ZfaEffect] re-runs on change but
  /// has no detach, so a cancelled watch would stay subscribed forever.
  final List<void Function()> _changeListeners = <void Function()>[];

  /// Detachable subscriptions to the committed-key feed, registered through
  /// [onCommit]. Cleared by [publishAndClear] with [_changeListeners].
  final List<void Function(ZfaStoreCommit)> _commitListeners =
      <void Function(ZfaStoreCommit)>[];

  /// Commits whose listener dispatch is deferred because a mutation re-entered
  /// a [notify] that is still dispatching (an effect writing to the store while
  /// the outer commit's listeners run). Flushed in commit order after the
  /// outermost dispatch, so a re-entrant effect write reports `onCommit(2)`
  /// after `onCommit(1)`, never before (issue #687).
  final List<ZfaStoreCommit> _pendingCommits = <ZfaStoreCommit>[];

  /// Whether a commit dispatch (and its drain) is in flight; a re-entrant
  /// [notify] queues its commit instead of dispatching it early.
  bool _dispatchingCommits = false;

  /// Per-`typeName` revisions, minted lazily by the first scoped read/watch of
  /// that type.
  ///
  /// A mutation notifies an entry only when one exists: minting a revision for
  /// every mutated type would keep one signal per type for the store's whole
  /// life for readers that never asked for type scoping.
  final Map<String, ZfaSignal<int>> _typeRevisions = <String, ZfaSignal<int>>{};

  /// Per-key revisions, keyed by the bucket identity plus the entity key, so a
  /// narrower bucket (a second descriptor sharing a `typeName` but keying on a
  /// different field) is never notified by the other's writes. Minted lazily by
  /// the first scoped read/watch of that key.
  final Map<(String, String, Object), ZfaSignal<int>> _keyRevisions =
      <(String, String, Object), ZfaSignal<int>>{};

  /// Per-(bucket, index) revisions, minted lazily by a prefix/range watch: a
  /// key entering any tuple of that index notifies them (a key leaving one is
  /// carried by its own key revision).
  final Map<(String, String, String), ZfaSignal<int>> _indexRevisions =
      <(String, String, String), ZfaSignal<int>>{};

  /// Per-(bucket, index, tuple) revisions, minted lazily by an equality watch:
  /// only a key entering THAT tuple notifies them, so a key moving between two
  /// tuples outside a query's candidate set wakes nothing. A key leaving the
  /// tuple is observed through its own key revision, which the equality watch
  /// also subscribes to, so it is never queued here.
  final Map<(String, String, String, String), ZfaSignal<int>> _tupleRevisions =
      <(String, String, String, String), ZfaSignal<int>>{};

  /// Index-map changes made by the mutation in flight, applied inside the
  /// mutation's own [zfaBatch] by [flushIndexTouches] so no watcher can run
  /// between the write and its notification.
  final List<(String, String, String)> _pendingIndexTouches =
      <(String, String, String)>[];
  final List<(String, String, String, String)> _pendingTupleTouches =
      <(String, String, String, String)>[];

  /// The reactive owner every minted signal is scoped to.
  Object get owner => _owner;

  /// The mutation telemetry sink, shared with every profile handle.
  TelemetryInstrumentation? get telemetry => _telemetry;

  /// The time source the telemetry timestamps are read from.
  ZfaClock get telemetryClock => _telemetryClock;

  /// A monotonically increasing change counter, bumped by every mutation.
  ///
  /// Reactive nodes subscribe to this counter via the store-wide reads; it is
  /// exposed so a host can key derived caches off it or assert a mutation
  /// happened without diffing the whole store.
  int get revision => _revision.value;

  /// The store-wide revision signal.
  ///
  /// The batch commit reads and stamps it directly: it applies N operations as
  /// ONE change, so it owns the single bump.
  ZfaSignal<int> get revisionSignal => _revision;

  /// Number of live per-key revision signals held by this store.
  ///
  /// Test seam for zuraffa_core#636: a key whose entry is pruned on delete
  /// must drop this count; a key with a live watcher must not.
  int get keyRevisionCount => _keyRevisions.length;

  /// Number of live per-(bucket, index) revision signals held by this store.
  ///
  /// Test seam for zuraffa_core#636 (the `pruneIdleScopes` sweep).
  int get indexRevisionCount => _indexRevisions.length;

  /// Number of live per-(bucket, index, tuple) revision signals held by this
  /// store.
  ///
  /// Test seam for zuraffa_core#636 (the `pruneIdleScopes` sweep).
  int get tupleRevisionCount => _tupleRevisions.length;

  /// Disposes and drops the per-key revision [key] when it has no
  /// subscribers.
  ///
  /// Called after a delete's notification batch has drained its subscribers,
  /// so a live watcher still on [key] keeps its entry (and still receives the
  /// delete notification) while an idle entry — one whose only subscriber went
  /// away — is released instead of leaking for the store's whole life
  /// (zuraffa_core#636). Never prunes a signal with a subscriber: the guard
  /// is the whole safety of the eviction.
  void _pruneKeyIfIdle((String, String, Object) key) {
    final signal = _keyRevisions[key];
    if (signal != null && !signal.hasSubscribers) {
      signal.dispose();
      _keyRevisions.remove(key);
    }
  }

  /// Disposes and drops every revision signal across [_keyRevisions],
  /// [_indexRevisions] and [_tupleRevisions] that has no subscribers.
  ///
  /// Returns how many entries were released. A live watcher keeps its entry:
  /// every subscribed signal reports `hasSubscribers == true` through
  /// [ZfaDependency.hasSubscribers], so the guard never evicts a live watcher
  /// (zuraffa_core#636). The delete path prunes the single deleted key via
  /// [_pruneKeyIfIdle]; this is the explicit sweep for idle entries created
  /// by other means (e.g. a disposed query watch). Keys are collected before
  /// any removal so iterating the maps is not mutated mid-iteration.
  int pruneIdleScopes() {
    var removed = 0;
    removed += _pruneIdleScopes(_keyRevisions);
    removed += _pruneIdleScopes(_indexRevisions);
    removed += _pruneIdleScopes(_tupleRevisions);
    return removed;
  }

  /// Disposes and drops every idle entry of [map], returning how many.
  int _pruneIdleScopes<K>(Map<K, ZfaSignal<int>> map) {
    final idle = <K>[
      for (final entry in map.entries)
        if (!entry.value.hasSubscribers) entry.key,
    ];
    for (final key in idle) {
      map[key]!.dispose();
      map.remove(key);
    }
    return idle.length;
  }

  /// Registers [listener] to run after every mutation that bumps [revision],
  /// returning a function that removes it again.
  ///
  /// The detachable subscription a live view needs ([ZfaStoreAdapter.watch]): a
  /// [ZfaEffect] re-runs on change but cannot be detached, so a cancelled watch
  /// would stay subscribed to the store forever. The remover is idempotent.
  /// Listeners run in registration order after the mutation's signal
  /// notifications, and the list is snapshotted per mutation, so a listener may
  /// add or remove listeners (itself included) without disturbing the current
  /// dispatch. A listener that throws is reported to the current zone and does
  /// not abort the remaining listeners: the mutation it observed has already
  /// been applied, so escaping from the mutating call would report a failure
  /// that did not happen.
  void Function() onChange(void Function() listener) {
    _changeListeners.add(listener);
    return () {
      _changeListeners.remove(listener);
    };
  }

  /// Registers [listener] to run after every committed mutation with the keys
  /// it touched, returning a function that removes it again.
  ///
  /// The typed companion of [onChange], on the same drain-once boundary: the
  /// listener runs after the change's scoped ticks landed (S8), and the list is
  /// snapshotted per commit, so it may add or remove listeners (itself
  /// included) without disturbing the current dispatch. The remover is
  /// idempotent.
  void Function() onCommit(void Function(ZfaStoreCommit commit) listener) {
    _commitListeners.add(listener);
    return () {
      _commitListeners.remove(listener);
    };
  }

  /// The per-key revision for [key] inside [bucket], minted on first use.
  ///
  /// The mint baseline is the literal `0`, never [revision]: a scoped read mints
  /// its tick from inside a tracked node, and reading the store-wide counter
  /// there would subscribe that node to it — reinstating exactly the fan-out
  /// this scope exists to remove. `0` is safe because every notification stamps
  /// `revision + 1`, which is always greater than `0`.
  ZfaSignal<int> keyRevisionFor((String, String) bucket, Object key) =>
      _keyRevisions.putIfAbsent((
        bucket.$1,
        bucket.$2,
        key,
      ), () => ZfaSignal<int>(_owner, 0));

  /// The per-type revision for [typeName], minted on first use (the same `0`
  /// baseline, and for the same reason, as [keyRevisionFor]).
  ZfaSignal<int> typeRevisionFor(String typeName) =>
      _typeRevisions.putIfAbsent(typeName, () => ZfaSignal<int>(_owner, 0));

  /// The per-index revision for [bucket]'s [indexName], minted on first use
  /// (the same `0` baseline and reason as [keyRevisionFor]).
  ZfaSignal<int> indexRevisionFor((String, String) bucket, String indexName) =>
      _indexRevisions.putIfAbsent((
        bucket.$1,
        bucket.$2,
        indexName,
      ), () => ZfaSignal<int>(_owner, 0));

  /// The per-tuple revision for [tuple] of [indexName], minted on first use.
  ZfaSignal<int> tupleRevisionFor(
    (String, String) bucket,
    String indexName,
    String tuple,
  ) => _tupleRevisions.putIfAbsent((
    bucket.$1,
    bucket.$2,
    indexName,
    tuple,
  ), () => ZfaSignal<int>(_owner, 0));

  /// Queues a key ENTERING [tuple] of [indexName] for the mutation's signal
  /// batch.
  ///
  /// Callers queue the entering side only. A key leaving a tuple is a
  /// candidate of every watcher of that tuple ([_StoreWatches.watchCandidates]
  /// subscribes each candidate key), and the mutation stamps that key's
  /// revision itself ([notify], and the batch commit), so a leaving-side tuple
  /// touch would duplicate a notification that already lands.
  void queueIndexTouch(
    (String, String) bucket,
    String indexName,
    String tuple,
  ) {
    _pendingIndexTouches.add((bucket.$1, bucket.$2, indexName));
    _pendingTupleTouches.add((bucket.$1, bucket.$2, indexName, tuple));
  }

  /// Stamps every queued index change with [revision].
  void flushIndexTouches(int revision) {
    for (final scope in _pendingIndexTouches) {
      _indexRevisions[scope]?.value = revision;
    }
    for (final scope in _pendingTupleTouches) {
      _tupleRevisions[scope]?.value = revision;
    }
    _pendingIndexTouches.clear();
    _pendingTupleTouches.clear();
  }

  /// Drops index touches queued by a mutation that never reached [notify].
  ///
  /// A batch applies its operations before notifying them; when one throws
  /// mid-apply, the writes before it stay applied but the batch never
  /// publishes. Leaving their touches queued would let the NEXT successful
  /// mutation flush them, notifying scopes of a change this batch never
  /// announced.
  void discardIndexTouches() {
    _pendingIndexTouches.clear();
    _pendingTupleTouches.clear();
  }

  /// Stamps [typeName]'s revision when a scoped reader minted one.
  void touchType(String typeName, int revision) {
    final signal = _typeRevisions[typeName];
    if (signal != null) signal.value = revision;
  }

  /// Stamps [key]'s revision when a scoped reader minted one.
  void touchKey((String, String, Object) key, int revision) {
    final signal = _keyRevisions[key];
    if (signal != null) signal.value = revision;
  }

  /// Runs every [onChange] listener after a mutation's signal notifications.
  ///
  /// The list is snapshotted per mutation, so a listener may add or remove
  /// listeners (itself included) without disturbing the current dispatch, and a
  /// listener that throws is reported to the current zone rather than escaping:
  /// the mutation it observed has already been applied, so failing the mutating
  /// call would report a failure that did not happen.
  ///
  /// Each listener runs through [zfaUntracked]: it is an observer, not part of
  /// the node that happens to be processing. That also gives its writes the
  /// right provenance — a listener mutating the store while an effect's own
  /// write is being dispatched is a nested writer, so the effect is re-queued
  /// for it instead of being mistaken for the effect's own self-write (#271).
  void dispatchChangeListeners() {
    if (_changeListeners.isEmpty) return;
    for (final listener in List<void Function()>.of(_changeListeners)) {
      try {
        zfaUntracked(listener);
      } on Object catch (error, stackTrace) {
        Zone.current.handleUncaughtError(error, stackTrace);
      }
    }
  }

  /// Runs every [onCommit] listener for [commit], then flushes any commit a
  /// re-entrant mutation queued while dispatching, in commit order — so the
  /// outer commit is reported before the re-entrant one (issue #687).
  void _dispatchCommit(ZfaStoreCommit commit) {
    dispatchCommitListeners(commit);
    while (_pendingCommits.isNotEmpty) {
      dispatchCommitListeners(_pendingCommits.removeAt(0));
    }
  }

  /// Runs every [onCommit] listener for [commit] after the mutation's signal
  /// notifications.
  ///
  /// Same contract as [dispatchChangeListeners]: the list is snapshotted per
  /// commit, each listener runs untracked, and a listener that throws is
  /// reported to the current zone rather than escaping the mutating call.
  void dispatchCommitListeners(ZfaStoreCommit commit) {
    if (_commitListeners.isEmpty) return;
    for (final listener in List<void Function(ZfaStoreCommit)>.of(
      _commitListeners,
    )) {
      try {
        zfaUntracked(() => listener(commit));
      } on Object catch (error, stackTrace) {
        Zone.current.handleUncaughtError(error, stackTrace);
      }
    }
  }

  /// Notifies [key]'s revision, its type's revision and the store-wide counter,
  /// stamping each with the revision value the mutation produced.
  ///
  /// All three writes ride ONE [zfaBatch], so every scoped tick lands before any
  /// subscriber runs. That ordering is load-bearing twice over: a store-wide
  /// subscriber that throws can no longer abort the drain between the revision
  /// bump and the scoped stamps — which left a watch holding its previous value
  /// although the entity was already stored — and a node that reads both a
  /// store-wide and a scoped read now recomputes once per mutation instead of
  /// once on the stale signal value and again on the fresh one.
  void notify(
    ZorphyEntityDescriptor descriptor,
    Object key,
    ZfaStoreMutationKind kind,
  ) {
    final bucket = _bucketKeyFor(descriptor);
    // Untracked: a mutation performed inside a reactive node (an effect that
    // writes to the store) must not subscribe that node to the very revision
    // it is about to bump, or its own write re-enters it forever (#271).
    final next = zfaUntracked(() => _revision.value) + 1;
    final commit = ZfaStoreCommit(
      revision: next,
      keys: <ZfaStoreKeyRef>[
        ZfaStoreKeyRef(kind: kind, typeName: bucket.$1, principalKey: key),
      ],
    );
    // The guard covers the mutation batch AND its drain: an effect running in
    // that drain may write back, re-entering [notify] for this commit. The
    // re-entrant commit is queued and flushed by the outermost dispatch after
    // this one, so commits report in revision order (#687).
    final outermost = !_dispatchingCommits;
    _dispatchingCommits = true;
    try {
      zfaBatch(() {
        touchType(bucket.$1, next);
        touchKey((bucket.$1, bucket.$2, _storedKeyFor(descriptor, key)), next);
        flushIndexTouches(next);
        _revision.value = next;
      });
      // A delete must not leave the deleted key's revision signal behind: once
      // the batch drained its subscribers, dispose and drop it when idle (the
      // entry was minted earlier and is otherwise never removed). A live
      // watcher still holds the signal and keeps receiving notifications, so
      // it is not pruned (zuraffa_core#636).
      if (kind == ZfaStoreMutationKind.delete) {
        _pruneKeyIfIdle((bucket.$1, bucket.$2, _storedKeyFor(descriptor, key)));
      }
      if (outermost) {
        _dispatchCommit(commit);
      } else {
        _pendingCommits.add(commit);
      }
    } finally {
      if (outermost) _dispatchingCommits = false;
    }
    // After the batch: every scoped tick has landed before a feed listener or
    // a change listener runs (S8), and the feed precedes the generic change
    // feed so a reaction sees its event before any listener-triggered nested
    // mutation is reported.
    dispatchChangeListeners();
    _telemetry?.record(
      zfaMetricRecord(
        name: 'zfa.store.mutation',
        timestamp: _telemetryClock.now,
        traceId: 'zfa.store',
        value: 1,
        attributes: <String, Object?>{'type': bucket.$1, 'keyField': bucket.$2},
      ),
    );
  }

  /// The dispose path: publishes the emptied store one last time, then drops
  /// every revision and listener.
  ///
  /// Publishing is what keeps a disposed store from retaining a dropped entity
  /// through a signal: a signal's cached value is cleared by notifying it, never
  /// by dropping the map that minted it, and the revision maps are dropped with
  /// the store object itself. A caller clears the data and index maps first, so
  /// the final notification is the one that publishes emptiness.
  void publishAndClear() {
    final next = zfaUntracked(() => _revision.value) + 1;
    try {
      zfaBatch(() {
        for (final signal in _typeRevisions.values) {
          signal.value = next;
        }
        for (final signal in _keyRevisions.values) {
          signal.value = next;
        }
        for (final signal in _indexRevisions.values) {
          signal.value = next;
        }
        for (final signal in _tupleRevisions.values) {
          signal.value = next;
        }
        _revision.value = next;
      });
    } finally {
      // The published revisions have done their job: drop the map entries and
      // the listeners even when a subscriber threw during the final publish,
      // so a disposed store retains neither a signal per scope nor a listener
      // closure per subscriber (issue #687). The error still propagates.
      _typeRevisions.clear();
      _keyRevisions.clear();
      _indexRevisions.clear();
      _tupleRevisions.clear();
      _changeListeners.clear();
      _commitListeners.clear();
    }
  }
}
