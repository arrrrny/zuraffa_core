import 'package:test/test.dart';
import 'package:zuraffa_core/runtime.dart';
import 'package:zuraffa_core/testing.dart';

/// zuraffa_core#346 — the structured instrumentation hooks wired into the
/// pipeline tap and the reaction bus.
void main() {
  group('TelemetryMiddleware instrumentation', () {
    test('emits one span per pass with the outcome', () async {
      final sink = RecordingTelemetrySink();
      final clock = ZfaVirtualClock(1);
      final context = ZfaContext.root(clock: clock);
      final tap = TelemetryMiddleware<int, String>(
        instrumentation: sink,
        name: 'orders',
      );
      final result = await tap.intercept(1, context, (input, ctx) async {
        clock.advance(const Duration(milliseconds: 5));
        return const Ok<String, AppFailure>('ok');
      });
      expect(result.valueOrNull, 'ok');
      final record = sink.records.single;
      expect(record.name, 'zfa.pipeline');
      expect(record.kind, TelemetrySignalKind.span);
      expect(record.status, TelemetryStatus.ok);
      expect(record.traceId, context.traceId);
      expect(record.spanId, context.spanId);
      expect(record.durationMicros, 5000);
      expect(record.attributes, <String, Object?>{
        'middleware': 'orders',
        'outcome': 'ok',
      });
      expect(record.severity, TelemetrySeverity.info);
    });

    test('an Err pass is an error span', () async {
      final sink = RecordingTelemetrySink();
      final tap = TelemetryMiddleware<int, String>(instrumentation: sink);
      final failure = UnexpectedFailure(message: 'boom');
      final result = await tap.intercept(
        1,
        ZfaContext.root(),
        (input, ctx) async => Err<String, AppFailure>(failure),
      );
      expect(result.errorOrNull, same(failure));
      final record = sink.records.single;
      expect(record.status, TelemetryStatus.error);
      expect(record.severity, TelemetrySeverity.error);
      expect(record.attributes, <String, Object?>{
        'middleware': 'pipeline',
        'outcome': 'error',
      });
    });

    test('a raw throw from next emits error and records an error span, then '
        'rethrows', () async {
      final sink = RecordingTelemetrySink();
      final events = <String>[];
      final tap = TelemetryMiddleware<int, String>(
        onEvent: (event, ctx) => events.add(event),
        instrumentation: sink,
      );
      final raw = StateError('raw boom');

      await expectLater(
        tap.intercept(1, ZfaContext.root(), (input, ctx) async => throw raw),
        throwsA(same(raw)),
      );
      expect(events, <String>['start', 'error']);
      final record = sink.records.single;
      expect(record.status, TelemetryStatus.error);
      expect(record.severity, TelemetrySeverity.error);
      expect(record.attributes, <String, Object?>{
        'middleware': 'pipeline',
        'outcome': 'error',
      });
    });

    test('no instrumentation is a no-op that still taps', () async {
      final events = <String>[];
      final tap = TelemetryMiddleware<int, String>(
        onEvent: (event, ctx) => events.add(event),
      );
      final result = await tap.intercept(
        1,
        ZfaContext.root(),
        (input, ctx) async => const Ok<String, AppFailure>('ok'),
      );
      expect(result.valueOrNull, 'ok');
      expect(events, <String>['start', 'ok']);
    });
  });

  group('ZfaReactionBus instrumentation', () {
    test('emits one span per hop naming the reaction and attempts', () async {
      final sink = RecordingTelemetrySink();
      final bus = ZfaReactionBus(telemetry: sink);
      bus.onSuccess<_Start, _Step>(
        (input, output) => _End(),
        reactionId: 'advance',
      );
      final result = await bus.run(
        _Start(),
        ZfaContext.root(),
        handler: _handler,
      );
      expect(result.valueOrNull?.fired, hasLength(2));
      expect(sink.records, hasLength(2));
      final root = sink.records.first;
      expect(root.name, 'zfa.reaction.hop');
      expect(root.status, TelemetryStatus.ok);
      expect(root.attributes['reactionId'], isNull);
      expect(root.attributes['attempts'], 1);
      final hop = sink.records.last;
      expect(hop.attributes['reactionId'], 'advance');
      expect(hop.attributes['attempts'], 1);
      expect(hop.kind, TelemetrySignalKind.span);
    });

    test('a failed hop is an error span', () async {
      final sink = RecordingTelemetrySink();
      final bus = ZfaReactionBus(telemetry: sink);
      final result = await bus.run(
        _Start(),
        ZfaContext.root(),
        handler: (intent, ctx) async =>
            const Err<Object?, AppFailure>(UnexpectedFailure(message: 'boom')),
      );
      expect(result.valueOrNull?.hasFailure, isTrue);
      final record = sink.records.single;
      expect(record.status, TelemetryStatus.error);
      expect(record.severity, TelemetrySeverity.error);
    });

    test('no telemetry is a no-op', () async {
      final bus = ZfaReactionBus();
      final result = await bus.run(
        _Start(),
        ZfaContext.root(),
        handler: _handler,
      );
      expect(result.valueOrNull?.output, isA<_Step>());
    });
  });
}

Future<Result<Object?, AppFailure>> _handler(
  Object? intent,
  ZfaContext context,
) async => intent is _Start
    ? const Ok<Object?, AppFailure>(_Step())
    : const Ok<Object?, AppFailure>(null);

final class _Start {
  const _Start();
}

final class _Step {
  const _Step();
}

final class _End {
  const _End();
}
