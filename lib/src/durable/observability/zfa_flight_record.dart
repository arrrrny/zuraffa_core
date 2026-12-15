import 'package:zorphy_annotation/zorphy_annotation.dart';

part 'zfa_flight_record.zorphy.dart';

/// What one flight-recorder entry captured (issue #351).
///
/// The kinds are the timeline vocabulary of an incident bundle: a replayed
/// trace reads them in order, and only [intent] / [failure] records carry
/// executable meaning (the rest are context a replay walks past while it
/// advances its virtual clock).
enum ZfaFlightRecordKind {
  /// A redacted `ZorphyIntent` envelope.
  intent,

  /// An [AppFailure] observed in the timeline.
  failure,

  /// A [TelemetryRecord] span, metric or event.
  telemetry,

  /// A cold-start boot milestone.
  boot,

  /// The market context in effect.
  market,

  /// A connectivity-state transition.
  connectivity,

  /// A store revision hash observed at a point in time.
  storeRevision,
}

/// One bounded entry of a `ZfaFlightRecorder` ring buffer (issue #351).
///
/// A record is the unit the ring buffer caps and the unit an incident bundle
/// exports: [sequence] is its monotonic position in the timeline, [timestamp]
/// the kernel-clock instant it was captured at, and [data] the already-redacted
/// JSON payload (never a raw PII value or token).
///
/// It is a Zorphy value archetype (AGENTS.md rules 7 and 10): it crosses a
/// persistence boundary inside `ZfaIncidentBundle`, so equality, `copyWith`,
/// lenses and the wire codec are generated from the fields below, never
/// hand-written.
@ZorphyValue()
@immutable
abstract class $ZfaFlightRecord {
  /// The monotonic position of this entry in the recorder's timeline.
  ///
  /// It is assigned by the recorder, continues across an archive restore, and
  /// is what a replay orders by when it reads a bundle back.
  final int sequence;

  /// What this entry captured.
  final ZfaFlightRecordKind kind;

  /// The kernel-clock instant of capture.
  ///
  /// Every record of one recorder reads the same `ZfaClock`, so a virtual
  /// clock makes the whole timeline deterministic.
  final DateTime timestamp;

  /// The trace identity the captured work ran under (`''` when it had none).
  final String traceId;

  /// The span identity within [traceId], when the producer ran under one.
  final String? spanId;

  /// A stable name: an intent type, a failure variant, a telemetry event or a
  /// boot milestone.
  final String name;

  /// The redacted, JSON-encodable payload of the entry.
  ///
  /// Keys matching the recorder's sensitive-key policy are already replaced
  /// by the redaction marker, so a bundle is safe to attach to a bug report.
  final Map<String, Object?> data;

  const $ZfaFlightRecord({
    required this.sequence,
    required this.kind,
    required this.timestamp,
    required this.traceId,
    this.spanId,
    required this.name,
    required this.data,
  });
}
