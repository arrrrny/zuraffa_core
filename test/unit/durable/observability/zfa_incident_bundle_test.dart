import 'dart:convert';

import 'package:test/test.dart';
import 'package:zuraffa_core/durable.dart';
import 'package:zuraffa_core/runtime.dart';

/// Arbitrary caller app version for the fixture bundle — not the package
/// version, so the fixture cannot pin a release value that goes stale.
const fixtureAppVersion = '1.0.0-test';

ZfaFlightRecord _record({
  int sequence = 0,
  Map<String, Object?> data = const <String, Object?>{'amount': 42},
}) => ZfaFlightRecord.fromTrusted(
  sequence: sequence,
  kind: ZfaFlightRecordKind.intent,
  timestamp: DateTime.utc(2026, 1, 1, 12),
  traceId: 'trace-1',
  spanId: 'span-1',
  name: 'ChargeIntent',
  data: data,
);

ZfaIncidentBundle _bundle({
  ZfaFlightRecord? record,
  Map<String, String> storeRevisions = const <String, String>{
    'orders': 'rev-1',
  },
}) => ZfaIncidentBundle.fromTrusted(
  schemaVersion: zfaIncidentBundleSchemaVersion,
  createdAt: DateTime.utc(2026, 1, 1, 12, 30),
  appVersion: fixtureAppVersion,
  bootId: 'boot-1',
  clockEpoch: DateTime.utc(2026, 1, 1),
  connectivity: ZfaConnectivityState.cellular.name,
  marketContext: ZfaMarketContext.fromTrusted(
    languageTag: 'tr',
    countryCode: 'TR',
    currencyCode: 'TRY',
    timeZoneId: 'Europe/Istanbul',
    isRtl: false,
  ),
  storeRevisions: storeRevisions,
  failure: AppFailure.notFound(message: 'missing', code: 'order.missing'),
  droppedRecords: 2,
  records: <ZfaFlightRecord>[record ?? _record()],
);

void main() {
  group('ZfaIncidentBundle', () {
    test('exports a canonical JSON artifact that round-trips', () {
      final bundle = _bundle();
      expect(bundle.appVersion, fixtureAppVersion);
      final json = bundle.toTraceJson();

      expect(jsonDecode(json), isA<Map<String, Object?>>());
      expect(json, startsWith('{"appVersion"'));
      expect(zfaIncidentBundleFromTraceJson(json), bundle);
      expect(bundle.schemaVersion, zfaIncidentBundleSchemaVersion);
      expect(zfaIncidentBundleSchemaVersion, 'zfa.trace.v1');
    });

    test('is deterministic across map insertion order', () {
      final first = _bundle(
        record: _record(data: <String, Object?>{'b': 2, 'a': 1}),
      );
      final second = _bundle(
        record: _record(data: <String, Object?>{'a': 1, 'b': 2}),
      );

      expect(first.toTraceJson(), first.toTraceJson());
      expect(first.toTraceJson(), second.toTraceJson());
    });

    test(
      'resolves the recorded connectivity state, tolerating unknown names',
      () {
        expect(_bundle().connectivityState, ZfaConnectivityState.cellular);
        expect(
          _bundle().copyWith(connectivity: 'quantum-mesh').connectivityState,
          ZfaConnectivityState.offline,
        );
      },
    );

    test('rejects input that is not JSON', () {
      expect(
        () => zfaIncidentBundleFromTraceJson('{not json'),
        throwsA(
          isA<FormatException>().having(
            (error) => error.message,
            'message',
            contains('Not a .zfa.trace.json artifact'),
          ),
        ),
      );
    });

    test('rejects a JSON root that is not an object', () {
      expect(
        () => zfaIncidentBundleFromTraceJson('[1, 2]'),
        throwsA(
          isA<FormatException>().having(
            (error) => error.message,
            'message',
            contains('root must be a JSON object'),
          ),
        ),
      );
    });

    test('rejects a schemaVersion it does not understand', () {
      final wire = jsonDecode(_bundle().toTraceJson()) as Map<String, Object?>;
      wire['schemaVersion'] = 'zfa.trace.v2';

      expect(
        () => zfaIncidentBundleFromTraceJson(jsonEncode(wire)),
        throwsA(
          isA<FormatException>().having(
            (error) => error.message,
            'message',
            contains('unsupported schemaVersion zfa.trace.v2'),
          ),
        ),
      );
    });

    test('rejects a wire map that fails boundary validation', () {
      expect(
        () => zfaIncidentBundleFromTraceJson(
          jsonEncode(<String, Object?>{
            'schemaVersion': zfaIncidentBundleSchemaVersion,
          }),
        ),
        throwsA(
          isA<FormatException>().having(
            (error) => error.message,
            'message',
            contains('boundary validation'),
          ),
        ),
      );
    });
  });
}
