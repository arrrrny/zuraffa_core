/// Resilience middleware for flaky, degraded and metered networks
/// (zuraffa_core#348).
///
/// Three onion layers compose into a [ZfaPipeline]:
///
///  * [CircuitBreakerMiddleware] trips after repeated retryable failures and
///    fails fast (with a `retryAfter`) instead of queueing a thundering herd.
///  * [BulkheadMiddleware] bounds in-flight concurrency (and an optional
///    waiting queue) per channel.
///  * [RateLimitMiddleware] is a token bucket per channel.
///
/// Every time read goes through [ZfaClock], so a [ZfaVirtualClock] drives the
/// whole file with no real timer.
library;

import 'dart:async';
import 'dart:collection';

import '../context/zfa_clock.dart';
import '../context/zfa_context.dart';
import '../failure/app_failure.dart';
import '../failure/result.dart';
import 'zfa_middleware.dart';

/// The three states of a [CircuitBreakerMiddleware] (zuraffa_core#348).
enum ZfaCircuitState {
  /// Calls pass through; consecutive retryable failures are counted.
  closed,

  /// Calls fail fast until [CircuitBreakerMiddleware.resetTimeout] elapses.
  open,

  /// One trial call is allowed; its outcome closes or re-opens the breaker.
  halfOpen,
}

/// The mutable half of a [CircuitBreakerMiddleware].
///
/// Held in one final field so the middleware itself has only final fields (the
/// `@immutable` contract its interface declares) while the breaker's state
/// machine still advances per call.
final class _Breaker {
  ZfaCircuitState state = ZfaCircuitState.closed;
  int failures = 0;
  DateTime? openedAt;
  bool probing = false;
}

/// Fails fast instead of retrying a degraded endpoint (zuraffa_core#348).
///
/// The breaker is one state machine per instance, and an instance is one
/// channel: a pipeline is built per operation, so the composition root creates
/// one breaker per endpoint/scraper target ([channel] labels it in the typed
/// failure). It is driven entirely by [clock]:
///
///  * **closed** - calls pass. Each [Err] whose failure is retryable counts;
///    a non-retryable failure neither counts nor resets (it is a local
///    verdict, not evidence the endpoint is degraded), and an [Ok] resets the
///    count to zero.
///  * **open** - once [failureThreshold] retryable failures accumulate, or a
///    half-open probe fails, calls fail fast with an `AppFailure.network`
///    carrying `code: 'circuit_open'` and a `retryAfter` naming the wait until
///    the reset instant.
///  * **half-open** - the first call at or after the reset instant is the one
///    probe; concurrent calls still fail fast. An [Ok] closes the breaker, an
///    [Err] re-opens it with a fresh reset instant — except a cancelled probe
///    ([CancelledFailure]), the caller's verdict rather than the endpoint's:
///    it rolls the probe back to open so the next call retries it.
///
/// The type is `AppFailure.network` (retryable, with `retryAfter`) rather than
/// a new union variant: the failure vocabulary is generated from the Zorphy
/// union, and a transport-shaped, retryable failure carrying the server's wait
/// is exactly what an open breaker reports.
final class CircuitBreakerMiddleware<I, O> implements ZfaMiddleware<I, O> {
  /// Creates a breaker reading time from [clock].
  ///
  /// [failureThreshold] (default `3`) is the number of consecutive retryable
  /// failures that opens it, [resetTimeout] (default 30s) is how long it stays
  /// open before a half-open probe, and [channel] names the guarded target.
  CircuitBreakerMiddleware({
    required this.clock,
    this.failureThreshold = 3,
    this.resetTimeout = const Duration(seconds: 30),
    this.channel = 'default',
  }) {
    if (failureThreshold < 1) {
      throw ArgumentError.value(
        failureThreshold,
        'failureThreshold',
        'must allow at least one failure',
      );
    }
    if (resetTimeout <= Duration.zero) {
      throw ArgumentError.value(
        resetTimeout,
        'resetTimeout',
        'must be a positive duration',
      );
    }
  }

