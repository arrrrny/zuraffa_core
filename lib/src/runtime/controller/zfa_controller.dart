import 'dart:async';

import 'package:zorphy_annotation/zorphy_annotation.dart';

import '../context/zfa_context.dart';
import '../failure/app_failure.dart';
import '../failure/result.dart';
import '../signals/zfa_signals.dart';
import '../state/async_slice.dart';
import '../state/zfa_feature_state.dart';
import '../usecase/zfa_usecase.dart';

/// The presentation-tier contract (ZFC-021): the smallest surface a feature's
/// controller and presenter implement, and the surface the `state` emitter
/// targets.
///
/// A controller is the kernel's single binding point between a feature's
/// normalized state and the owner-keyed reactive graph ([ZfaSignal]). It owns
/// the state, exposes it as a [state] signal, and runs every transition through
/// [dispatch] — so a concrete controller holds no behaviour beyond the
/// transition template the reference [ZfaDefaultController] provides.
///
/// [S] is the state the controller exposes (a [ZfaFeatureState] over the
/// feature's entity in practice); [I] is the intent that drives a transition,
/// bounded by [ZorphyIntentBase] so only a real intent — a command with replay
/// semantics — can drive a controller; [R] is the value a transition produces
/// (the feature's entity in practice), so [dispatch]'s typed result survives
/// the contract instead of widening to `Object?`. The bounds are honest: a
/// caller names the concrete state, intent, and result, never
/// `ZfaController<Object, Object, Object>`.
///
/// The contract is pure Dart: it imports no Flutter and emits no code, so it is
/// fully unit-testable and mutation-testable in the hand-written kernel. The
/// `state`/`controller`/`presenter` emitters in `zuraffa_codegen` generate the
/// concrete subclasses against this surface.
abstract base class ZfaController<
  S extends Object,
  I extends ZorphyIntentBase,
  R extends Object
> {
  const ZfaController();

  /// The reactive state this controller mutates and exposes.
  ZfaSignal<S> get state;

  /// Dispatches [intent] against the ambient [ctx], driving the state
  /// transition.
  ///
  /// The outcome is returned as a [Result] — a controller never rethrows a raw
  /// exception (AGENTS.md rule 4): a non-[AppFailure] error a use case lets
  /// escape is normalized through [AppFailure.from] at the boundary.
  Future<Result<R?, AppFailure>> dispatch(I intent, ZfaContext ctx);

  /// Releases the controller's reactive island. After [dispose] the controller
  /// is no longer usable.
  void dispose();
}

/// The presentation-tier projection contract (ZFC-021): maps a feature's
/// [state] to a view model of type [VM].
///
/// A presenter is a pure projection — it reads [state] and returns a [VM],
/// holding no state of its own — so it is trivially testable and never leaks a
/// mutable reference into the view. [S] is the state it reads (a
/// [ZfaFeatureState] over the feature's entity in practice); [VM] is the view
/// model it produces. Widgets are Layer 3 (`zuraffa_flutter`); a presenter
/// names neither, so the contract stays inside the dependency floor.
abstract interface class ZfaPresenter<S extends Object, VM extends Object> {
  /// Projects [state] into a view model.
  VM present(S state);
}

/// The reference [ZfaController] implementation (ZFC-015 / ZFC-021): the
/// transition template every generated controller inherits.
///
/// [D] is the entity type the feature state carries; the
/// [ZorphyEntityDescriptor] passed to the constructor is the authority on its
/// identity (AGENTS.md rule 1). [U] is the use case that produces a [D] from an
/// intent; it is bounded to [ZfaUseCase] over [ZorphyIntentBase] so any real
/// intent can drive it while the controller stays agnostic of the concrete
/// intent type.
///
/// The controller is pure Dart: it imports no Flutter and emits no code, so it
/// is fully unit-testable and mutation-testable in the hand-written kernel.
final class ZfaDefaultController<
  D extends ZorphyEntityBase<Object?>,
  U extends ZfaUseCase<ZorphyIntentBase, D>
