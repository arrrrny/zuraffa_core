import 'package:zorphy_annotation/zorphy_annotation.dart';

import '../state/async_slice.dart';
import 'app_failure.dart';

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

  /// Whether this result is a success.
  bool get isOk;

  /// Whether this result is a failure.
  bool get isErr;

  /// The success value, or `null` when this is an [Err].
  T? get valueOrNull;

  /// The typed failure, or `null` when this is an [Ok].
  F? get errorOrNull;

  /// Bridges this result to an [AsyncSlice]: an [Ok] becomes an
  /// [AsyncSliceReady], an [Err] becomes an [AsyncSliceFailed].
  ///
  /// The resulting [AsyncSliceFailed.failure] is typed [AppFailure], so bridging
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
  bool get isOk => true;

  @override
  bool get isErr => false;

  @override
  T? get valueOrNull => value;

  @override
  F? get errorOrNull => null;

  @override
  T getOrElse(T Function() fallback) => value;

  @override
  AsyncSlice<T> toAsyncSlice() =>
      AsyncSlice<T>.ready(data: value, isRefreshing: false);

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      (other is Ok<T, F> &&
          runtimeType == other.runtimeType &&
          other.value == value);

  @override
  int get hashCode => Object.hash(runtimeType, value);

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
  bool get isOk => false;

  @override
  bool get isErr => true;

  @override
  T? get valueOrNull => null;

  @override
  F? get errorOrNull => failure;

  @override
  T getOrElse(T Function() fallback) => fallback();

  @override
  AsyncSlice<T> toAsyncSlice() => AsyncSlice<T>.failed(failure: failure);

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      (other is Err<T, F> &&
          runtimeType == other.runtimeType &&
          other.failure == failure);

  @override
  int get hashCode => Object.hash(runtimeType, failure);

  @override
  String toString() => 'Err<$T, $F>($failure)';
}