  /// The time source every state transition is decided on.
  final ZfaClock clock;

  /// Consecutive retryable failures that open the breaker.
  final int failureThreshold;

  /// How long the breaker stays open before it allows one probe.
  final Duration resetTimeout;

  /// The guarded endpoint or channel, named in the failure message.
  final String channel;

  final _Breaker _breaker = _Breaker();

  /// The breaker's state right now, without allowing a call.
  ///
  /// An `open` breaker whose reset instant has passed still reports `open`
  /// here: the transition to `halfOpen` happens when the next call asks for
  /// admission, because only a call can be the probe.
  ZfaCircuitState get state => _breaker.state;

  /// The retryable failures counted since the last success.
  int get consecutiveFailures => _breaker.failures;

  @override
  Future<Result<O, AppFailure>> intercept(
    I input,
    ZfaContext context,
    ZfaNext<I, O> next,
  ) async {
    final priorFailures = _breaker.failures;
    final probe = _admit();
    if (probe == null) return Err<O, AppFailure>(_openFailure());
    try {
      final result = await next(input, context);
      if (probe &&
          result is Err<O, AppFailure> &&
          result.errorOrNull is CancelledFailure) {
        // A cancelled probe is the caller's verdict, not the endpoint's: it
        // proves nothing about health, so roll it back to open instead of
        // letting it close the breaker.
        _rollbackProbe(priorFailures);
        return result;
      }
      _record(result);
      return result;
    } on AppFailure catch (failure) {
      if (probe && failure is CancelledFailure) {
        _rollbackProbe(priorFailures);
      } else {
        _recordFailure(failure);
      }
      rethrow;
    } on ZfaContextAbortedException {
      // A done context is the caller's verdict, never the endpoint's: it does
      // not answer the probe (a success would close the breaker) and it is not
      // an upstream outage (which would re-open it with a fresh reset
      // instant). An aborted probe is rolled back to what admission found, so
      // the next call retries it.
      if (probe) {
        _breaker.failures = priorFailures;
        _breaker.state = ZfaCircuitState.open;
      }
      rethrow;
    } on Object catch (error, stackTrace) {
      // A raw throw is not a typed endpoint verdict, but it must not leave the
      // machine stranded either: during a probe it is rolled back exactly like
      // an abort (the probe never answered), and it is rethrown untouched
      // because the middleware does not own its type.
      if (probe) {
        _breaker.failures = priorFailures;
        _breaker.state = ZfaCircuitState.open;
      }
      Error.throwWithStackTrace(error, stackTrace);
    } finally {
      if (probe) _breaker.probing = false;
    }
  }

  /// Admits one call: `null` rejects it, `false` is a normal pass and `true`
  /// marks it as the half-open probe.
  bool? _admit() {
    if (_breaker.state == ZfaCircuitState.open && _resetDue()) {
      _breaker.state = ZfaCircuitState.halfOpen;
    }
    switch (_breaker.state) {
      case ZfaCircuitState.closed:
        return false;
      case ZfaCircuitState.open:
        return null;
      case ZfaCircuitState.halfOpen:
        if (_breaker.probing) return null;
        _breaker.probing = true;
        // The probe starts at the trip point: a failed probe takes the count
        // one past it, so the threshold test below (and not the state) is what
        // re-opens the breaker.
        _breaker.failures = failureThreshold;
        return true;
    }
  }

  /// Whether the open breaker's reset instant has arrived.
  bool _resetDue() => !clock.now.isBefore(_breaker.openedAt!.add(resetTimeout));

  void _record(Result<O, AppFailure> result) {
    switch (result) {
      case Ok<O, AppFailure>():
        _breaker.failures = 0;
        _breaker.openedAt = null;
        _breaker.state = ZfaCircuitState.closed;
      case Err<O, AppFailure>(:final failure):
        _recordFailure(failure);
    }
  }