>
    extends ZfaController<ZfaFeatureState<D>, ZorphyIntentBase, D> {
  /// Creates a controller over a fresh [ZfaFeatureState] keyed through
  /// [descriptor], driving transitions through [_useCase] and publishing them on
  /// a [ZfaSignal] scoped to [owner].
  ZfaDefaultController({
    required ZorphyEntityDescriptor<D> descriptor,
    required this._useCase,
    required Object owner,
  }) : _state = ZfaFeatureState<D>(descriptor: descriptor) {
    _stateSignal = ZfaSignal<ZfaFeatureState<D>>(owner, _state.copy());
    _status = ZfaSignal<AsyncSlice<D>>(owner, AsyncSlice<D>.idle());
  }

  final ZfaFeatureState<D> _state;
  final U _useCase;
  late final ZfaSignal<ZfaFeatureState<D>> _stateSignal;
  late final ZfaSignal<AsyncSlice<D>> _status;
  D? _lastData;
  bool _disposed = false;

  /// The tail of the dispatch chain: dispatches run one at a time in call
  /// order, so two intents cannot interleave their state transitions.
  Future<Result<D?, AppFailure>>? _tail;

  /// The normalized feature state this controller mutates.
  ZfaFeatureState<D> get featureState => _state;

  @override
  ZfaSignal<ZfaFeatureState<D>> get state => _stateSignal;

  /// The owner-keyed signal mirroring the lifecycle of the last [dispatch]:
  /// [AsyncSliceIdle] before the first, [AsyncSliceLoading] while a dispatch is
  /// in flight, then [AsyncSliceReady] or [AsyncSliceFailed].
  ZfaSignal<AsyncSlice<D>> get status => _status;

  @override
  Future<Result<D?, AppFailure>> dispatch(
    ZorphyIntentBase intent,
    ZfaContext ctx,
  ) {
    final previous = _tail;
    final next = _dispatchOrdered(previous, intent, ctx);
    _tail = next;
    return next;
  }

  /// Runs one dispatch after [previous] settled, so call order is run order.
  Future<Result<D?, AppFailure>> _dispatchOrdered(
    Future<Result<D?, AppFailure>>? previous,
    ZorphyIntentBase intent,
    ZfaContext ctx,
  ) async {
    if (previous != null) {
      // Await the previous dispatch defensively: one that completed with an
      // error (a throwing status subscriber, an unguarded `_fail` write) must
      // not poison every dispatch queued behind it.
      await previous.then<void>((_) {}, onError: (Object _) {});
    }
    if (_disposed) {
      return Result<D?, AppFailure>.err(
        AppFailure.policyDenied(
          message: 'The controller has been disposed',
          code: 'controller.disposed',
        ),
      );
    }
    return _dispatchNow(intent, ctx);
  }

  Future<Result<D?, AppFailure>> _dispatchNow(
    ZorphyIntentBase intent,
    ZfaContext ctx,
  ) async {
    _status.value = AsyncSlice<D>.loading();
    // The normalization `try` wraps only the use-case call: a raw
    // (non-AppFailure) error escaping `execute` is normalized here, and a typed
    // AppFailure arrives as an Err without throwing (zuraffa_core#73).
    Result<D, AppFailure> outcome;
    try {
      outcome = await _useCase.call(intent, ctx);
    } on Object catch (error, st) {
      // A raw (non-AppFailure) error escaping execute is normalized here;
      // typed AppFailures never throw — call folds them into the Err branch.
      return _fail(AppFailure.from(error, st));
    }

    // Mid-flight dispose: if dispose() ran while `call` was in flight, refuse
    // the late completion without mutating _state, resurrecting _lastData, or
    // notifying signals (issue #662).
    if (_disposed) {
      return Result<D?, AppFailure>.err(
        AppFailure.policyDenied(
          message: 'The controller has been disposed',
          code: 'controller.disposed',
        ),
      );
    }

    // The Ready commit and the Err fold run OUTSIDE the normalization `try`, so
    // a throwing Ready subscriber is not routed into _fail and flip a success to
    // Failed (issue #662).
    return outcome.fold((data) {
      final slice = AsyncSlice<D>.ready(data: data, isRefreshing: false);
      _state.put(data, slice);
      _lastData = data;
      _status.value = slice;
      _stateSignal.value = _state.copy();
      return Result<D, AppFailure>.ok(data);
    }, _fail);
  }

  @override
  void dispose() {
    // The owner-keyed signal island is reclaimed when [owner] is collected
    // (ZFC-004). Disposing marks the controller spent: a queued dispatch sees
    // the flag and answers a typed failure instead of mutating a dead
    // controller, and the last data reference is dropped.
    _disposed = true;
    _lastData = null;
    // The completed tail future retains its value (`Ok(data)` carrying the
    // last entity): dropping it is what actually releases that reference.
    _tail = null;
  }

  Result<D?, AppFailure> _fail(AppFailure failure) {
    final slice = AsyncSlice<D>.failed(failure: failure, staleData: _lastData);
    _status.value = slice;
    _stateSignal.value = _state.copy();
    return Result<D?, AppFailure>.err(failure);
  }
}
