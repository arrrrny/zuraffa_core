import '../../runtime/signals/zfa_signals.dart';

/// A cancellable push-style view over one scope of a ZfaStore (ZFC-008).
///
/// [value] is the scope's current reading, republished whenever that scope
/// changes — a key for ZfaStore.watchDocument, a `typeName` for
/// ZfaStore.watchAll / ZfaStore.watchQuery. Unlike a raw [ZfaSignal] the
/// watch can be released: [dispose] detaches the effect behind it, so a caller
/// that mints watches per resource (one per list row) keeps the store's reactive
/// graph from growing one live effect per resource for the owner's lifetime.
///
/// A released watch holds its last value and never changes again; a store
/// ZfaStore.dispose publishes the emptied store to every live watch, so a
/// watch that outlives its store sees `null` / an empty list rather than the
/// entities the store dropped.
///
/// [dispose] releases the effect AND the signal behind it, so a released
/// watch does not keep its (and its entity's) value alive on the owner for
/// the owner's whole lifetime (zuraffa_core#687).
///
/// Lives here (not in the `zfa_store` part) so consumers such as
/// ZfaQuery.watchFirst and ZfaDocument.signal can name it without importing
/// the store library — breaking the direct import cycles (issue #708).
final class ZfaWatch<T> {
  ZfaWatch(this._signal, this._effect);

  final ZfaSignal<T> _signal;
  final ZfaEffect _effect;

  /// The last published value, held across [dispose] so a released watch keeps
  /// answering its last value after the signal is disposed instead of throwing
  /// the signal's [StateError].
  T? _lastValue;

  /// Whether [dispose] has released this watch.
  bool _disposed = false;

  /// The scope's current value. Reading it inside a [ZfaComputed] /
  /// [ZfaEffect] subscribes that node to this watch's signal.
  ///
  /// After [dispose] the cached last value is answered without subscribing, so
  /// a released watch never changes again and never reads a disposed signal.
  T get value => _disposed ? _lastValue as T : _signal.value;

  /// Whether [dispose] has released this watch.
  bool get isDisposed => _disposed;

  /// Releases the watch: no later mutation of its scope re-runs it, the last
  /// value it published is held unchanged, and its signal is released from
  /// the owner so the owner does not retain it (or the value it holds) for
  /// the owner's whole lifetime. Idempotent.
  void dispose() {
    if (_disposed) return;
    _lastValue = _signal.value;
    _disposed = true;
    _effect.dispose();
    _signal.dispose();
  }
}
