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
/// Lives here (not in the `zfa_store` part) so consumers such as
/// ZfaQuery.watchFirst and ZfaDocument.signal can name it without importing
/// the store library — breaking the direct import cycles (issue #708).
final class ZfaWatch<T> {
  ZfaWatch(this._signal, this._effect);

  final ZfaSignal<T> _signal;
  final ZfaEffect _effect;

  /// The last published value, held after [dispose] so [value] keeps answering
  /// it while the signal behind the watch is released (issue #687). Reading
  /// [value] on a disposed watch returns this cached value instead of the
  /// disposed signal, which would throw [StateError].
  T? _lastValue;

  bool _disposed = false;

  /// The scope's current value. Reading it inside a [ZfaComputed] /
  /// [ZfaEffect] subscribes that node to this watch's signal.
  T get value {
    if (_disposed) return _lastValue as T;
    return _signal.value;
  }

  /// Whether [dispose] has released this watch.
  bool get isDisposed => _effect.isDisposed;

  /// Releases the watch: no later mutation of its scope re-runs it, and the last
  /// value it published is held unchanged. Idempotent. The signal behind the
  /// watch is disposed too, so a released watch does not keep one signal per
  /// row alive on the owner for the store's whole life (issue #687).
  void dispose() {
    if (_disposed) return;
    _lastValue = _signal.value;
    _disposed = true;
    _effect.dispose();
    _signal.dispose();
  }
}
