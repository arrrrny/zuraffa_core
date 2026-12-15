import 'package:test/test.dart';
import 'package:zuraffa_core/runtime.dart';
import 'package:zuraffa_core/testing.dart';

/// zuraffa_core#346 — the OTel-shaped record builders every wired component
/// emits through.
void main() {
  final epoch = DateTime.utc(2026, 1, 1);

  group('zfaSpanRecord', () {
    test('fills the span fields and maps the status to severity', () {
      final record = zfaSpanRecord(
        name: 'zfa.pipeline',
        timestamp: epoch,
        traceId: 'trace-1',
        spanId: 'span-1',
        parentSpanId: 'span-0',
        elapsed: const Duration(milliseconds: 3),
        status: TelemetryStatus.error,
        attributes: const <String, Object?>{'outcome': 'error'},
      );
      expect(record.name, 'zfa.pipeline');
      expect(record.timestamp, epoch);
      expect(record.traceId, 'trace-1');
      expect(record.spanId, 'span-1');
      expect(record.parentSpanId, 'span-0');
      expect(record.durationMicros, 3000);
      expect(record.status, TelemetryStatus.error);
      expect(record.severity, TelemetrySeverity.error);
      expect(record.kind, TelemetrySignalKind.span);
      expect(record.attributes, <String, Object?>{'outcome': 'error'});
      expect(record.metrics, isEmpty);
    });

    test('an ok status is info and an unset one is debug', () {
      TelemetryRecord build(TelemetryStatus status) => zfaSpanRecord(
        name: 'op',
        timestamp: epoch,
        traceId: 'trace-1',
        elapsed: Duration.zero,
        status: status,
      );
      expect(build(TelemetryStatus.ok).severity, TelemetrySeverity.info);
      expect(build(TelemetryStatus.unset).severity, TelemetrySeverity.debug);
    });

    test('defaults span identity and attributes', () {
      final record = zfaSpanRecord(
        name: 'op',
        timestamp: epoch,
        traceId: 'trace-1',
        elapsed: Duration.zero,
      );
      expect(record.spanId, isNull);
      expect(record.parentSpanId, isNull);
      expect(record.attributes, isEmpty);
      expect(record.status, TelemetryStatus.unset);
      expect(record.durationMicros, 0);
    });
  });

  group('zfaMetricRecord', () {
    test('carries the measurement under the metric name', () {
      final record = zfaMetricRecord(
        name: 'zfa.store.mutation',
        timestamp: epoch,
        traceId: 'zfa.store',
        spanId: 'span-1',
        value: 2.5,
        attributes: const <String, Object?>{'type': 'Offer'},
      );
      expect(record.name, 'zfa.store.mutation');
      expect(record.timestamp, epoch);
      expect(record.traceId, 'zfa.store');
      expect(record.spanId, 'span-1');
      expect(record.severity, TelemetrySeverity.info);
      expect(record.kind, TelemetrySignalKind.metric);
      expect(record.metrics, <String, double>{'zfa.store.mutation': 2.5});
      expect(record.durationMicros, isNull);
      expect(record.attributes, <String, Object?>{'type': 'Offer'});
    });

    test('defaults span identity and attributes', () {
      final record = zfaMetricRecord(
        name: 'm',
        timestamp: epoch,
        traceId: 't',
        value: 1,
      );
      expect(record.spanId, isNull);
      expect(record.attributes, isEmpty);
    });
  });

  group('zfaContextSpanRecord', () {
    test('reads identity and time from the context', () {
      final clock = ZfaVirtualClock(7);
      final context = ZfaContext.root(clock: clock);
      clock.advance(const Duration(milliseconds: 4));
      final record = zfaContextSpanRecord(
        name: 'zfa.task.run',
        context: context,
        elapsed: const Duration(milliseconds: 4),
        status: TelemetryStatus.ok,
        parentSpanId: 'parent',
        attributes: const <String, Object?>{'taskName': 'sync'},
      );
      expect(record.traceId, context.traceId);
      expect(record.spanId, context.spanId);
      expect(record.parentSpanId, 'parent');
      expect(record.timestamp, clock.now);
      expect(record.durationMicros, 4000);
      expect(record.status, TelemetryStatus.ok);
      expect(record.attributes, <String, Object?>{'taskName': 'sync'});
    });
  });
}
