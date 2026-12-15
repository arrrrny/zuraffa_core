import '../context/zfa_context.dart';
import 'telemetry_record.dart';

/// The structured instrumentation seam every kernel component emits through
/// (zuraffa_core#346).
///
/// It is the narrow half of `TelemetrySinkService`: one synchronous [record]
/// call, so a pipeline tap, a reaction hop, a task run, a sync tick or a store
/// mutation can report an OTel-shaped [TelemetryRecord] without owning a
/// buffer or an async flush. A host passes its sink here (it implements this
/// interface) or a test passes a recorder; a `null` seam means the component
/// is un-instrumented and pays only the null check.
abstract interface class TelemetryInstrumentation {
  /// Accepts one structured event.
  ///
  /// Implementations MUST NOT throw: components call this inline on their
  /// success path, so a throwing sink would turn an `Ok` into a thrown
  /// exception and fail the operation telemetry only observes. A sink that
  /// cannot accept an event drops it.
  void record(TelemetryRecord record);
}

/// The OTel span record for [name], observed over [elapsed].
///
/// [traceId] and the optional [spanId] / [parentSpanId] are the caller's
/// identity; [timestamp] is when the span ended. The [severity] follows
/// [status] (an error span is an error event, an ok one is info, and an
/// unjudged one is debug), so a sink that only reads severity still sees the
/// verdict. [attributes] carries correlation data and must be JSON-encodable,
/// like every record attribute.
TelemetryRecord zfaSpanRecord({
  required String name,
  required DateTime timestamp,
  required String traceId,
  required Duration elapsed,
  String? spanId,
  String? parentSpanId,
  TelemetryStatus status = TelemetryStatus.unset,
  Map<String, Object?> attributes = const <String, Object?>{},
}) => TelemetryRecord.fromTrusted(
  name: name,
  timestamp: timestamp,
  severity: switch (status) {
    TelemetryStatus.error => TelemetrySeverity.error,
    TelemetryStatus.ok => TelemetrySeverity.info,
    TelemetryStatus.unset => TelemetrySeverity.debug,
  },
  attributes: attributes,
  traceId: traceId,
  spanId: spanId,
  parentSpanId: parentSpanId,
  durationMicros: elapsed.inMicroseconds,
  status: status,
  kind: TelemetrySignalKind.span,
);

/// The OTel metric record for [name] with measured [value].
///
/// The measurement is carried in [TelemetryRecord.metrics] under the metric's
/// own name, so one envelope names and quantifies it without a second field.
TelemetryRecord zfaMetricRecord({
  required String name,
  required DateTime timestamp,
  required String traceId,
  required double value,
  String? spanId,
  Map<String, Object?> attributes = const <String, Object?>{},
}) => TelemetryRecord.fromTrusted(
  name: name,
  timestamp: timestamp,
  severity: TelemetrySeverity.info,
  attributes: attributes,
  traceId: traceId,
  spanId: spanId,
  metrics: <String, double>{name: value},
  kind: TelemetrySignalKind.metric,
);

/// The OTel span record for [name] under [context]'s identity and clock.
///
/// The convenience every context-carrying component uses: the trace and span
/// ids are the context's, and the timestamp is read from the context's clock
/// (a [ZfaVirtualClock] in a proof keeps it deterministic).
TelemetryRecord zfaContextSpanRecord({
  required String name,
  required ZfaContext context,
  required Duration elapsed,
  TelemetryStatus status = TelemetryStatus.unset,
  String? parentSpanId,
  Map<String, Object?> attributes = const <String, Object?>{},
}) => zfaSpanRecord(
  name: name,
  timestamp: context.clock.now,
  traceId: context.traceId,
  elapsed: elapsed,
  spanId: context.spanId,
  parentSpanId: parentSpanId,
  status: status,
  attributes: attributes,
);
