import 'package:test/test.dart';
import 'package:zuraffa_core/runtime.dart';
import 'package:zuraffa_core/testing.dart';

/// ZFC-020 — the telemetry sink providers the testing barrel ships.
///
/// The providers are the reference implementations of `TelemetrySinkService`:
/// a host with no backend uses the no-op, and assertions read the recording
/// one. Both must observe their context on flush, because a provider that
/// swallowed a cancellation would change the caller's semantics.
void main() {
  group('NoopTelemetrySink', () {
    test('accepts records and answers Ok on a live context', () async {
      const sink = NoopTelemetrySink();
      sink.record(_record('http.request'));
      final result = await sink.flush(context: ZfaContext.root());
      expect(result.isOk, isTrue);
    });

    test('answers the typed cancellation failure when cancelled', () async {
      const sink = NoopTelemetrySink();
      final context = ZfaContext.root(
        cancellation: CancellationToken()..cancel('operator stopped'),
      );
      final result = await sink.flush(context: context);
      expect(result.isErr, isTrue);
      expect(
        result.fold((_) => null, (failure) => failure),
        isA<CancelledFailure>().having(
          (failure) => failure.message,
          'message',
          contains('operator stopped'),
        ),
      );
    });

    test(
      'answers the typed timeout failure when the deadline elapsed',
      () async {
        const sink = NoopTelemetrySink();
        final context = ZfaContext.root(deadline: _epoch);
        final result = await sink.flush(context: context);
        expect(result.isErr, isTrue);
        expect(
          result.fold((_) => null, (failure) => failure),
          isA<TimeoutFailure>(),
        );
      },
    );
  });

  group('RecordingTelemetrySink', () {
    test('keeps records in arrival order', () {
      final sink = RecordingTelemetrySink();
      final first = _record('first');
      final second = _record('second', severity: TelemetrySeverity.error);
      sink.record(first);
      sink.record(second);
      expect(sink.records, <TelemetryRecord>[first, second]);
    });

    test('records is a read-only view', () {
      final sink = RecordingTelemetrySink();
      sink.record(_record('a'));
      expect(() => sink.records.add(_record('b')), throwsUnsupportedError);
      expect(sink.records, hasLength(1));
    });

    test('flush keeps the records and observes the context', () async {
      final sink = RecordingTelemetrySink();
      sink.record(_record('a'));
      expect((await sink.flush(context: ZfaContext.root())).isOk, isTrue);
      expect(sink.records, hasLength(1));

      final cancelled = ZfaContext.root(
        cancellation: CancellationToken()..cancel(),
      );
      expect((await sink.flush(context: cancelled)).isErr, isTrue);
      expect(
        sink.records,
        hasLength(1),
        reason:
            'a flush leaves the evidence for assertions, it does not drop it',
      );
    });
  });
}

final DateTime _epoch = DateTime.fromMillisecondsSinceEpoch(0);

TelemetryRecord _record(
  String name, {
  TelemetrySeverity severity = TelemetrySeverity.info,
}) => TelemetryRecord.fromTrusted(
  name: name,
  timestamp: _epoch,
  severity: severity,
  traceId: 'trace-1',
);
