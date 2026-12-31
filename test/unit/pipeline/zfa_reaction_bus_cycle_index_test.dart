// Regression guards for issue #716: the cascade cycle guard tracks the seen
// hops in an identity map of sets (O(1) amortized per hop) instead of scanning
// every prior hop linearly (O(H) per hop, O(H^2) per cascade). The semantics
// — `identical(reaction)` plus `==` key — must be unchanged; only the cost
// profile moves. The deep-cascade test is the performance guard: on the
// pre-fix linear scan the same cascade is O(H^2) and blows the bound, so the
// red phase fails there and the fix turns it green.
@Timeout(Duration(seconds: 60))
library;

import 'package:test/test.dart';
import 'package:zuraffa_core/runtime.dart';

Result<Object?, AppFailure> _ok(Object? value) =>
    Result<Object?, AppFailure>.ok(value);

void main() {
  group('ZfaReactionBus cycle guard semantics (issue #716)', () {
    test(
      'distinct reactions sharing a cycle key do not false-halt, but the same '
      'reaction re-entering still halts',
      () async {
        var calls = 0;
        final bus = ZfaReactionBus(maxCascadeDepth: 10);
        // R1 consumes (int, String); R2 consumes (int, int). Both key on the
        // consumed intent, which stays `0`, but they are different nodes.
        bus.onSuccess<int, String>((n, _) => n); // reaction-0
        bus.onSuccess<int, int>((n, _) => n); // reaction-1

        final result = await bus.run(
          0,
          ZfaContext.root(),
          handler: (input, _) async {
            calls++;
            // Alternate the output type so the chain hops R1 then R2 on the
            // same consumed intent `0`, then R1 again.
            return _ok(calls.isOdd ? 's' : 5);
          },
        );

        final report = result.valueOrNull!;
        expect(report.failure!.code, 'reaction.cycle');
        expect(
          report.failure!.message,
          contains('reaction-0'),
          reason: 'the halt is the SAME reaction re-entering',
        );
        expect(
          report.fired.any((hop) => hop.reactionId == 'reaction-1'),
          isTrue,
          reason:
              'R2 fired on the same key without a false cycle — the guard '
              'is keyed per reaction, not on the key globally',
        );
      },
    );

    test('the same reaction and key still halts as a cycle', () async {
      final bus = ZfaReactionBus();
      bus.onSuccess<int, int>((n, _) => n);

      final result = await bus.run(
        0,
        ZfaContext.root(),
        handler: (input, _) async => _ok(input),
      );

      final report = result.valueOrNull!;
      expect(report.failure!.code, 'reaction.cycle');
      expect(
        report.failure!.message,
        contains('Reaction cycle halted at reaction-0'),
      );
      expect(report.fired, hasLength(2)); // root + the halted hop
    });

    test('a deep same-reaction chain with distinct retry keys completes and '
        'stays O(1) per hop', () async {
      const n = 100000;
      final bus = ZfaReactionBus(maxCascadeDepth: n + 10);
      // One reaction fires n times, each hop with a distinct retryKey (the
      // output), so no cycle — the chain must run to its terminal. On the
      // pre-fix linear guard this is O(n^2) hops scans and blows the bound.
      bus.onSuccess<int, int>((v, _) => v + 1, retryKey: (_, output) => output);

      final stopwatch = Stopwatch()..start();
      final result = await bus.run(
        0,
        ZfaContext.root(),
        handler: (input, _) async =>
            input is int && input < n ? _ok(input + 1) : _ok('done'),
      );
      stopwatch.stop();

      final report = result.valueOrNull!;
      expect(
        report.hasFailure,
        isFalse,
        reason:
            'the chain terminates, it '
            'does not halt as a cycle (every retryKey is distinct)',
      );
      expect(report.output, 'done');
      expect(
        stopwatch.elapsed,
        lessThan(const Duration(seconds: 15)),
        reason:
            'the cycle guard must be O(1) per hop: ${stopwatch.elapsed} '
            'for $n hops on one reaction',
      );
    });
  });
}
