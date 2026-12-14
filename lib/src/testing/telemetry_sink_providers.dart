import '../runtime/context/zfa_context.dart';
import '../runtime/failure/app_failure.dart';
import '../runtime/failure/result.dart';
import '../runtime/service/telemetry_record.dart';
import '../runtime/service/zfa_services.dart';

/// The shared flush outcome: the context's own typed failure when it is done,
/// success otherwise.
///
/// [ZfaContext.abortFailure] is the ordered probe (cancellation, deadline,
/// budget) the kernel's cooperative checkpoints use, read as a value here so
/// `flush` answers `Err` instead of throwing (AGENTS.md rule 4).
Result<void, AppFailure> _flushOutcome(ZfaContext context) {
  final failure = context.abortFailure;
  return failure == null
      ? Result<void, AppFailure>.ok(null)
      : Result<void, AppFailure>.err(failure);
}

/// A telemetry sink that drops every record (ZFC-020).
///
/// The default provider for a host that has not configured a telemetry
/// backend: [record] is a no-op, and [flush] still observes its context so a
/// caller's cancellation semantics do not change with the provider.
final class NoopTelemetrySink implements TelemetrySinkService {
  const NoopTelemetrySink();

  @override
  void record(TelemetryRecord record) {}

  @override
  Future<Result<void, AppFailure>> flush({required ZfaContext context}) async =>
      _flushOutcome(context);
}

/// A telemetry sink that keeps every record in arrival order (ZFC-020).
///
/// The provider tests and generated mocks assert against: [records] is the
/// ordered, read-only view of everything [record] accepted, and [flush] leaves
/// it intact so an assertion can run after the flush.
final class RecordingTelemetrySink implements TelemetrySinkService {
  RecordingTelemetrySink();

  final List<TelemetryRecord> _records = <TelemetryRecord>[];

  /// The accepted records, in arrival order, as a read-only view.
  List<TelemetryRecord> get records =>
      List<TelemetryRecord>.unmodifiable(_records);

  @override
  void record(TelemetryRecord record) => _records.add(record);

  @override
  Future<Result<void, AppFailure>> flush({required ZfaContext context}) async =>
      _flushOutcome(context);
}