  /// Counts [failure], shared by a returned `Err` and a thrown one.
  void _recordFailure(AppFailure failure) {
    if (!failure.isRetryable) {
      // A local verdict still answers the probe: the endpoint responded, so
      // the half-open machine resolves to closed instead of serializing every
      // later call behind a new one-at-a-time probe.
      if (_breaker.state == ZfaCircuitState.halfOpen) {
        _breaker.failures = 0;
        _breaker.openedAt = null;
        _breaker.state = ZfaCircuitState.closed;
      }
      return;
    }
    _breaker.failures++;
    if (_breaker.failures >= failureThreshold) {
      _breaker.state = ZfaCircuitState.open;
      _breaker.openedAt = clock.now;
    }
  }

  /// Rolls a cancelled probe back to the state admission found, so the next
  /// call retries it: a cancellation proves nothing about endpoint health and
  /// must not close the breaker.
  void _rollbackProbe(int priorFailures) {
    _breaker.failures = priorFailures;
    _breaker.state = ZfaCircuitState.open;
  }

  /// The typed fast-fail: a retryable transport failure carrying the wait.
  AppFailure _openFailure() => AppFailure.network(
    message:
        'Circuit breaker "$channel" is open: failing fast instead of '
        'retrying a degraded endpoint.',
    code: 'circuit_open',
    retryAfter: _breaker.state == ZfaCircuitState.open
        ? _breaker.openedAt!.add(resetTimeout).difference(clock.now)
        : Duration.zero,
  );
}

/// The mutable half of a [BulkheadMiddleware].
final class _Bulkhead {
  int inFlight = 0;
  final Queue<_Waiter> waiting = Queue<_Waiter>();
}

/// One queued caller: the completer its slot is handed through, and whether it
/// left the queue by an abort instead (the two outcomes the waiter must tell
/// apart once it resumes).
final class _Waiter {
  final Completer<void> completer = Completer<void>();
  bool aborted = false;
}

/// Bounds in-flight concurrency per channel (zuraffa_core#348).
///
/// At most [maxConcurrent] calls run at once; up to [maxWaiting] more wait in
/// FIFO order for a slot, and a call beyond that fails fast with a typed
/// `RateLimitFailure` scoped to [channel]. Like the breaker, one instance is
/// one channel and the composition root creates one per target.
///
/// A freed slot is handed directly to the oldest waiter (the in-flight count
/// is unchanged by the hand-off), so a new call cannot overtake a queued one.
/// Admission is pure bookkeeping with no timer of its own, so it is
/// deterministic under any clock; a caller queued for a slot observes its
/// context's cancellation and deadline while it waits, and aborts with the
/// typed failure instead of holding a queue slot it can no longer use.
final class BulkheadMiddleware<I, O> implements ZfaMiddleware<I, O> {
  /// Creates a bulkhead admitting [maxConcurrent] calls and queueing
  /// [maxWaiting] more.
  BulkheadMiddleware({
    this.maxConcurrent = 4,
    this.maxWaiting = 0,
    this.channel = 'default',
  }) {
    if (maxConcurrent < 1) {
      throw ArgumentError.value(
        maxConcurrent,
        'maxConcurrent',
        'must allow at least one call',
      );
    }
    if (maxWaiting < 0) {
      throw ArgumentError.value(
        maxWaiting,
        'maxWaiting',
        'must not be negative',
      );
    }
  }

  /// The calls that may run at once.
  final int maxConcurrent;

  /// The calls that may wait for a slot; `0` rejects instead of queueing.
  final int maxWaiting;

  /// The bounded target, named in the rejection failure.
  final String channel;

  final _Bulkhead _bulkhead = _Bulkhead();

  /// The calls running right now.
  int get inFlight => _bulkhead.inFlight;

  /// The calls queued for a slot right now.
  int get waiting => _bulkhead.waiting.length;

