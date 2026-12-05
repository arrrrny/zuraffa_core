import 'dart:async';

import 'package:zorphy_annotation/zorphy_annotation.dart';

import '../context/zfa_context.dart';
import '../failure/app_failure.dart';
import '../failure/result.dart';
import '../signals/zfa_signals.dart';
import '../state/async_slice.dart';
import '../state/zfa_feature_state.dart';
import '../usecase/zfa_usecase.dart';

/// The pure-Dart feature controller (ZFC-015).
///
/// A controller is the kernel's single binding point between a feature's
/// normalized state ([ZfaFeatureState], the `@ZorphyState` node) and the
/// owner-keyed reactive graph ([ZfaSignal]). It owns the state, publishes a
/// [status] signal that mirrors the lifecycle of the last [dispatch], and runs
/// every state transition through a use case — so the controller itself holds
/// no behaviour beyond the transition template.
///
/// [D] is the entity type the feature state carries; the [ZorphyEntityDescriptor]
/// passed to the constructor is the authority on its identity (AGENTS.md
/// rule 1). [U] is the use case that produces a [D] from an intent; it is
/// bounded to [ZfaUseCase] over [ZorphyIntentBase] so any real intent can drive
/// it while the controller stays agnostic of the concrete intent type.
///
/// The controller is pure Dart: it imports no Flutter and emits no code, so it
/// is fully unit-testable and mutation-testable in the hand-written kernel.
final class ZfaController<
  D extends ZorphyEntityBase,
  U extends ZfaUseCase<ZorphyIntentBase, D>
> {
  /// Creates a controller over a fresh [ZfaFeatureState] keyed through
  /// [descriptor], driving transitions through [useCase] and publishing them on
  /// a [ZfaSignal] scoped to [owner].
  ZfaController({
    required ZorphyEntityDescriptor<D> descriptor,
    required U useCase,
    required Object owner,
  }) : _state = ZfaFeatureState<D>(descriptor: descriptor),
       _useCase = useCase,
       _status = ZfaSignal<AsyncSlice<D>>(owner, AsyncSlice<D>.idle());

  final ZfaFeatureState<D> _state;
  final U _useCase;
  final ZfaSignal<AsyncSlice<D>> _status;
  D? _lastData;

  /// The normalized feature state this controller mutates.
  ZfaFeatureState<D> get state => _state;

  /// The owner-keyed signal mirroring the lifecycle of the last [dispatch]:
  /// [AsyncSliceIdle] before the first, [AsyncSliceLoading] while a dispatch is
  /// in flight, then [AsyncSliceReady] or [AsyncSliceFailed].
  ZfaSignal<AsyncSlice<D>> get status => _status;

  /// Dispatches [intent] through the bound use case, driving the state
  /// transitions.
  ///
  /// The status signal moves to [AsyncSliceLoading] synchronously (before the
  /// first await), so a caller observes the in-flight state immediately. On
  /// success the produced entity is stored under its principal key as an
  /// [AsyncSliceReady] and the status mirrors it; on a typed [AppFailure] — or
  /// any raw error a use case lets escape — the status becomes an
  /// [AsyncSliceFailed] carrying the normalized failure plus the last good
  /// value as [AsyncSliceFailed.staleData] (when one was already loaded), and no
  /// new entity is stored. Either way the outcome is returned as a [Result] —
  /// the controller never rethrows a raw exception (AGENTS.md rule 4): a
  /// non-[AppFailure] error (a mismatched intent's `TypeError`, a stray
  /// `StateError`) is normalized through [AppFailure.from] at the boundary.
  Future<Result<D, AppFailure>> dispatch(
    ZorphyIntentBase intent,
    ZfaContext ctx,
  ) async {
    _status.value = AsyncSlice<D>.loading();
    try {
      // `call` returns the typed abort (cancellation / deadline / budget) and
      // any typed AppFailure from the body as an Err without throwing
      // (zuraffa_core#73), so the outcome is folded here rather than caught.
      final outcome = await _useCase.call(intent, ctx);
      return await outcome.fold((data) {
        final slice = AsyncSlice<D>.ready(data: data, isRefreshing: false);
        _state.put(data, slice);
        _lastData = data;
        _status.value = slice;
        return Result<D, AppFailure>.ok(data);
      }, _fail);
    } on Object catch (error, st) {
      // A raw (non-AppFailure) error escaping execute is normalized here;
      // typed AppFailures never throw — call folds them into the Err branch.
      return _fail(AppFailure.from(error, st));
    }
  }

  Result<D, AppFailure> _fail(AppFailure failure) {
    final slice = AsyncSlice<D>.failed(failure: failure, staleData: _lastData);
    _status.value = slice;
    return Result<D, AppFailure>.err(failure);
  }
}
