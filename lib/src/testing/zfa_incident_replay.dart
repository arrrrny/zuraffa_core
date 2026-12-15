import 'package:zorphy_annotation/zorphy_annotation.dart';

import '../durable/observability/zfa_flight_record.dart';
import '../durable/observability/zfa_incident_bundle.dart';
import '../runtime/context/zfa_context.dart';
import '../runtime/context/zfa_virtual_clock.dart';
import '../runtime/failure/app_failure.dart';
import '../runtime/failure/result.dart';
import '../runtime/pipeline/zfa_reaction_bus.dart';

/// Executes one replayed intent under a [ZfaContext].
///
/// It is structurally the bus's runner (`ZfaReactionRunner`): a replay passes
/// it straight to [ZfaReactionBus.run], and the type is declared here so this
/// harness stays self-contained for a `testing.dart` consumer.
typedef ZfaIncidentReplayHandler = Future<Result<Object?, AppFailure>> Function(
  Object? intent,
  ZfaContext context,
);

/// What one [ZfaIncidentReplay.replay] proved (issue #351).
///
/// [reproduced] is `true` exactly when [mismatches] is empty: every recorded
/// failure came back, in order, equal by value, and the bundle's terminal
/// failure is the last one replayed. [elapsed] is the simulated time the
/// replay consumed, so a caller can compare it with the original timeline's
/// span and see that the clock was rebuilt, not read from the wall.
final class ZfaIncidentReplayResult {
  const ZfaIncidentReplayResult({
    required this.reproduced,
    required this.replayedFailures,
    required this.expectedFailures,
    required this.mismatches,
    required this.replayedIntents,
    required this.elapsed,
  });

  /// Whether the replay reproduced the recorded scenario with no divergence.
  final bool reproduced;

  /// The failures the replayed intents actually produced, in order.
  final List<AppFailure> replayedFailures;

  /// The failures decoded from the bundle's failure records, in order.
  final List<AppFailure> expectedFailures;

  /// Every way the replay diverged from the bundle, human-readable.
  final List<String> mismatches;

  /// How many intent records were decoded and dispatched.
  final int replayedIntents;

  /// The simulated time from the bundle's clock epoch to the last record.
  final Duration elapsed;
}

/// Replays an exported [ZfaIncidentBundle] deterministically into a
/// [ZfaVirtualClock] and a [ZfaReactionBus] (issue #351).
///
/// The harness rebuilds the timeline's time base from [ZfaIncidentBundle.
/// clockEpoch] instead of the wall clock, dispatches every recorded intent
/// through [bus] with [handler], and compares the failures it observes with
/// the ones the bundle recorded. Intent wire payloads are redacted, so a
/// decoder registered with [registerIntent] receives the redaction marker in
/// place of every sensitive field: a scenario that must reproduce a secret's
/// exact value is not replayable by design, while one that reproduces the
/// control flow around it is.
///
/// The harness is single-use per instance in the sense that it reads the
/// bundle's records once per [replay] call; calling it twice replays from a
/// fresh clock each time and must produce the same result.
final class ZfaIncidentReplay {
  /// Creates a replay of [bundle] dispatching through [bus] with [handler].
  ZfaIncidentReplay({
    required this.bundle,
    required this.bus,
    required this.handler,
  });

  /// The exported trace to replay.
  final ZfaIncidentBundle bundle;

  /// The reaction bus every replayed intent is dispatched through.
  final ZfaReactionBus bus;

  /// The runner that executes one replayed intent.
  final ZfaIncidentReplayHandler handler;

  final Map<String, ZorphyIntentBase Function(Map<String, Object?>)> _decoders =
      <String, ZorphyIntentBase Function(Map<String, Object?>)>{};

  /// Registers the decoder for intent records named [name].
  ///
  /// The name is [ZfaFlightRecord.name], which the recorder stamps as the
  /// intent's runtime type. Registering the same name twice replaces the
  /// earlier decoder.
  void registerIntent<I extends ZorphyIntentBase>(
    String name,
    I Function(Map<String, Object?> wire) decode,
  ) {
    _decoders[name] = decode;
  }

  /// Replays the bundle and reports whether it reproduced identically.
  Future<ZfaIncidentReplayResult> replay() async {
    final clock = ZfaVirtualClock.atEpoch(bundle.clockEpoch);
    final mismatches = <String>[];
    final replayedFailures = <AppFailure>[];
    final expectedFailures = <AppFailure>[];
    var replayedIntents = 0;

    for (final record in bundle.records) {
      final delta = record.timestamp.difference(clock.now);
      // `advance` clamps a non-positive delta, so the clock can never rewind;
      // a backwards record is reported instead.
      clock.advance(delta);
      if (delta.isNegative) {
        mismatches.add(
          'record ${record.sequence} is not monotonic: '
          '${record.timestamp.toIso8601String()} precedes '
          '${clock.now.toIso8601String()}',
        );
      }
      switch (record.kind) {
        case ZfaFlightRecordKind.intent:
          final decode = _decoders[record.name];
          if (decode == null) {
            mismatches.add(
              'no decoder registered for intent ${record.name} '
              '(sequence ${record.sequence})',
            );
            continue;
          }
          final intent = decode(record.data);
          final result = await bus.run(
            intent,
            ZfaContext.root(clock: clock, traceId: record.traceId),
            handler: handler,
          );
          replayedIntents++;
          final failure = result.valueOrNull?.failure;
          if (failure != null) {
            replayedFailures.add(failure);
          }
        case ZfaFlightRecordKind.failure:
          final failure = AppFailure.fromWire(record.data).valueOrNull;
          if (failure == null) {
            mismatches.add(
              'failure record ${record.sequence} could not be decoded',
            );
          } else {
            expectedFailures.add(failure);
          }
        case ZfaFlightRecordKind.telemetry:
        case ZfaFlightRecordKind.boot:
        case ZfaFlightRecordKind.market:
        case ZfaFlightRecordKind.connectivity:
        case ZfaFlightRecordKind.storeRevision:
          break;
      }
    }

    if (expectedFailures.length != replayedFailures.length) {
      mismatches.add(
        'failure count mismatch: recorded ${expectedFailures.length}, '
        'replayed ${replayedFailures.length}',
      );
    }
    final common = expectedFailures.length < replayedFailures.length
        ? expectedFailures.length
        : replayedFailures.length;
    for (var index = 0; index < common; index++) {
      if (expectedFailures[index] != replayedFailures[index]) {
        mismatches.add(
          'failure mismatch at hop $index: expected ${expectedFailures[index]}, '
          'got ${replayedFailures[index]}',
        );
      }
    }
    final terminal = bundle.failure;
    if (terminal != null &&
        (replayedFailures.isEmpty || replayedFailures.last != terminal)) {
      mismatches.add(
        'terminal failure mismatch: expected $terminal, got '
        '${replayedFailures.isEmpty ? 'none' : replayedFailures.last}',
      );
    }

    return ZfaIncidentReplayResult(
      reproduced: mismatches.isEmpty,
      replayedFailures: List<AppFailure>.unmodifiable(replayedFailures),
      expectedFailures: List<AppFailure>.unmodifiable(expectedFailures),
      mismatches: List<String>.unmodifiable(mismatches),
      replayedIntents: replayedIntents,
      elapsed: clock.elapsed,
    );
  }
}
