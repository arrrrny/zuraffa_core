import 'package:zorphy_annotation/zorphy_annotation.dart';

import '../durable/canonical_json.dart';
import '../durable/observability/zfa_flight_record.dart';
import '../durable/observability/zfa_incident_bundle.dart';
import '../durable/observability/zfa_pii_redaction.dart';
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

  /// How many intent records were dispatched and executed (Ok runs); a
  /// bus-level Err is not counted.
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
    this.redaction = const ZfaPiiRedactionPolicy(),
  });

  /// The exported trace to replay.
  final ZfaIncidentBundle bundle;

  /// The reaction bus every replayed intent is dispatched through.
  final ZfaReactionBus bus;

  /// The runner that executes one replayed intent.
  final ZfaIncidentReplayHandler handler;

  /// The redaction applied to both sides of the failure comparison.
  ///
  /// Recorded failures are already redacted by the recorder, while the ones a
  /// replayed handler produces are live values. Normalizing both with the same
  /// policy is what keeps a PII-bearing scenario from reporting a false
  /// mismatch; it should match the policy the exporting recorder used.
  final ZfaPiiRedactionPolicy redaction;

  final Map<String, ZorphyIntentBase Function(Map<String, Object?>)> _decoders =
      <String, ZorphyIntentBase Function(Map<String, Object?>)>{};

  /// Registers the decoder for intent records named [name].
  ///
  /// The name is [ZfaFlightRecord.name]: the intent's stable wire discriminator
  /// (`toWire()['kind']`) by default, or the stable name a production recorder
  /// was given explicitly (`[ZfaFlightRecorder.recordIntent]`'s `name`). An
  /// intent with neither a discriminator nor [name] fails closed with
  /// `StateError`, so the runtime type is never used as a key. Registering the
  /// same name twice replaces the earlier decoder.
  void registerIntent<I extends ZorphyIntentBase>(
    String name,
    I Function(Map<String, Object?> wire) decode,
  ) {
    _decoders[name] = decode;
  }

  /// Replays the bundle and reports whether it reproduced identically.
  ///
  /// A bundle whose `schemaVersion` is not
  /// [zfaIncidentBundleSchemaVersion] is reported as one mismatch and never
  /// replayed: its records may mean something else entirely, and a best-effort
  /// read would produce misleading divergences.
  Future<ZfaIncidentReplayResult> replay() async {
    if (bundle.schemaVersion != zfaIncidentBundleSchemaVersion) {
      return ZfaIncidentReplayResult(
        reproduced: false,
        replayedFailures: const <AppFailure>[],
        expectedFailures: const <AppFailure>[],
        mismatches: List<String>.unmodifiable(<String>[
          'unsupported schemaVersion ${bundle.schemaVersion}: this harness '
              'reads $zfaIncidentBundleSchemaVersion',
        ]),
        replayedIntents: 0,
        elapsed: Duration.zero,
      );
    }
    final clock = ZfaVirtualClock.atEpoch(bundle.clockEpoch);
    final mismatches = <String>[];
    final replayedFailures = <AppFailure>[];
    final expectedFailures = <AppFailure>[];
    var replayedIntents = 0;

    // Issue #681: replay in the bundle's sequence order, not the array order.
    // A bundle restored from an archive or concatenated is not guaranteed to
    // list its records in sequence order; sorting a copy leaves the bundle's
    // own list untouched and removes the spurious 'not monotonic'.
    final orderedRecords = <ZfaFlightRecord>[...bundle.records]
      ..sort((a, b) => a.sequence.compareTo(b.sequence));
    for (final record in orderedRecords) {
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
          try {
            final intent = decode(record.data);
            final result = await bus.run(
              intent,
              ZfaContext.root(clock: clock, traceId: record.traceId),
              handler: handler,
            );
            // Issue #681: a bus-level Err (closed bus, buffer overflow, cycle halt)
            // carries its failure in `errorOrNull`, not `valueOrNull` (which is
            // null on an Err), so the old `valueOrNull?.failure` dropped it and
            // still counted the intent. Pattern-match: an Ok carries the run's
            // terminal failure in `value.failure`; an Err is a bus fault —
            // record it and the divergence, but it is not a replayed intent.
            switch (result) {
              case Ok(value: final run):
                replayedIntents++;
                final runFailure = run.failure;
                if (runFailure != null) {
                  replayedFailures.add(runFailure);
                }
              case Err(failure: final busFailure):
                replayedFailures.add(busFailure);
                mismatches.add(
                  'intent ${record.name} (sequence ${record.sequence}) '
                  'failed at the bus: $busFailure',
                );
            }
          } on Object catch (error) {
            // A decoder meeting a redaction marker where it expected a typed
            // value, or a bus that throws, is one bad record, not a reason to
            // abort the whole replay: report it and keep walking.
            mismatches.add(
              'intent ${record.name} (sequence ${record.sequence}) '
              'failed: $error',
            );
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
      final expected = _redactedWire(expectedFailures[index]);
      final replayed = _redactedWire(replayedFailures[index]);
      if (expected != replayed) {
        mismatches.add(
          'failure mismatch at hop $index: expected $expected, got $replayed',
        );
      }
    }
    final terminal = bundle.failure;
    if (terminal != null &&
        (replayedFailures.isEmpty ||
            _redactedWire(replayedFailures.last) != _redactedWire(terminal))) {
      mismatches.add(
        'terminal failure mismatch: expected ${_redactedWire(terminal)}, got '
        '${replayedFailures.isEmpty ? 'none' : _redactedWire(replayedFailures.last)}',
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

  /// [failure]'s wire form under [redaction], canonicalized for comparison.
  ///
  /// Recorded failures are already redacted, and applying the policy again is
  /// idempotent (the marker is not itself sensitive), so both sides of a
  /// comparison normalize to the same text.
  String _redactedWire(AppFailure failure) {
    final name = failure.runtimeType.toString();
    return zfaCanonicalJson(
      redaction.redact(
        failure.toWire(),
        redactedFields: redaction.redactedFieldsFor(name),
      ),
    );
  }
}
