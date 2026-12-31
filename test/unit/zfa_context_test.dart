import 'dart:async';

import 'package:test/test.dart';
import 'package:zuraffa_core/zuraffa_core.dart';

final _clock = ZfaVirtualClock.atEpoch(DateTime.utc(2026, 1, 15, 12, 0, 0));

void main() {
  group('ZfaContext', () {
    test('root builds a live context with identity and unlimited budget', () {
      final ctx = ZfaContext.root();
      expect(ctx.traceId, isNotEmpty);
      expect(ctx.spanId, isNotEmpty);
      expect(ctx.deadline, isNull);
      expect(ctx.metadata, isEmpty);
      expect(ctx.isDone, isFalse);
      expect(ctx.throwIfCancelled, returnsNormally);
    });

    test('child shares the trace id and derives a fresh span id', () {
      final root = ZfaContext.root();
      final child = root.child();
      expect(child.traceId, root.traceId);
      expect(child.spanId, isNot(root.spanId));
    });

    test('child merges metadata over the parent', () {
      final root = ZfaContext.root();
      final withMeta = ZfaContext(
        traceId: root.traceId,
        spanId: root.spanId,
        deadline: null,
        cancellation: root.cancellation,
        budget: root.budget,
        metadata: const <String, Object>{'a': 1, 'b': 2},
      );
      final child = withMeta.child(metadata: const <String, Object>{'b': 3});
      expect(child.metadata['a'], 1);
      expect(child.metadata['b'], 3);
    });

    test('cancelling the root makes the child done and throws', () {
      final root = ZfaContext.root();
      final child = root.child();
      root.cancellation.cancel('root-cancel');
      expect(child.isDone, isTrue);
      expect(
        child.throwIfCancelled,
        throwsA(
          isA<ZfaContextAbortedException>()
              .having((e) => e.failure, 'failure', isA<CancelledFailure>())
              .having(
                (e) => e.failure.message,
                'failure.message',
                contains('root-cancel'),
              ),
        ),
      );
    });

    test('an expired deadline makes the context done and throws a timeout', () {
      final ctx = ZfaContext.root(
        clock: _clock,
        deadline: _clock.now.subtract(const Duration(seconds: 1)),
      );
      expect(ctx.isExpired(), isTrue);
      expect(ctx.isDone, isTrue);
      expect(
        ctx.throwIfCancelled,
        throwsA(
          isA<ZfaContextAbortedException>()
              .having((e) => e.failure, 'failure', isA<TimeoutFailure>())
              .having(
                (e) => e.failure.message,
                'failure.message',
                contains('Deadline'),
              ),
        ),
      );
    });

    test('a future deadline is not expired', () {
      final ctx = ZfaContext.root(
        clock: _clock,
        deadline: _clock.now.add(const Duration(hours: 1)),
      );
      expect(ctx.isExpired(), isFalse);
      expect(ctx.throwIfCancelled, returnsNormally);
    });

    test('isExpired honours an explicit now', () {
      final deadline = DateTime(2030, 1, 1);
      final ctx = ZfaContext.root(deadline: deadline);
      expect(ctx.isExpired(DateTime(2029, 1, 1)), isFalse);
      expect(ctx.isExpired(DateTime(2031, 1, 1)), isTrue);
    });

    test('an exhausted budget makes the context done and throws', () {
      final root = ZfaContext.root(
        budget: const CostBudget(maxTokens: 5, maxUsd: 1.0, maxRequests: 3),
      );
      final spent = ZfaContext(
        traceId: root.traceId,
        spanId: root.spanId,
        deadline: null,
        cancellation: root.cancellation,
        budget: root.budget.add(tokens: 5),
      );
      expect(spent.isDone, isTrue);
      expect(
        spent.throwIfCancelled,
        throwsA(isA<ZfaContextAbortedException>()),
      );
    });

    test('child inherits the parent deadline and budget', () {
      final deadline = _clock.now.add(const Duration(hours: 1));
      final root = ZfaContext.root(
        clock: _clock,
        deadline: deadline,
        budget: const CostBudget(maxTokens: 9, maxUsd: 1.0, maxRequests: 1),
      );
      final child = root.child();
      expect(child.deadline, deadline);
      expect(child.budget, root.budget);
    });

    test('equality and hashCode reflect the carried values', () {
      final a = ZfaContext.root();
      final b = ZfaContext(
        traceId: a.traceId,
        spanId: a.spanId,
        deadline: a.deadline,
        cancellation: a.cancellation,
        budget: a.budget,
        ids: a.ids,
      );
      expect(a, b);
      expect(a.hashCode, b.hashCode);
      expect(a, isNot(a.child()));
    });

    test('equality is false when metadata keys differ', () {
      final base = ZfaContext.root();
      final left = ZfaContext(
        traceId: base.traceId,
        spanId: base.spanId,
        deadline: base.deadline,
        cancellation: base.cancellation,
        budget: base.budget,
        metadata: const <String, Object>{'a': 1},
      );
      final right = ZfaContext(
        traceId: base.traceId,
        spanId: base.spanId,
        deadline: base.deadline,
        cancellation: base.cancellation,
        budget: base.budget,
        metadata: const <String, Object>{'b': 1},
      );
      expect(left, isNot(right));
    });

    test('equality holds when metadata maps are equal', () {
      final base = ZfaContext.root();
      final left = ZfaContext(
        traceId: base.traceId,
        spanId: base.spanId,
        deadline: base.deadline,
        cancellation: base.cancellation,
        budget: base.budget,
        metadata: const <String, Object>{'a': 1, 'b': 2},
      );
      final right = ZfaContext(
        traceId: base.traceId,
        spanId: base.spanId,
        deadline: base.deadline,
        cancellation: base.cancellation,
        budget: base.budget,
        metadata: const <String, Object>{'a': 1, 'b': 2},
      );
      expect(left, right);
    });

    test(
      'equality is false when a metadata value differs under the same key',
      () {
        final base = ZfaContext.root();
        final left = ZfaContext(
          traceId: base.traceId,
          spanId: base.spanId,
          deadline: base.deadline,
          cancellation: base.cancellation,
          budget: base.budget,
          metadata: const <String, Object>{'a': 1},
        );
        final right = ZfaContext(
          traceId: base.traceId,
          spanId: base.spanId,
          deadline: base.deadline,
          cancellation: base.cancellation,
          budget: base.budget,
          metadata: const <String, Object>{'a': 2},
        );
        expect(left, isNot(right));
      },
    );

    test('equality is false when metadata maps differ in length', () {
      final base = ZfaContext.root();
      final left = ZfaContext(
        traceId: base.traceId,
        spanId: base.spanId,
        deadline: base.deadline,
        cancellation: base.cancellation,
        budget: base.budget,
        metadata: const <String, Object>{'a': 1},
      );
      final right = ZfaContext(
        traceId: base.traceId,
        spanId: base.spanId,
        deadline: base.deadline,
        cancellation: base.cancellation,
        budget: base.budget,
        metadata: const <String, Object>{'a': 1, 'b': 2},
      );
      expect(left, isNot(right));
    });

    test('trace and span ids are 16-char hex, span derived from trace', () {
      // A pinned clock is what makes the derivation observable: the default
      // source reads the context clock, so two ids minted under one instant
      // differ only by their slot.
      final ctx = ZfaContext.root(clock: ZfaVirtualClock(155));
      expect(ctx.traceId.length, 16);
      expect(ctx.spanId.length, 16);
      int.parse(ctx.traceId, radix: 16);
      int.parse(ctx.spanId, radix: 16);
      // Both ids come from the clock-bound default source at one pinned
      // instant, so the trace takes the first slot and the span the next one:
      // span - trace == 1.
      final delta =
          int.parse(ctx.spanId, radix: 16) - int.parse(ctx.traceId, radix: 16);
      expect(delta, 1);
    });

    test('toString reports trace and span ids', () {
      final ctx = ZfaContext.root();
      expect(ctx.toString(), contains(ctx.traceId));
    });

    test('successive root constructions under an advancing clock are unique', () {
      // The default source is a function of the clock, so uniqueness is bought
      // by time advancing — never by an isolate-wide counter. A ticking clock
      // makes that contract deterministic instead of a wall-clock race.
      final clock = _TickingClock(DateTime.utc(2026, 1, 1));
      final ids = <String>{};
      for (var i = 0; i < 100; i++) {
        final ctx = ZfaContext.root(clock: clock);
        ids.add(ctx.traceId);
        ids.add(ctx.spanId);
      }
      expect(ids.length, 200, reason: 'all 200 ids must be unique');
    });

    test('rapid child constructions produce unique span ids', () {
      final root = ZfaContext.root();
      final spanIds = <String>{};
      for (var i = 0; i < 100; i++) {
        spanIds.add(root.child().spanId);
      }
      expect(spanIds.length, 100, reason: 'all 100 span ids must be unique');
    });
  });

  // zuraffa_core#73 — the one-line abort guard every generated use-case body
  // emits first. The CHECK ORDER is the contract: cancellation, then deadline,
  // then budget. It is deterministic on purpose, so a context that is done in
  // zuraffa_core#73 / #79 — the one-line abort guard every generated use-case
  // body emits first. The CHECK ORDER is the contract: cancellation, then
  // deadline, then budget. It is deterministic on purpose, so a context that
  // is done in more than one dimension always reports the same, most-specific
  // abort. Since #79 (ruling Q3) the abort is ALWAYS the ZfaContextAbortedException
  // wrapper carrying the typed AppFailure — never a bare AppFailure — so the
  // runner catches the wrapper uniformly and passes `.failure` on.
  group('ZfaContext.throwIfCancelled', () {
    Matcher aborts(Matcher isVariant) => throwsA(
      isA<ZfaContextAbortedException>().having(
        (e) => e.failure,
        'failure',
        isVariant,
      ),
    );

    test('returns normally on a live context', () {
      expect(ZfaContext.root().throwIfCancelled, returnsNormally);
    });

    test('throws a wrapped CancelledFailure when the token is cancelled', () {
      final ctx = ZfaContext.root();
      ctx.cancellation.cancel('stop');
      expect(
        ctx.throwIfCancelled,
        aborts(
          isA<CancelledFailure>()
              .having((f) => f.message, 'message', contains('stop'))
              .having((f) => f.isRetryable, 'isRetryable', isFalse),
        ),
      );
    });

    test('throws a wrapped TimeoutFailure when the deadline has passed', () {
      final ctx = ZfaContext.root(
        clock: _clock,
        deadline: _clock.now.subtract(const Duration(seconds: 1)),
      );
      expect(
        ctx.throwIfCancelled,
        aborts(
          isA<TimeoutFailure>()
              .having((f) => f.message, 'message', contains('Deadline'))
              .having((f) => f.isRetryable, 'isRetryable', isTrue),
        ),
      );
    });

    test(
      'throws a wrapped PolicyDeniedFailure when the budget is exhausted',
      () {
        final exhausted = const CostBudget(
          maxTokens: 10,
          maxUsd: 0,
          maxRequests: 0,
        ).add(tokens: 10);
        final ctx = ZfaContext.root(budget: exhausted);
        expect(
          ctx.throwIfCancelled,
          aborts(
            isA<PolicyDeniedFailure>()
                .having((f) => f.message, 'message', contains('CostBudget'))
                .having((f) => f.isRetryable, 'isRetryable', isFalse),
          ),
        );
      },
    );

    test(
      'checks cancellation BEFORE the deadline (order is deterministic)',
      () {
        // Done in two dimensions at once: the cancellation must win.
        final ctx = ZfaContext.root(
          clock: _clock,
          deadline: _clock.now.subtract(const Duration(seconds: 1)),
        );
        ctx.cancellation.cancel('wins');
        expect(ctx.throwIfCancelled, aborts(isA<CancelledFailure>()));
      },
    );

    test('checks the deadline BEFORE the budget (order is deterministic)', () {
      // Done in two dimensions at once, with a live token: the deadline wins.
      final exhausted = const CostBudget(
        maxTokens: 10,
        maxUsd: 0,
        maxRequests: 0,
      ).add(tokens: 10);
      final ctx = ZfaContext.root(
        clock: _clock,
        deadline: _clock.now.subtract(const Duration(seconds: 1)),
        budget: exhausted,
      );
      expect(ctx.throwIfCancelled, aborts(isA<TimeoutFailure>()));
    });

    test('never throws a bare AppFailure (#79 ruling Q3)', () {
      // `on AppFailure` must NOT catch the abort, so a caller that only
      // handles failures cannot accidentally swallow a cooperative abort.
      final cancelled = ZfaContext.root();
      cancelled.cancellation.cancel('wrapped');
      Object? caught;
      try {
        cancelled.throwIfCancelled();
      } on AppFailure catch (failure) {
        caught = failure;
      } on ZfaContextAbortedException catch (e) {
        caught = e;
      }
      expect(caught, isA<ZfaContextAbortedException>());
    });

    test('ZfaContextAbortedException exposes the typed failure and a readable toString', () {
      final cancelled = ZfaContext.root();
      cancelled.cancellation.cancel('boom');
      try {
        cancelled.throwIfCancelled();
        fail('expected ZfaContextAbortedException');
      } on ZfaContextAbortedException catch (e) {
        expect(e.failure, isA<CancelledFailure>());
        expect(e.message, contains('boom'));
        expect(e.toString(), contains('ZfaContextAbortedException'));
        expect(e.toString(), contains('boom'));
      }
    });

    test('root accepts explicit traceId, cancellation and clock overrides', () {
      final token = CancellationToken()..cancel('preset');
      final clock = ZfaVirtualClock(7);
      final ctx = ZfaContext.root(
        traceId: 'trace-explicit',
        cancellation: token,
        clock: clock,
      );
      expect(ctx.traceId, 'trace-explicit');
      // A root span is a span: it never aliases the trace it belongs to, not
      // even when the caller pins the trace id (zuraffa_core#155).
      expect(ctx.spanId, isNot('trace-explicit'));
      expect(ctx.cancellation, same(token));
      expect(ctx.clock, same(clock));
      expect(
        ctx.throwIfCancelled,
        aborts(
          isA<CancelledFailure>().having(
            (f) => f.message,
            'm',
            contains('preset'),
          ),
        ),
      );
    });

    test('root still mints a fresh identity when no overrides are given', () {
      final a = ZfaContext.root();
      final b = ZfaContext.root();
      expect(a.traceId, isNot(b.traceId));
      expect(a.clock, isA<ZfaSystemClock>());
      expect(a.cancellation.isCancelled, isFalse);
    });

    test('every ZfaClock exposes nowMillis in epoch milliseconds', () {
      final virtual = ZfaVirtualClock.atEpoch(
        DateTime.fromMillisecondsSinceEpoch(1767225600000, isUtc: true),
      );
      expect(virtual.nowMillis, 1767225600000);
      virtual.advance(const Duration(milliseconds: 1500));
      expect(virtual.nowMillis, 1767225601500);
      final system = const ZfaSystemClock();
      expect(
        system.nowMillis,
        closeTo(DateTime.now().millisecondsSinceEpoch, 60000),
      );
    });

    test(
      'abortFailure is the typed probe of cancellation without throwing',
      () {
        final live = ZfaContext.root();
        expect(live.abortFailure, isNull);

        final token = CancellationToken();
        final context = ZfaContext.root(cancellation: token);
        expect(context.abortFailure, isNull);
        token.cancel('halt');
        final failure = context.abortFailure;
        expect(failure, isA<CancelledFailure>());
        expect(failure!.message, contains('halt'));
      },
    );

    test('the abort wrapper appends a stack trace only when it has one', () {
      // The `Exception.message` contract carries the failure; the trace is an
      // OPTIONAL suffix, so its presence is observable in the wrapper's text.
      final failure = AppFailure.cancelled(message: 'halt');
      final bare = ZfaContextAbortedException(failure);
      expect(bare.toString(), 'ZfaContextAbortedException: $failure');
      expect(bare.toString(), isNot(contains('\n')));

      final trace = StackTrace.fromString('#0 frame');
      final traced = ZfaContextAbortedException(failure, stackTrace: trace);
      expect(traced.toString(), 'ZfaContextAbortedException: $failure\n$trace');
    });

    test('withoutCancellation keeps identity and re-bounds the deadline', () {
      // Compensation must not inherit the parent's poisoning: a fresh token, an
      // unlimited budget, and a bounded 30-second cleanup window off the
      // inherited clock.
      final clock = ZfaVirtualClock(0);
      final ctx = ZfaContext.root(
        clock: clock,
        metadata: const <String, Object>{'k': 'v'},
      );
      ctx.cancellation.cancel('root-cancel');
      final cleanup = ctx.withoutCancellation();
      expect(cleanup.traceId, ctx.traceId);
      expect(cleanup.spanId, ctx.spanId);
      expect(cleanup.metadata, ctx.metadata);
      expect(cleanup.clock, same(clock));
      expect(cleanup.deadline, clock.now.add(const Duration(seconds: 30)));
      expect(cleanup.cancellation.isCancelled, isFalse);
      expect(cleanup.budget.isExhausted, isFalse);
      expect(cleanup.isDone, isFalse);
    });

    test('root carries the market and derived contexts preserve it', () {
      const market = ZfaMarketContext(
        languageTag: 'tr',
        countryCode: 'TR',
        currencyCode: 'TRY',
        timeZoneId: 'Europe/Istanbul',
        isRtl: false,
      );
      final ctx = ZfaContext.root(market: market);
      expect(ctx.market, market);
      expect(ctx.child().market, market);
      expect(ctx.withoutCancellation().market, market);
      expect(ZfaContext.root().market, isNull);
    });

    test('equality and hashCode include the market', () {
      final base = ZfaContext.root();
      ZfaContext withMarket(ZfaMarketContext market) => ZfaContext(
        traceId: base.traceId,
        spanId: base.spanId,
        deadline: base.deadline,
        cancellation: base.cancellation,
        budget: base.budget,
        ids: base.ids,
        market: market,
      );

      const tr = ZfaMarketContext(
        languageTag: 'tr',
        countryCode: 'TR',
        currencyCode: 'TRY',
        timeZoneId: 'Europe/Istanbul',
        isRtl: false,
      );
      const ar = ZfaMarketContext(
        languageTag: 'ar',
        countryCode: 'SA',
        currencyCode: 'SAR',
        timeZoneId: 'Asia/Riyadh',
        isRtl: true,
      );
      expect(withMarket(tr), isNot(withMarket(ar)));
      expect(withMarket(tr), isNot(base));
      expect(withMarket(tr).hashCode, isNot(withMarket(ar).hashCode));
      expect(withMarket(tr).hashCode, withMarket(tr).hashCode);
    });
  });

  // Issue #109 — `CostBudget` had no meter, so `isDone`'s exhaustion branch was
  // unreachable from inside the kernel. These tests reach it THROUGH the
  // ledger: they record spend and assert the context observes it.
  group('ZfaContext × ZfaCostLedger', () {
    const limits = CostBudget(maxTokens: 4, maxUsd: 1.0, maxRequests: 2);

    test('root adopts the ledger ceilings and reads its live spend', () {
      final ledger = ZfaCostLedger(limits: limits);

      final ctx = ZfaContext.root(costLedger: ledger);

      expect(ctx.budget.maxTokens, 4);
      expect(ctx.budget.spentTokens, 0);
      expect(ctx.isDone, isFalse);
      expect(ctx.abortFailure, isNull);
    });

    test('driving the ledger to exhaustion makes isDone true (#109)', () {
      final ledger = ZfaCostLedger(limits: limits);
      final ctx = ZfaContext.root(costLedger: ledger);

      ledger.recordCost(tokens: 2);
      expect(ctx.isDone, isFalse);

      final exhausted = ledger.recordCost(tokens: 2);

      expect(exhausted.isErr, isTrue);
      expect(ctx.budget.isExhausted, isTrue);
      expect(ctx.isDone, isTrue);
      expect(ctx.abortFailure, isA<PolicyDeniedFailure>());
      expect(
        ctx.throwIfCancelled,
        throwsA(
          isA<ZfaContextAbortedException>()
              .having((e) => e.failure, 'failure', isA<PolicyDeniedFailure>())
              .having(
                (e) => e.failure.message,
                'message',
                contains('CostBudget'),
              ),
        ),
      );
    });

    test('a pre-spent ceiling aborts the context before any spend', () {
      // The ledger is built on a budget that already carries its tokens, so
      // `budget` reports an exhausted snapshot from the start: `isDone` must
      // agree with the very value it is derived from.
      final ledger = ZfaCostLedger(
        limits: const CostBudget(
          maxTokens: 4,
          maxUsd: 1.0,
          maxRequests: 2,
        ).add(tokens: 4),
      );

      final ctx = ZfaContext.root(costLedger: ledger);

      expect(ctx.budget.isExhausted, isTrue);
      expect(ctx.isDone, isTrue);
      expect(ctx.abortFailure, isA<PolicyDeniedFailure>());
    });

    test('a child context observes the same ledger', () {
      final ledger = ZfaCostLedger(limits: limits);
      final child = ZfaContext.root(costLedger: ledger).child();

      ledger.recordCost(tokens: 4);

      expect(child.isDone, isTrue);
      expect(child.budget.isExhausted, isTrue);
    });

    test('a pinned budget is superseded by the ledger it is read through', () {
      // Both supplied: the ledger owns the meter, so its ceilings and spend
      // are what `budget` reports.
      final ledger = ZfaCostLedger(
        limits: const CostBudget(maxTokens: 2, maxUsd: 1.0, maxRequests: 2),
      );
      final ctx = ZfaContext.root(
        budget: const CostBudget.unlimited(),
        costLedger: ledger,
      );

      ledger.recordCost(tokens: 2);

      expect(ctx.budget.maxTokens, 2);
      expect(ctx.isDone, isTrue);
    });

    test('a child keeps the fixed budget it was built with, not the spend at '
        'spawn time', () {
      // `_fixedBudget` is "the budget the context was built with" and is what
      // equality compares; it must not become the parent's live snapshot.
      const pinned = CostBudget.unlimited();
      final ledger = ZfaCostLedger(
        limits: const CostBudget(maxTokens: 10, maxUsd: 1.0, maxRequests: 5),
      );
      final parent = ZfaContext.root(budget: pinned, costLedger: ledger);
      ledger.recordCost(tokens: 4);

      final child = parent.child();

      expect(child.budget.spentTokens, 4, reason: 'the ledger owns the getter');
      final rebuilt = ZfaContext(
        traceId: parent.traceId,
        spanId: child.spanId,
        deadline: parent.deadline,
        cancellation: child.cancellation,
        budget: pinned,
        costLedger: ledger,
        metadata: child.metadata,
        clock: parent.clock,
        ids: parent.ids,
      );
      expect(child, rebuilt);
      expect(child.hashCode, rebuilt.hashCode);
    });

    test('withoutCancellation drops the ledger so cleanup is not poisoned', () {
      final ledger = ZfaCostLedger(limits: limits);
      final ctx = ZfaContext.root(costLedger: ledger);
      ledger.recordCost(tokens: 4);
      expect(ctx.isDone, isTrue);

      final cleanup = ctx.withoutCancellation();

      expect(cleanup.isDone, isFalse);
      expect(cleanup.budget.isExhausted, isFalse);
      expect(cleanup.budget.maxTokens, 0);
    });
  });

  // zuraffa_core#155 — root identity comes from the id service and the clock,
  // never from the wall clock, and a root span is always a span.
  group('ZfaContext.root identity source', () {
    test('two roots under one virtual clock and one id service mint identical '
        'ids', () {
      final clock = ZfaVirtualClock(155);

      final first = ZfaContext.root(clock: clock, ids: _ScriptedIds());
      final second = ZfaContext.root(clock: clock, ids: _ScriptedIds());

      expect(first.traceId, second.traceId);
      expect(first.spanId, second.spanId);
      expect(first.traceId, 'seq-0');
      expect(first.spanId, 'seq-1');
    });

    test('two roots in one clock tick share an identity — supply ids for '
        'distinct ones', () {
      final clock = ZfaVirtualClock(155);

      final first = ZfaContext.root(clock: clock);
      final second = ZfaContext.root(clock: clock);

      expect(
        first.traceId,
        second.traceId,
        reason: 'the default source derives from the tick alone',
      );
      expect(first.spanId, second.spanId);
      expect(first.traceId, isNot(first.spanId));

      // A host-supplied source is the fix the docs name: one shared sequence
      // makes two roots in the same tick distinct.
      final ids = _ScriptedIds();
      final distinct = ZfaContext.root(clock: clock, ids: ids);
      final other = ZfaContext.root(clock: clock, ids: ids);
      expect(distinct.traceId, isNot(other.traceId));
    });

    test('roots under an advancing clock are distinct', () {
      final clock = _TickingClock(DateTime.utc(2026, 1, 1));

      final first = ZfaContext.root(clock: clock);
      final second = ZfaContext.root(clock: clock);

      expect(first.traceId, isNot(second.traceId));
      expect(first.spanId, isNot(second.spanId));
    });

    test('a root span never aliases the trace id, even for a degenerate '
        'source', () {
      final ctx = ZfaContext.root(
        traceId: 'id-fixed',
        ids: _ConstantIds('id-fixed'),
        clock: ZfaVirtualClock(155),
      );

      expect(ctx.traceId, 'id-fixed');
      expect(ctx.spanId, isNot(ctx.traceId));
      expect(ctx.spanId, 'span-id-fixed');
    });

    test('a supplied source mints the trace id when none is pinned', () {
      final ctx = ZfaContext.root(
        ids: _ScriptedIds(),
        clock: ZfaVirtualClock(155),
      );

      expect(ctx.traceId, 'seq-0');
      expect(ctx.spanId, 'seq-1');
    });

    test('child span ids come from the same source and never repeat', () {
      final root = ZfaContext.root(
        ids: _ScriptedIds(),
        clock: ZfaVirtualClock(155),
      );

      final child = root.child();
      final sibling = root.child();

      expect(child.spanId, 'seq-2');
      expect(sibling.spanId, 'seq-3');
      expect(root.idSource, same(child.idSource));
      expect(child.traceId, root.traceId);
    });

    test('the default source derives each id from the clock instant', () {
      // Pinned exactly, not just "16 chars": the derivation is the contract a
      // proof replays, so an arithmetic change must be visible.
      final epoch = DateTime.utc(2026, 1, 1);
      final ctx = ZfaContext.root(clock: ZfaVirtualClock.atEpoch(epoch));
      final micros = epoch.microsecondsSinceEpoch;

      expect(int.parse(ctx.traceId, radix: 16), micros * 8);
      expect(int.parse(ctx.spanId, radix: 16), micros * 8 + 1);
    });

    test('a directly constructed context falls back to the isolate source', () {
      final bare = ZfaContext(
        traceId: 'trace-bare',
        spanId: 'span-bare',
        deadline: null,
        cancellation: CancellationToken(),
        budget: const CostBudget.unlimited(),
      );
      final child = bare.child();

      expect(bare.ids, isNull);
      expect(bare.idSource, same(child.idSource));
      expect(child.spanId, isNotEmpty);
      expect(child.spanId, isNot(bare.spanId));
      expect(child.spanId.length, 16);
    });

    test('withoutCancellation keeps the identity source', () {
      final root = ZfaContext.root(
        ids: _ScriptedIds(),
        clock: ZfaVirtualClock(155),
      );

      final cleanup = root.withoutCancellation();

      expect(cleanup.idSource, same(root.idSource));
      expect(cleanup.spanId, root.spanId);
    });

    test('the id source is part of the context identity', () {
      final root = ZfaContext.root(
        ids: _ScriptedIds(),
        clock: ZfaVirtualClock(1),
      );
      final sameSource = ZfaContext(
        traceId: root.traceId,
        spanId: root.spanId,
        deadline: root.deadline,
        cancellation: root.cancellation,
        budget: root.budget,
        clock: root.clock,
        ids: root.ids,
      );
      final otherSource = ZfaContext(
        traceId: root.traceId,
        spanId: root.spanId,
        deadline: root.deadline,
        cancellation: root.cancellation,
        budget: root.budget,
        clock: root.clock,
        ids: _ScriptedIds(),
      );

      expect(sameSource, root);
      expect(sameSource.hashCode, root.hashCode);
      expect(otherSource, isNot(root));
    });
  });

  // Issue #658 — ZfaContext integrity defects: an unstable hashCode on
  // non-empty metadata (hashAllUnordered over fresh MapEntry identity), an
  // aliased caller metadata map, and a null stack trace on the abort. The
  // default id source also derives ids in 53-bit arithmetic on f64-backed
  // platforms; the derivation pin below guards that formula across the f64
  // boundary (the red-first facets — hashCode, immutability, stack trace —
  // fail on the unfixed VM tree; the derivation pin is green-before by
  // construction on the VM because the f64 bug is web-only).
  group('issue #658 — context integrity', () {
    test('hashCode is stable across reads on non-empty metadata (#658)', () {
      final ctx = ZfaContext.root(metadata: <String, Object>{'k': 'v', 'n': 2});
      expect(
        ctx.hashCode,
        ctx.hashCode,
        reason:
            'hashCode must derive from key/value pairs, not MapEntry identity',
      );
    });

    test('equal contexts with non-empty non-const metadata match in a HashSet (#658)', () {
      final base = ZfaContext.root();
      ZfaContext withMeta(Map<String, Object> metadata) => ZfaContext(
        traceId: base.traceId,
        spanId: base.spanId,
        deadline: base.deadline,
        cancellation: base.cancellation,
        budget: base.budget,
        ids: base.ids,
        metadata: metadata,
      );
      final left = withMeta(<String, Object>{'k': 'v', 'n': 2});
      final right = withMeta(<String, Object>{'k': 'v', 'n': 2});
      expect(left, right, reason: 'equal identity and metadata');
      expect(left.hashCode, right.hashCode);
      final set = <ZfaContext>{left, right};
      expect(
        set.length,
        1,
        reason: 'equal contexts must collapse in a HashSet',
      );
    });

    test('root snapshots metadata: caller mutations and writes have no effect (#658)', () {
      final caller = <String, Object>{'k': 'v1'};
      final ctx = ZfaContext.root(metadata: caller);
      caller['k'] = 'MUTATED'; // caller mutates its map after construction
      caller['added'] = true;
      expect(ctx.metadata['k'], 'v1', reason: 'root must snapshot metadata');
      expect(ctx.metadata.containsKey('added'), isFalse);
      expect(
        () {
          ctx.metadata['x'] = 1;
        },
        throwsUnsupportedError,
        reason: 'root metadata must be an unmodifiable snapshot',
      );
    });

    test('child snapshots merged metadata and rejects later writes (#658)', () {
      final parent = ZfaContext.root(metadata: <String, Object>{'p': 1});
      final childMap = <String, Object>{'c': 2};
      final child = parent.child(metadata: childMap);
      childMap['c'] = 999; // caller mutates its map after child()
      expect(
        child.metadata['c'],
        2,
        reason: 'child must snapshot merged metadata',
      );
      expect(
        () {
          child.metadata['x'] = 1;
        },
        throwsUnsupportedError,
        reason: 'child metadata must be an unmodifiable snapshot',
      );
    });

    test('throwIfCancelled captures a StackTrace on the abort (#658)', () {
      final ctx = ZfaContext.root();
      ctx.cancellation.cancel('boom');
      try {
        ctx.throwIfCancelled();
        fail('expected ZfaContextAbortedException');
      } on ZfaContextAbortedException catch (e) {
        expect(
          e.stackTrace,
          isNotNull,
          reason: 'the abort must carry its trace',
        );
      }
    });

    test('the default id source derives ids exactly past the 53-bit boundary (#658)', () {
      // Past 2^53/8 microseconds the f64-backed web int loses precision; the
      // derivation must equal the exact BigInt value on every platform.
      final epoch = DateTime.utc(2100, 1, 1);
      final micros = epoch.microsecondsSinceEpoch;
      expect(
        micros * 8,
        greaterThan(9007199254740991),
        reason: 'past the f64 exact-int boundary',
      );
      final ctx = ZfaContext.root(clock: ZfaVirtualClock.atEpoch(epoch));
      final expectedTrace = (BigInt.from(micros) * BigInt.from(8))
          .toRadixString(16)
          .padLeft(16, '0');
      final expectedSpan =
          (BigInt.from(micros) * BigInt.from(8) + BigInt.from(1))
              .toRadixString(16)
              .padLeft(16, '0');
      expect(ctx.traceId, expectedTrace);
      expect(ctx.spanId, expectedSpan);
    });
  });
}

/// A deterministic id source: `seq-0`, `seq-1`, … per instance, so two roots
/// that each get their own instance mint identical ids.
final class _ScriptedIds implements RandomIdService {
  int _issued = 0;

  @override
  String nextId() => 'seq-${_issued++}';
}

/// A degenerate id source that re-issues one id forever.
final class _ConstantIds implements RandomIdService {
  _ConstantIds(this._id);

  final String _id;

  @override
  String nextId() => _id;
}

/// A clock that advances one microsecond per read, making time a deterministic
/// input instead of a wall-clock race.
final class _TickingClock implements ZfaClock {
  _TickingClock(this._now);

  DateTime _now;

  @override
  DateTime get now => _advance();

  @override
  int get nowMillis => _advance().millisecondsSinceEpoch;

  @override
  Future<void> sleep(Duration by) async {
    _now = _now.add(by);
  }

  @override
  Timer createTimer(Duration by, void Function() callback) =>
      Timer(by, callback);

  DateTime _advance() => _now = _now.add(const Duration(microseconds: 1));
}