  @override
  Future<Result<O, AppFailure>> intercept(
    I input,
    ZfaContext context,
    ZfaNext<I, O> next,
  ) async {
    // A context that is already done never takes a slot, queues for one or
    // runs: its abort is answered here, before any bookkeeping.
    context.throwIfCancelled();
    var ownsSlot = false;
    if (_bulkhead.inFlight < maxConcurrent) {
      _bulkhead.inFlight++;
      ownsSlot = true;
    } else if (_bulkhead.waiting.length + 1 > maxWaiting) {
      return Err<O, AppFailure>(
        AppFailure.rateLimit(
          message:
              'Bulkhead "$channel" is saturated: $maxConcurrent in flight '
              'and $maxWaiting waiting.',
          scope: channel,
        ),
      );
    } else {
      final waiter = _Waiter();
      _bulkhead.waiting.add(waiter);
      ownsSlot = await _awaitSlot(waiter, context);
    }
    try {
      context.throwIfCancelled();
      return await next(input, context);
    } finally {
      if (ownsSlot) _release();
    }
  }

  /// Waits for [waiter] to be handed a slot, or aborts with the context's typed
  /// failure the moment it is cancelled or its deadline passes.
  ///
  /// Answers whether a slot was acquired: `false` only when the abort won and
  /// the waiter left the queue without one. A hand-off that races the abort
  /// still owns its slot (answered `true`), so the caller releases it.
  Future<bool> _awaitSlot(_Waiter waiter, ZfaContext context) async {
    final detach = context.cancellation.addCancelListener(() {
      _abort(waiter, context.abortFailure!);
    });
    Timer? deadline;
    final until = context.deadline;
    if (until != null) {
      // The wait and the verdict come from one time source: the context
      // clock schedules the deadline, and `abortFailure` reads the deadline
      // against that same clock. A virtual clock therefore drives this path
      // with no real timer.
      deadline = context.clock.createTimer(
        until.difference(context.clock.now),
        () {
          _abort(
            waiter,
            context.abortFailure ??
                AppFailure.timeout(message: 'Deadline exceeded'),
          );
        },
      );
    }
    try {
      await waiter.completer.future;
      return true;
    } on ZfaContextAbortedException {
      // A hand-off that raced the abort completed the waiter first: the slot
      // is ours even though the abort is the answer. Otherwise the abort won
      // and the waiter left the queue without a slot.
      if (!waiter.aborted) return true;
      rethrow;
    } finally {
      detach();
      deadline?.cancel();
    }
  }

  /// Aborts [waiter] unless its slot was already handed over.
  ///
  /// Removing it from the queue and completing it are one step: a waiter still
  /// queued is one no [_release] has served, so the two never double-complete.
  void _abort(_Waiter waiter, AppFailure failure) {
    if (!_bulkhead.waiting.remove(waiter)) return;
    waiter.aborted = true;
    waiter.completer.completeError(ZfaContextAbortedException(failure));
  }

  /// Frees this call's slot, handing it to the oldest waiter when one exists.
  void _release() {
    if (_bulkhead.waiting.isNotEmpty) {
      _bulkhead.waiting.removeFirst().completer.complete();
      return;
    }
    _bulkhead.inFlight--;
  }
}

/// The mutable half of a [RateLimitMiddleware]: the token bucket.
final class _Bucket {
  _Bucket(this.tokens, this.lastRefillMicros);

  int tokens;
  int lastRefillMicros;
}

/// A token bucket per channel, driven by [ZfaClock] (zuraffa_core#348).
///
/// The bucket starts full at [maxTokens] and refills one token per
/// [refillInterval] of simulated or wall time, capped at [maxTokens]. Each
/// admitted call spends one token; a call with none available fails fast with
/// a typed `RateLimitFailure` whose `retryAfter` is the wait until the next
/// token. Because refill is computed from [clock], a [ZfaVirtualClock] makes
/// the whole schedule exact and instant.
final class RateLimitMiddleware<I, O> implements ZfaMiddleware<I, O> {
  /// Creates a bucket of [maxTokens] refilling every [refillInterval].
  RateLimitMiddleware({
    required this.clock,
    this.maxTokens = 10,
    this.refillInterval = const Duration(seconds: 1),
    this.channel = 'default',
  }) : _bucket = _Bucket(maxTokens, clock.now.microsecondsSinceEpoch) {
    if (maxTokens < 1) {
      throw ArgumentError.value(
        maxTokens,
        'maxTokens',
        'must allow at least one token',
      );
    }
    if (refillInterval <= Duration.zero) {
      throw ArgumentError.value(
        refillInterval,
        'refillInterval',
        'must be a positive duration',
      );
    }
  }

