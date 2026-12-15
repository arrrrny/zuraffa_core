import 'package:zorphy_annotation/zorphy_annotation.dart';

part 'telemetry_record.zorphy.dart';

/// The severity band of a [TelemetryRecord].
///
/// Hand-written like the other kernel enums (e.g. `ZfaTaskStatus`): the
/// archetype below carries it as a field, but the enum itself is vocabulary,
/// not a generated value type.
enum TelemetrySeverity { debug, info, warning, error }

/// The OpenTelemetry status of a span record.
///
/// [unset] is the OTel default for a span nobody judged, [ok] an operation
/// that completed, and [error] one that failed. A metric or plain event
/// carries [unset] unless its producer has a verdict for it.
enum TelemetryStatus { unset, ok, error }

/// Which OpenTelemetry signal family a [TelemetryRecord] carries.
///
/// One envelope serves all three so a sink has one method to implement: a
/// [span] carries the span identity and [TelemetryRecord.durationMicros], a
/// [metric] carries [TelemetryRecord.metrics], and an [event] is the plain
/// structured log line the record started as.
enum TelemetrySignalKind { span, metric, event }

/// One structured telemetry event (ZFC-020).
///
/// The minimal immutable record a `TelemetrySinkService` accepts: the event
/// [name], when it happened ([timestamp]), its [severity] band, structured
/// [attributes] for correlation, and the [traceId] of the context that
/// produced it. It carries no raw header or cookie map — a boundary that
/// wants to attach transport metadata projects the safe fields into
/// [attributes] instead.
///
/// It is a Zorphy value archetype (AGENTS.md rules 7 and 10): equality,
/// `copyWith`, lenses and the wire codec are generated from the fields below,
/// never hand-written.
@ZorphyValue()
@immutable
class $TelemetryRecord {
  /// The event name, e.g. `http.request`.
  final String name;

  /// When the event was recorded.
  final DateTime timestamp;

  /// The severity band of the event.
  final TelemetrySeverity severity;

  /// Structured attributes attached to the event.
  ///
  /// Every value must be JSON-encodable (`null`, `bool`, `num`, `String`, or
  /// a `List`/`Map` of those) so the generated wire codec can round-trip it.
  final Map<String, Object?> attributes;

  /// The trace identity of the context that produced the event.
  final String traceId;

  /// The span identity within [traceId], when the producer runs under one.
  ///
  /// A context-less producer (a store mutation, a sync tick) leaves it `null`:
  /// the record is then correlated by [traceId] and [attributes] alone, which
  /// is honest about there being no span to attach to.
  final String? spanId;

  /// The span that caused this one, when the producer knows its parent.
  final String? parentSpanId;

  /// How long the observed operation took, in microseconds.
  ///
  /// Set on a [TelemetrySignalKind.span] record; `null` on a point event or a
  /// metric, which measure no interval.
  final int? durationMicros;

  /// The OTel status of the record.
  final TelemetryStatus status;

  /// Measured values attached to the record, by name.
  ///
  /// A [TelemetrySignalKind.metric] record carries its measurement here (the
  /// metric name maps to its value); a span may attach counters or gauges it
  /// observed along the way.
  final Map<String, double> metrics;

  /// Which OTel signal family this record carries.
  final TelemetrySignalKind kind;

  const $TelemetryRecord({
    required this.name,
    required this.timestamp,
    required this.severity,
    this.attributes = const <String, Object?>{},
    required this.traceId,
    this.spanId,
    this.parentSpanId,
    this.durationMicros,
    this.status = TelemetryStatus.unset,
    this.metrics = const <String, double>{},
    this.kind = TelemetrySignalKind.event,
  });
}
