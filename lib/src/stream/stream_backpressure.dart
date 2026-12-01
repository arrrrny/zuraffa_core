import 'dart:async';

import '../failure/app_failure.dart';

/// Bounded backpressure for a fast producer (ZFC-006 / ZFC-011).
///
/// A stream use case or link whose producer outruns its consumer must not
/// buffer without bound. A [StreamBackpressurePolicy] names the overflow
/// behaviour and the bound:
///
/// - [dropOldest] — when the buffer is full, drop the oldest buffered value and
///   keep the newest (the freshest state wins).
/// - [dropLatest] — when the buffer is full, drop the incoming value and keep
///   the oldest (the earliest state wins).
/// - [failOnOverflow] — when the buffer is full, surface a typed
///   [InterruptedFailure] on the stream instead of buffering further.
///
/// The policy is a sealed value: a `switch` over it is exhaustive with zero
/// default arms (AGENTS.md rule 3 — sealed by default).
sealed class StreamBackpressurePolicy {
  /// The largest number of buffered values the policy holds before it acts.
  final int capacity;

  const StreamBackpressurePolicy(this.capacity) : assert(capacity > 0);

  /// Creates a drop-oldest policy, rejecting a non-positive [capacity].
  factory StreamBackpressurePolicy.dropOldest({required int capacity}) {
    _checkCapacity(capacity);
    return _DropOldestPolicy(capacity);
  }

  /// Creates a drop-latest policy, rejecting a non-positive [capacity].
  factory StreamBackpressurePolicy.dropLatest({required int capacity}) {
    _checkCapacity(capacity);
    return _DropLatestPolicy(capacity);
  }

  /// Creates a fail-on-overflow policy, rejecting a non-positive [capacity].
  factory StreamBackpressurePolicy.failOnOverflow({required int capacity}) {
    _checkCapacity(capacity);
    return _FailOnOverflowPolicy(capacity);
  }

  static void _checkCapacity(int capacity) {
    if (capacity <= 0) {
      throw ArgumentError.value(capacity, 'capacity', 'must be positive');
    }
  }

  /// Whether this policy drops the oldest buffered value on overflow.
  bool get isDropOldest => this is _DropOldestPolicy;

  /// Whether this policy drops the incoming value on overflow.
  bool get isDropLatest => this is _DropLatestPolicy;

  /// Whether this policy fails the stream on overflow.
  bool get isFailOnOverflow => this is _FailOnOverflowPolicy;
}

/// The drop-oldest policy: the freshest [capacity] values survive.
final class _DropOldestPolicy extends StreamBackpressurePolicy {
  _DropOldestPolicy(super.capacity);
}

/// The drop-latest policy: the earliest [capacity] values survive.
final class _DropLatestPolicy extends StreamBackpressurePolicy {
  _DropLatestPolicy(super.capacity);
}

/// The fail-on-overflow policy: a full buffer fails the stream.
final class _FailOnOverflowPolicy extends StreamBackpressurePolicy {
  _FailOnOverflowPolicy(super.capacity);
}

/// The shared bounded buffer a stream use case and a link drive.
///
/// [add] applies [policy] when the buffer is full: drop-oldest evicts the
/// oldest, drop-latest rejects the incoming value, and fail-on-overflow records
/// [overflowed] so the caller can fail the stream. [drain] returns the buffered
/// values in order and empties the buffer; [addAll] feeds an iterable through
/// [add].
final class ZfaBackpressureBuffer<T> {
  /// A buffer bounded by [policy].
  ZfaBackpressureBuffer(this.policy) : _values = <T>[];

  /// The overflow policy the buffer enforces.
  final StreamBackpressurePolicy policy;
  final List<T> _values;
  bool _overflowed = false;

  /// Whether a fail-on-overflow policy has been tripped.
  bool get overflowed => _overflowed;

  /// Whether the buffer holds no values.
  bool get isEmpty => _values.isEmpty;

  /// Adds [value], applying [policy] when the buffer is already at capacity.
  void add(T value) {
    if (_values.length < policy.capacity) {
      _values.add(value);
      return;
    }
    switch (policy) {
      case _DropOldestPolicy():
        _values.removeAt(0);
        _values.add(value);
      case _DropLatestPolicy():
        break;
      case _FailOnOverflowPolicy():
        _overflowed = true;
        // Retain the overflowing value rather than dropping it: the caller
        // fails the stream, so silently losing the frame would hide data.
        _values.add(value);
    }
  }

  /// Adds every value in [values] through [add].
  void addAll(Iterable<T> values) {
    for (final value in values) {
      add(value);
    }
  }

  /// Returns the buffered values in order and empties the buffer.
  List<T> drain() {
    final out = List<T>.of(_values);
    _values.clear();
    return out;
  }
}

/// Fails [sink] with the typed overflow [InterruptedFailure] and closes it.
void zfaFailOverflow<T>(EventSink<T> sink) {
  sink.addError(
    AppFailure.interrupted(message: 'stream backpressure overflow'),
  );
  sink.close();
}