  /// The time source the refill schedule is computed from.
  final ZfaClock clock;

  /// The bucket's capacity, and the burst it allows.
  final int maxTokens;

  /// How long one token takes to refill.
  final Duration refillInterval;

  /// The limited target, named in the failure's scope.
  final String channel;

  final _Bucket _bucket;

  int get _refillMicros => refillInterval.inMicroseconds;

  /// The tokens available right now, as elapsed refill projects them.
  ///
  /// A read-only projection: unlike a call, reading it neither advances the
  /// refill cursor nor spends a token, so a read cannot change the bucket's
  /// future refill schedule.
  int get availableTokens {
    final elapsed = clock.now.microsecondsSinceEpoch - _bucket.lastRefillMicros;
    if (elapsed < _refillMicros) return _bucket.tokens;
    // `clamp` rather than `math.min`: `min(a, b)` and `min(b, a)` are the same
    // call, so a mutant that swaps the arguments cannot be killed by any test.
    // A cap expressed as a range has one order.
    return (_bucket.tokens + elapsed ~/ _refillMicros).clamp(0, maxTokens);
  }

  @override
  Future<Result<O, AppFailure>> intercept(
    I input,
    ZfaContext context,
    ZfaNext<I, O> next,
  ) async {
    // A done context (cancelled, past deadline, out of budget) is the
    // caller's verdict, never the endpoint's: answer it without touching the
    // bucket, so a rejected request cannot spend a rate-limit token.
    final abort = context.abortFailure;
    if (abort != null) return Err<O, AppFailure>(abort);
    final nowMicros = _refill();
    if (_bucket.tokens == 0) {
      return Err<O, AppFailure>(
        AppFailure.rateLimit(
          message:
              'Rate limit "$channel" is exhausted: '
              '$maxTokens per $refillInterval.',
          scope: channel,
          retryAfter: _waitForToken(nowMicros),
        ),
      );
    }
    _bucket.tokens--;
    return next(input, context);
  }

  /// Credits every whole [refillInterval] elapsed since the last refill, and
  /// answers the instant it measured.
  ///
  /// A backward wall-clock step (an NTP correction) is not negative elapsed
  /// time: the cursor is rebased on the new now, so the bucket refills after
  /// one interval instead of freezing until wall time catches up.
  ///
  /// The consumed time is always dropped from `lastRefillMicros`, even when
  /// the bucket is full, so a long idle period does not bank a burst that
  /// would refill instantly the moment one token is spent.
  int _refill() {
    final nowMicros = clock.now.microsecondsSinceEpoch;
    final elapsed = nowMicros - _bucket.lastRefillMicros;
    if (elapsed.isNegative) {
      _bucket.lastRefillMicros = nowMicros;
      return nowMicros;
    }
    if (elapsed < _refillMicros) return nowMicros;
    final periods = elapsed ~/ _refillMicros;
    _bucket.lastRefillMicros += periods * _refillMicros;
    _bucket.tokens = (_bucket.tokens + periods).clamp(0, maxTokens);
    return nowMicros;
  }

  /// The wait until the next token, for the failure's `retryAfter`.
  ///
  /// Read against the instant [_refill] measured, which is never before the
  /// cursor: the answer is positive and at most one interval, so a clock step
  /// can neither make it negative nor inflate it.
  Duration _waitForToken(int nowMicros) => Duration(
    microseconds: _bucket.lastRefillMicros + _refillMicros - nowMicros,
  );
}
