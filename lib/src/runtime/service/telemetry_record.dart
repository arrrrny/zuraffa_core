import 'package:zorphy_annotation/zorphy_annotation.dart';

part 'telemetry_record.zorphy.dart';

/// The severity band of a [TelemetryRecord].
///
/// Hand-written like the other kernel enums (e.g. `ZfaTaskStatus`): the
/// archetype below carries it as a field, but the enum itself is vocabulary,
/// not a generated value type.
enum TelemetrySeverity { debug, info, warning, error }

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

  /// Structured, wire-safe attributes attached to the event.
  ///
  /// Values must be JSON-encodable: the generated wire codec round-trips this
  /// map through JSON, so a value it cannot encode fails at the boundary.
  final Map<String, Object?> attributes;

  /// The trace identity of the context that produced the event.
  final String traceId;

  const $TelemetryRecord({
    required this.name,
    required this.timestamp,
    required this.severity,
    this.attributes = const <String, Object?>{},
    required this.traceId,
  });
}
