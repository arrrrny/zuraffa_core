import 'package:zorphy_annotation/zorphy_annotation.dart';

import 'app_failure.dart';

part 'result.zorphy.dart';

/// A closed, typed result: either an [Ok] carrying a value, or an [Err]
/// carrying an [AppFailure].
///
/// [Result] is `sealed`, so a `switch` over it is exhaustive with no default
/// arm. [F] is bounded by [AppFailure] so a result can only ever carry a typed
/// kernel failure — never a raw exception (AGENTS.md rule 4).
@immutable
sealed class Result<T, F extends AppFailure> {
  const Result();

  /// Lifts a value into an [Ok].
  const factory Result.ok(T value) = Ok<T, F>;

  /// Lifts a failure into an [Err].
  const factory Result.err(F failure) = Err<T, F>;

  /// Transforms the success value, leaving an [Err] untouched.
  Result<R, F> map<R>(R Function(T value) transform);

  /// Chains a fallible computation, short-circuiting on [Err].
  Result<R, F> flatMap<R>(Result<R, F> Function(T value) transform);

  /// Collapses both shapes into a single value of type [R].
  R fold<R>(R Function(T value) onOk, R Function(F failure) onErr);

  /// Returns the success value, or [fallback] when this is an [Err].
  T getOrElse(T Function() fallback);

  /// Bridges this result to an [AsyncSlice]: an [Ok] becomes a [SliceReady],
  /// an [Err] becomes a [SliceFailed].
  ///
  /// The resulting [SliceFailed.failure] is typed [AppFailure], so bridging
  /// widens the specific failure subtype [F] to [AppFailure] at the type level;
  /// the runtime object keeps its concrete type, so a `switch` over the failure
  /// still matches every variant.
  AsyncSlice<T> toAsyncSlice();
}

/// The success shape of a [Result].
@immutable
final class Ok<T, F extends AppFailure> extends Result<T, F> {
  final T value;

  const Ok(this.value);

  @override
  Result<R, F> map<R>(R Function(T value) transform) =>
      Result<R, F>.ok(transform(value));

  @override
  Result<R, F> flatMap<R>(Result<R, F> Function(T value) transform) =>
      transform(value);

  @override
  R fold<R>(R Function(T value) onOk, R Function(F failure) onErr) =>
      onOk(value);

  @override
  T getOrElse(T Function() fallback) => value;

  @override
  AsyncSlice<T> toAsyncSlice() => AsyncSlice<T>.ready(value: value);

  @override
  bool operator ==(Object other) =>
      identical(this, other) || (other is Ok<T, F> && other.value == value);

  @override
  int get hashCode => value.hashCode;

  @override
  String toString() => 'Ok<$T, $F>($value)';
}

/// The failure shape of a [Result].
@immutable
final class Err<T, F extends AppFailure> extends Result<T, F> {
  final F failure;

  const Err(this.failure);

  @override
  Result<R, F> map<R>(R Function(T value) transform) =>
      Result<R, F>.err(failure);

  @override
  Result<R, F> flatMap<R>(Result<R, F> Function(T value) transform) =>
      Result<R, F>.err(failure);

  @override
  R fold<R>(R Function(T value) onOk, R Function(F failure) onErr) =>
      onErr(failure);

  @override
  T getOrElse(T Function() fallback) => fallback();

  @override
  AsyncSlice<T> toAsyncSlice() => AsyncSlice<T>.failed(failure: failure);

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      (other is Err<T, F> && other.failure == failure);

  @override
  int get hashCode => failure.hashCode;

  @override
  String toString() => 'Err<$T, $F>($failure)';
}

/// A closed async data slice: [SliceReady] carrying a value, [SliceFailed]
/// carrying the [AppFailure] that produced it, or [SliceLoading] while the
/// value is still in flight.
///
/// [Result.toAsyncSlice] never produces [SliceLoading]; it exists for the
/// async data-loading states that surround a [Result] in the runtime.
///
/// There is intentionally no `AsyncSlice.loading(...)` root factory:
/// [SliceLoading] is a nullary marker constructed directly (`SliceLoading<T>()`)
/// because a [Result] never yields a loading state. It is declared here so the
/// union stays uniform as it grows.
@ZorphyUnion()
@immutable
abstract class $AsyncSlice<T> {
  /// A slice carrying a ready [value].
  factory $AsyncSlice.ready({required T value}) = $SliceReady<T>;

  /// A slice carrying the [failure] that produced it.
  factory $AsyncSlice.failed({required AppFailure failure, T? staleData}) =
      $SliceFailed<T>;
}

@ZorphyValue()
@immutable
class $SliceReady<T> implements $AsyncSlice<T> {
  final T value;

  const $SliceReady({required this.value});
}

@ZorphyValue()
@immutable
class $SliceFailed<T> implements $AsyncSlice<T> {
  final AppFailure failure;
  final T? staleData;

  const $SliceFailed({required this.failure, this.staleData});
}

@ZorphyValue()
@immutable
class $SliceLoading<T> implements $AsyncSlice<T> {
  const $SliceLoading();
}
