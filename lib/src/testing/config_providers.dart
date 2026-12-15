/// Deterministic in-memory providers for the config services (zuraffa_core#350).
///
/// The providers are the reference implementations of `FeatureFlagSource`,
/// `FeatureFlagCache` and `AppVersionPolicySource`: a test serves exactly what
/// it wants the service to see, fails a fetch on demand, and reads back what
/// the service wrote, with no network and no clock.
library;

import '../runtime/config/app_version_gate_service.dart';
import '../runtime/config/feature_flag_service.dart';
import '../runtime/config/zfa_app_version_policy.dart';
import '../runtime/config/zfa_feature_flag.dart';
import '../runtime/failure/app_failure.dart';
import '../runtime/failure/result.dart';

/// A [FeatureFlagSource] serving a mutable in-memory flag set
/// (zuraffa_core#350).
///
/// [serve] replaces the set (and clears a scripted failure), [fail] makes the
/// next [fetch] answer that failure, and [fetchCount] counts the calls so a
/// test can pin how often the service actually refreshed.
final class InMemoryFeatureFlagSource implements FeatureFlagSource {
  /// Creates a source serving [flags].
  InMemoryFeatureFlagSource([
    Iterable<ZfaFeatureFlag> flags = const <ZfaFeatureFlag>[],
  ]) : _flags = List<ZfaFeatureFlag>.of(flags);

  List<ZfaFeatureFlag> _flags;
  AppFailure? _failure;

  /// How many times [fetch] has run.
  int fetchCount = 0;

  /// The flags currently served, as a read-only view.
  List<ZfaFeatureFlag> get served => List<ZfaFeatureFlag>.unmodifiable(_flags);

  /// Replaces the served flags and clears any scripted failure.
  void serve(Iterable<ZfaFeatureFlag> flags) {
    _flags = List<ZfaFeatureFlag>.of(flags);
    _failure = null;
  }

  /// Makes the next [fetch] answer [failure] instead of the flags.
  void fail(AppFailure failure) {
    _failure = failure;
  }

  @override
  Future<Result<List<ZfaFeatureFlag>, AppFailure>> fetch() async {
    fetchCount++;
    final failure = _failure;
    if (failure != null) return Result.err(failure);
    return Result.ok(List<ZfaFeatureFlag>.unmodifiable(_flags));
  }
}

/// A [FeatureFlagCache] held in memory (zuraffa_core#350).
///
/// The service reads it once at construction and writes it after every
/// successful fetch; [writeCount] counts the writes so a test can pin that
/// the offline snapshot was actually saved.
final class InMemoryFeatureFlagCache implements FeatureFlagCache {
  /// Creates a cache holding [initial], or nothing when it is omitted.
  InMemoryFeatureFlagCache([Iterable<ZfaFeatureFlag>? initial])
    : _stored = initial == null ? null : List<ZfaFeatureFlag>.of(initial);

  List<ZfaFeatureFlag>? _stored;

  /// How many times [write] has run.
  int writeCount = 0;

  @override
  List<ZfaFeatureFlag>? read() =>
      _stored == null ? null : List<ZfaFeatureFlag>.unmodifiable(_stored!);

  @override
  void write(List<ZfaFeatureFlag> flags) {
    _stored = List<ZfaFeatureFlag>.of(flags);
    writeCount++;
  }
}

/// An [AppVersionPolicySource] serving a mutable in-memory policy
/// (zuraffa_core#350).
///
/// [serve] replaces the policy (and clears a scripted failure), [fail] makes
/// the next [fetch] answer that failure, and [fetchCount] counts the calls.
final class InMemoryAppVersionPolicySource implements AppVersionPolicySource {
  /// Creates a source serving [policy], or none when it is omitted.
  InMemoryAppVersionPolicySource([ZfaAppVersionPolicy? policy])
    : _policy = policy;

  ZfaAppVersionPolicy? _policy;
  AppFailure? _failure;

  /// How many times [fetch] has run.
  int fetchCount = 0;

  /// The policy currently served.
  ZfaAppVersionPolicy? get policy => _policy;

  /// Replaces the served policy and clears any scripted failure.
  void serve(ZfaAppVersionPolicy? policy) {
    _policy = policy;
    _failure = null;
  }

  /// Makes the next [fetch] answer [failure] instead of the policy.
  void fail(AppFailure failure) {
    _failure = failure;
  }

  @override
  Future<Result<ZfaAppVersionPolicy?, AppFailure>> fetch() async {
    fetchCount++;
    final failure = _failure;
    if (failure != null) return Result.err(failure);
    return Result.ok(_policy);
  }
}
