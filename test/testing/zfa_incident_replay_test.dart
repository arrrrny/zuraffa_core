import 'dart:async';

import 'package:test/test.dart';
import 'package:zorphy_annotation/zorphy_annotation.dart';
import 'package:zuraffa_core/durable.dart';
import 'package:zuraffa_core/runtime.dart';
import 'package:zuraffa_core/testing.dart';

final class _FixedClock implements ZfaClock {
  _FixedClock(this._now);

  DateTime _now;

  void advance(Duration by) => _now = _now.add(by);

  @override
  DateTime get now => _now;

  @override
  int get nowMillis => _now.millisecondsSinceEpoch;

  @override
  Future<void> sleep(Duration by) async {
    advance(by);
  }

  @override
  Timer createTimer(Duration by, void Function() callback) =>
      Timer(by, callback);
}

final class _ChargeIntent implements ZorphyIntentBase, ZorphyWireEncodable {
  const _ChargeIntent({required this.amount, required this.cardToken});

  final int amount;
  final String cardToken;

  @override
  Map<String, Object?> toWire() => <String, Object?>{
    // Stable archetype discriminator the recorder keys its default record name
    // on (mirrors a generated @ZorphyIntent's wire `kind`), so the replay
    // registration below matches the recorded name under the new default.
    'kind': '_ChargeIntent',
    'amount': amount,
    'cardToken': cardToken,
  };
}

Future<Result<Object?, AppFailure>> _declining(
  Object? intent,
  ZfaContext context,
) async {
  if (intent is _ChargeIntent) {
    return Result.err(
      AppFailure.policyDenied(
        message: 'declined ${intent.amount}',
        code: 'card.declined',
      ),
    );
  }
  return Result.ok(null);
}

Future<Result<Object?, AppFailure>> _piiDeclining(
  Object? intent,
  ZfaContext context,
) async => Result.err(
  AppFailure.policyDenied(
    message: 'declined for person@example.com',
    code: 'card.declined',
  ),
);

Future<Result<Object?, AppFailure>> _accepting(
  Object? intent,
  ZfaContext context,
) async => Result.ok(null);

Future<Result<Object?, AppFailure>> _diverging(
  Object? intent,
  ZfaContext context,
) async => Result.err(AppFailure.timeout(message: 'other'));

typedef _Scenario = ({
  ZfaIncidentBundle bundle,
  AppFailure failure,
  ZfaVirtualClock clock,
});

Future<_Scenario> _scenario({
  Future<Result<Object?, AppFailure>> Function(Object?, ZfaContext)? handler,
  bool recordFailure = true,
}) async {
  final clock = ZfaVirtualClock(7);
  final recorder = ZfaFlightRecorder(
    clock: clock,
    maxEntries: 32,
    maxBytes: 1 << 20,
  );
  final bus = ZfaReactionBus();
  final resolvedHandler = handler ?? _declining;

  recorder.recordBootMilestone('boot.first-frame');
  recorder.recordMarketContext(
    ZfaMarketContext.fromTrusted(
      languageTag: 'tr',
      countryCode: 'TR',
      currencyCode: 'TRY',
      timeZoneId: 'Europe/Istanbul',
      isRtl: false,
    ),
  );
  recorder.recordConnectivity(ZfaConnectivityState.wifi);
  recorder.recordStoreRevision('orders', 'rev-1');
  recorder.recordTelemetry(
    TelemetryRecord.fromTrusted(
      name: 'boot.market',
      timestamp: clock.now,
      severity: TelemetrySeverity.info,
      traceId: 'trace-1',
    ),
  );
  clock.advance(const Duration(seconds: 2));
  const intent = _ChargeIntent(amount: 42, cardToken: 'tok_live');
  recorder.recordIntent(intent, traceId: 'trace-1');
  final run = await bus.run(
    intent,
    ZfaContext.root(clock: clock, traceId: 'trace-1'),
    handler: resolvedHandler,
  );
  final failure = run.valueOrNull?.failure;
  if (recordFailure && failure != null) {
    recorder.recordFailure(failure, traceId: 'trace-1');
  }
  clock.advance(const Duration(seconds: 3));
  return (
    bundle: recorder.export(
      appVersion: '1.0.0',
      bootId: 'boot-1',
      failure: recordFailure ? failure : null,
    ),
    failure: failure ?? AppFailure.timeout(message: 'none'),
    clock: clock,
  );
}

