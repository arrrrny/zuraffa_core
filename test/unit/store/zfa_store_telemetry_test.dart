import 'package:test/test.dart';
import 'package:zuraffa_core/testing.dart';
import 'package:zuraffa_core/zuraffa_core.dart';
import 'package:zorphy_annotation/zorphy_annotation.dart';

import 'fixtures.dart';

/// zuraffa_core#346 — the store's structured instrumentation hook.
void main() {
  ZfaStore newStore({
    TelemetryInstrumentation? telemetry,
    ZfaClock clock = const ZfaSystemClock(),
  }) => ZfaStore(
    registry: ZfaTypeRegistry(<ZorphyEntityDescriptor>[
      ProductDescriptor.instance,
    ]),
    telemetry: telemetry,
    clock: clock,
  );

  test('a mutation emits one metric naming the type and key field', () {
    final sink = RecordingTelemetrySink();
    final clock = ZfaVirtualClock(5);
    final store = newStore(telemetry: sink, clock: clock);
    store.upsert<Product>(
      ProductDescriptor.instance,
      const Product(id: 'p1', name: 'A', price: 1),
    );
    final record = sink.records.single;
    expect(record.name, 'zfa.store.mutation');
    expect(record.kind, TelemetrySignalKind.metric);
    expect(record.traceId, 'zfa.store');
    expect(record.timestamp, clock.now);
    expect(record.metrics, <String, double>{'zfa.store.mutation': 1});
    expect(record.attributes, <String, Object?>{
      'type': 'Product',
      'keyField': 'id',
    });
  });

  test('every mutation emits, and none without instrumentation', () {
    final sink = RecordingTelemetrySink();
    final store = newStore(telemetry: sink);
    store.upsert<Product>(
      ProductDescriptor.instance,
      const Product(id: 'p1', name: 'A', price: 1),
    );
    store.upsert<Product>(
      ProductDescriptor.instance,
      const Product(id: 'p2', name: 'B', price: 2),
    );
    expect(sink.records, hasLength(2));

    final quiet = newStore();
    quiet.upsert<Product>(
      ProductDescriptor.instance,
      const Product(id: 'p1', name: 'A', price: 1),
    );
    expect(sink.records, hasLength(2));
  });
}