ZfaIncidentReplay _replay(
  ZfaIncidentBundle bundle, {
  Future<Result<Object?, AppFailure>> Function(Object?, ZfaContext)? handler,
  ZfaReactionBus? bus,
}) {
  final replay = ZfaIncidentReplay(
    bundle: bundle,
    bus: bus ?? ZfaReactionBus(),
    handler: handler ?? _declining,
  );
  replay.registerIntent<_ChargeIntent>(
    '_ChargeIntent',
    (wire) => _ChargeIntent(
      amount: wire['amount']! as int,
      cardToken: wire['cardToken']! as String,
    ),
  );
  return replay;
}

void main() {
  group('ZfaIncidentReplay', () {
    test('reproduces an exported error scenario identically', () async {
      final scenario = await _scenario();

      expect(scenario.bundle.toTraceJson(), isNot(contains('tok_live')));

      final result = await _replay(scenario.bundle).replay();

      expect(result.reproduced, isTrue);
      expect(result.mismatches, isEmpty);
      expect(result.replayedIntents, 1);
      expect(result.replayedFailures.single, scenario.failure);
      expect(result.expectedFailures.single, scenario.failure);
      expect(result.elapsed, const Duration(seconds: 2));

      final again = await _replay(scenario.bundle).replay();
      expect(again.replayedFailures, result.replayedFailures);
      expect(again.elapsed, result.elapsed);
    });

    test('replays a clean run with no recorded failure', () async {
      final scenario = await _scenario(handler: _accepting);

      expect(scenario.bundle.failure, isNull);
      final result = await _replay(
        scenario.bundle,
        handler: _accepting,
      ).replay();

      expect(result.reproduced, isTrue);
      expect(result.replayedFailures, isEmpty);
      expect(result.expectedFailures, isEmpty);
    });

    test('reports a divergent failure', () async {
      final scenario = await _scenario();

      final result = await _replay(
        scenario.bundle,
        handler: _diverging,
      ).replay();

      expect(result.reproduced, isFalse);
      expect(result.mismatches, hasLength(2));
      expect(result.mismatches.first, contains('failure mismatch'));
      expect(result.mismatches.last, contains('terminal failure mismatch'));
    });

    test('reports a missing intent decoder', () async {
      final scenario = await _scenario();
      final replay = ZfaIncidentReplay(
        bundle: scenario.bundle,
        bus: ZfaReactionBus(),
        handler: _declining,
      );

      final result = await replay.replay();

      expect(result.reproduced, isFalse);
      expect(result.replayedIntents, 0);
      expect(result.replayedFailures, isEmpty);
      expect(
        result.mismatches,
        contains(contains('no decoder registered for intent _ChargeIntent')),
      );
    });

    test('reports a terminal failure mismatch on its own', () async {
      final scenario = await _scenario();
      final bundle = scenario.bundle.copyWith(
        failure: AppFailure.timeout(message: 'expected other'),
      );

      final result = await _replay(bundle).replay();

      expect(result.reproduced, isFalse);
      expect(result.mismatches, hasLength(1));
      expect(result.mismatches.single, contains('terminal failure mismatch'));
    });

    test('reports a failure count mismatch', () async {
      final scenario = await _scenario();
      final bundle = scenario.bundle.copyWith(
        records: scenario.bundle.records
            .where((record) => record.kind != ZfaFlightRecordKind.failure)
            .toList(),
      );

      final result = await _replay(bundle).replay();

      expect(result.reproduced, isFalse);
      expect(result.mismatches, contains(contains('failure count mismatch')));
    });

    test('reports a failure record it cannot decode', () async {
      final scenario = await _scenario();
      final bundle = scenario.bundle.copyWith(
        records: <ZfaFlightRecord>[
          ...scenario.bundle.records,
          ZfaFlightRecord.fromTrusted(
            sequence: scenario.bundle.records.length,
            kind: ZfaFlightRecordKind.failure,
            timestamp: scenario.bundle.records.last.timestamp,
            traceId: 'trace-1',
            name: 'AppFailure',
            data: const <String, Object?>{},
          ),
        ],
      );

      final result = await _replay(bundle).replay();

      expect(result.reproduced, isFalse);
      expect(result.mismatches, contains(contains('could not be decoded')));
    });

    test(
      'normalizes redaction on both sides of the failure comparison',
      () async {
        final scenario = await _scenario(handler: _piiDeclining);

        final result = await _replay(
          scenario.bundle,
          handler: _piiDeclining,
        ).replay();

        expect(result.reproduced, isTrue);
        expect(result.mismatches, isEmpty);
        expect(
          result.expectedFailures.single.message,
          contains(zfaRedactedMarker),
        );
        expect(
          result.replayedFailures.single.message,
          contains('person@example.com'),
        );
      },
    );

    test('replays a bundle exported from a non-virtual clock', () async {
      final start = DateTime.utc(2026, 5, 1, 12);
      final clock = _FixedClock(start);
      final recorder = ZfaFlightRecorder(
        clock: clock,
        maxEntries: 32,
        maxBytes: 1 << 20,
      );
      recorder.recordBootMilestone('boot.first-frame');
      clock.advance(const Duration(seconds: 2));
      recorder.recordBootMilestone('boot.ready');

      final bundle = recorder.export(appVersion: '1.0.0');
      final result = await ZfaIncidentReplay(
        bundle: bundle,
        bus: ZfaReactionBus(),
        handler: _accepting,
      ).replay();

      expect(bundle.clockEpoch, start);
      expect(result.reproduced, isTrue);
      expect(result.mismatches, isEmpty);
      expect(result.elapsed, const Duration(seconds: 2));
    });

    test(
      'reports a decoder that throws instead of aborting the replay',
      () async {
        final scenario = await _scenario();
        final replay =
            ZfaIncidentReplay(
              bundle: scenario.bundle,
              bus: ZfaReactionBus(),
              handler: _declining,
            )..registerIntent<_ChargeIntent>(
              '_ChargeIntent',
              (wire) => throw StateError('bad wire'),
            );

        final result = await replay.replay();

        expect(result.reproduced, isFalse);
        expect(result.replayedIntents, 0);
        expect(
          result.mismatches,
          contains(
            contains(
              'intent _ChargeIntent (sequence 5) failed: Bad state: bad wire',
            ),
          ),
        );
      },
    );

    test('refuses a bundle schema it does not understand', () async {
      final scenario = await _scenario();
      final bundle = scenario.bundle.copyWith(schemaVersion: 'zfa.trace.v2');

      final result = await _replay(bundle).replay();

      expect(result.reproduced, isFalse);
      expect(result.replayedIntents, 0);
      expect(result.mismatches, hasLength(1));
      expect(
        result.mismatches.single,
        contains('unsupported schemaVersion zfa.trace.v2'),
      );
      expect(result.elapsed, Duration.zero);
    });

    test('reports a non-monotonic timeline', () async {
      final scenario = await _scenario();
      final first = scenario.bundle.records.first;
      final later = first.copyWith(
        sequence: 90,
        // A record that sorts AFTER `first` by sequence but carries an EARLIER
        // timestamp. After the replay orders by sequence this is a genuine time
        // inversion, not an artifact of the array order (which the replay now
        // normalizes), so this still exercises the 'not monotonic' detection.
        timestamp: first.timestamp.subtract(const Duration(minutes: 1)),
      );
      final bundle = scenario.bundle.copyWith(
        records: <ZfaFlightRecord>[first, later],
      );

      final result = await _replay(bundle).replay();

      expect(result.reproduced, isFalse);
      expect(result.mismatches, contains(contains('not monotonic')));
    });

    test('records a closed-bus error instead of dropping it', () async {
      // A clean bundle (no recorded failure, null terminal): the only thing the
      // replay can meet is a closed bus, whose `run` returns a bus-level Err.
      // The old harness dropped it — `Result.Err.valueOrNull` is null — and
      // still counted the intent, reporting a false `reproduced: true`.
      final scenario = await _scenario(handler: _accepting);
      final bus = ZfaReactionBus();
      await bus.drainAndClose(const Duration(seconds: 1));

      final result = await _replay(scenario.bundle, bus: bus).replay();

      expect(result.reproduced, isFalse);
      expect(
        result.replayedIntents,
        0,
      ); // the bus Err was not replayed as an intent
      expect(result.replayedFailures, hasLength(1));
      expect(result.replayedFailures.single, isA<PolicyDeniedFailure>());
      expect(result.replayedFailures.single.code, 'reaction.bus.closed');
      expect(result.mismatches, contains(contains('bus')));
    });

    test('replays unsorted records in ascending sequence order', () async {
      final scenario = await _scenario(); // reproduces in sequence order today
      // Reverse the array so it is no longer in sequence order; the sequence
      // order is still the correct timeline. The replay must order by sequence
      // and reproduce, not trip a spurious 'not monotonic'.
      final reversed = <ZfaFlightRecord>[...scenario.bundle.records.reversed];
      final bundle = scenario.bundle.copyWith(records: reversed);

      final result = await _replay(bundle).replay();

      expect(result.reproduced, isTrue);
      expect(result.mismatches, isEmpty);
      expect(result.replayedIntents, 1);
      expect(result.replayedFailures.single, scenario.failure);
    });
  });
}
