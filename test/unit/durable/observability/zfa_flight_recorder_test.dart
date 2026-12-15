import 'dart:convert';

import 'package:test/test.dart';
import 'package:zorphy_annotation/zorphy_annotation.dart';
import 'package:zuraffa_core/durable.dart';
import 'package:zuraffa_core/runtime.dart';
import 'package:zuraffa_core/testing.dart';

final class _ChargeIntent implements ZorphyIntentBase, ZorphyWireEncodable {
  const _ChargeIntent({required this.amount, required this.cardToken});

  final int amount;
  final String cardToken;

  @override
  Map<String, Object?> toWire() => <String, Object?>{
    'amount': amount,
    'cardToken': cardToken,
  };
}

final class _FixedClock implements ZfaClock {
  _FixedClock(this._now);

  DateTime _now;

  void advance(Duration by) => _now = _now.add(by);

  @override
  DateTime get now => _now;

  @override
  int get nowMillis => _now.millisecondsSinceEpoch;

  @override
  Future<void> sleep(Duration by) async {
    advance(by);
  }
}

const ZfaMarketContext _market = ZfaMarketContext.fromTrusted(
  languageTag: 'tr',
  countryCode: 'TR',
  currencyCode: 'TRY',
  timeZoneId: 'Europe/Istanbul',
  isRtl: false,
);

ZfaFlightRecorder _recorder({
  ZfaClock? clock,
  int maxEntries = 16,
  int maxBytes = 1 << 20,
  ZfaPiiRedactionPolicy redaction = const ZfaPiiRedactionPolicy(),
  ZfaFlightRecorderArchive? archive,
  ZfaConnectivityState initialConnectivity = ZfaConnectivityState.offline,
}) => ZfaFlightRecorder(
  clock: clock ?? ZfaVirtualClock(1),
  maxEntries: maxEntries,
  maxBytes: maxBytes,
  redaction: redaction,
  archive: archive,
  initialConnectivity: initialConnectivity,
);

void main() {
  group('ZfaFlightRecorder', () {
    test('rejects a non-positive entry or byte cap', () {
      expect(
        () => _recorder(maxEntries: 0),
        throwsA(
          isA<ArgumentError>()
              .having((error) => error.name, 'name', 'maxEntries')
              .having(
                (error) => error.message,
                'message',
                'must allow at least one entry',
              ),
        ),
      );
      expect(
        () => _recorder(maxBytes: 0),
        throwsA(
          isA<ArgumentError>()
              .having((error) => error.name, 'name', 'maxBytes')
              .having(
                (error) => error.message,
                'message',
                'must allow at least one byte',
              ),
        ),
      );
    });

    test('records every kind in order and exports the incident bundle', () {
      final clock = ZfaVirtualClock(7);
      final recorder = _recorder(clock: clock);
      final telemetry = TelemetryRecord.fromTrusted(
        name: 'http.request',
        timestamp: clock.now,
        severity: TelemetrySeverity.info,
        attributes: <String, Object?>{
          'authorization': 'Bearer live-token',
          'route': '/orders',
        },
        traceId: 'trace-1',
      );
      final failure = AppFailure.policyDenied(
        message: 'declined for person@example.com',
        code: 'card.declined',
        traceId: 'trace-1',
      );

      recorder.recordMarketContext(_market);
      clock.advance(const Duration(seconds: 1));
      recorder.recordConnectivity(ZfaConnectivityState.cellular);
      recorder.recordStoreRevision('orders', 'rev-7');
      recorder.recordBootMilestone(
        'boot.first-frame',
        data: <String, Object?>{'ms': 120},
      );
      recorder.recordTelemetry(telemetry);
      recorder.recordIntent(
        const _ChargeIntent(amount: 42, cardToken: 'tok_live'),
        traceId: 'trace-1',
        spanId: 'span-1',
      );
      clock.advance(const Duration(seconds: 1));
      recorder.recordFailure(failure, traceId: 'trace-1');

      expect(
        recorder.records.map((record) => record.kind),
        <ZfaFlightRecordKind>[
          ZfaFlightRecordKind.market,
          ZfaFlightRecordKind.connectivity,
          ZfaFlightRecordKind.storeRevision,
          ZfaFlightRecordKind.boot,
          ZfaFlightRecordKind.telemetry,
          ZfaFlightRecordKind.intent,
          ZfaFlightRecordKind.failure,
        ],
      );
      expect(recorder.entryCount, 7);
      expect(recorder.droppedRecords, 0);
      expect(recorder.nextSequence, 7);
      expect(recorder.records.first.timestamp, clock.epoch);
      expect(recorder.records.last.timestamp, clock.now);

      final bundle = recorder.export(
        appVersion: '8.0.0-dev.40',
        bootId: 'boot-1',
        failure: failure,
      );
      expect(bundle.schemaVersion, zfaIncidentBundleSchemaVersion);
      expect(bundle.createdAt, clock.now);
      expect(bundle.clockEpoch, clock.epoch);
      expect(bundle.appVersion, '8.0.0-dev.40');
      expect(bundle.bootId, 'boot-1');
      expect(bundle.connectivity, ZfaConnectivityState.cellular.name);
      expect(bundle.connectivityState, ZfaConnectivityState.cellular);
      expect(bundle.marketContext, _market);
      expect(bundle.storeRevisions, <String, String>{'orders': 'rev-7'});
      expect(bundle.failure, failure);
      expect(bundle.droppedRecords, 0);
      expect(bundle.records, hasLength(7));
      expect(recorder.connectivity, ZfaConnectivityState.cellular);
      expect(recorder.marketContext, _market);
      expect(recorder.storeRevisions, <String, String>{'orders': 'rev-7'});
    });

    test('redacts intent wire fields by policy and explicit declaration', () {
      final declared = const ZfaPiiRedactionPolicy().withRedactedFields(
        '_ChargeIntent',
        <String>{'amount'},
      );
      final recorder = _recorder(redaction: declared);
      final intent = const _ChargeIntent(amount: 42, cardToken: 'tok_live');

      final byType = recorder.recordIntent(intent, traceId: 'trace-1');
      expect(byType.data['cardToken'], zfaRedactedMarker);
      expect(byType.data['amount'], zfaRedactedMarker);

      final explicit = _recorder().recordIntent(
        intent,
        traceId: 'trace-1',
        redactedFields: <String>{'amount'},
      );
      expect(explicit.data['cardToken'], zfaRedactedMarker);
      expect(explicit.data['amount'], zfaRedactedMarker);
    });

    test('redacts telemetry attributes and scrubs failure text', () {
      final clock = ZfaVirtualClock(2);
      final recorder = _recorder(clock: clock);

      recorder.recordTelemetry(
        TelemetryRecord.fromTrusted(
          name: 'http.request',
          timestamp: clock.now,
          severity: TelemetrySeverity.info,
          attributes: <String, Object?>{
            'authorization': 'Bearer live-token',
            'route': '/orders',
          },
          traceId: 'trace-1',
        ),
      );
      recorder.recordFailure(
        AppFailure.notFound(
          message: 'no order for person@example.com',
          code: 'order.missing',
        ),
        traceId: 'trace-1',
      );

      final telemetry = recorder.records.first;
      expect(telemetry.name, 'http.request');
      expect(telemetry.traceId, 'trace-1');
      final attributes = telemetry.data['attributes']! as Map<String, Object?>;
      expect(attributes['authorization'], zfaRedactedMarker);
      expect(attributes['route'], '/orders');

      final failure = recorder.records.last;
      expect(failure.name, 'NotFoundFailure');
      expect(failure.data['message'], isNot(contains('person@example.com')));
      expect(failure.data['message'], contains(zfaRedactedMarker));
      expect(failure.data['code'], 'order.missing');
    });

    test('evicts the oldest entry past the entry cap', () {
      final recorder = _recorder(maxEntries: 2);
      recorder.recordBootMilestone('one');
      recorder.recordBootMilestone('two');
      recorder.recordBootMilestone('three');

      expect(recorder.entryCount, 2);
      expect(recorder.droppedRecords, 1);
      expect(recorder.records.map((record) => record.name), <String>[
        'two',
        'three',
      ]);
      expect(recorder.records.map((record) => record.sequence), <int>[1, 2]);
    });

    test('evicts the oldest entry past the byte cap', () {
      final clock = ZfaVirtualClock(3);
      final probe = _recorder(clock: clock);
      probe.recordBootMilestone('one');
      final oneEntryBytes = probe.byteSize;
      expect(oneEntryBytes, greaterThan(0));

      final recorder = _recorder(
        clock: clock,
        maxEntries: 10,
        maxBytes: oneEntryBytes * 2,
      );
      recorder.recordBootMilestone('one');
      recorder.recordBootMilestone('two');
      expect(recorder.entryCount, 2);
      expect(recorder.byteSize, oneEntryBytes * 2);

      recorder.recordBootMilestone('three');
      expect(recorder.entryCount, 1);
      expect(recorder.droppedRecords, 2);
      expect(recorder.records.single.name, 'three');
    });

    test('keeps the newest entry when it alone exceeds the byte cap', () {
      final recorder = _recorder(maxBytes: 1);
      recorder.recordBootMilestone('one');
      expect(recorder.entryCount, 1);
      expect(recorder.byteSize, greaterThan(1));

      recorder.recordBootMilestone('two');
      expect(recorder.entryCount, 1);
      expect(recorder.droppedRecords, 1);
      expect(recorder.records.single.name, 'two');
    });

    test('accounts bytes as UTF-8, not UTF-16 code units', () {
      final recorder = _recorder();
      final record = recorder.recordBootMilestone(
        'unicode',
        data: <String, Object?>{'note': 'ü'},
      );

      expect(utf8.encode('ü').length, 2);
      expect('ü'.length, 1);
      final canonical = zfaCanonicalJson(record.toWire());
      expect(utf8.encode(canonical).length, isNot(canonical.length));
      expect(recorder.byteSize, utf8.encode(canonical).length);
    });

    test('mirrors the ring into the archive and restores it on restart', () {
      final clock = ZfaVirtualClock(4);
      final archive = InMemoryFlightRecorderArchive();
      final first = _recorder(clock: clock, maxEntries: 2, archive: archive);
      first.recordBootMilestone('one');
      first.recordBootMilestone('two');
      first.recordBootMilestone('three');
      expect(archive.read(), hasLength(2));

      final liveBytes = first.byteSize;
      final second = _recorder(clock: clock, maxEntries: 2, archive: archive);
      expect(second.entryCount, 2);
      expect(second.byteSize, liveBytes);
      expect(second.droppedRecords, 0);
      expect(second.nextSequence, 3);
      expect(second.records.map((record) => record.name), <String>[
        'two',
        'three',
      ]);

      second.recordBootMilestone('four');
      expect(second.records.last.sequence, 3);
      expect(second.records.last.name, 'four');
    });

    test('clear empties memory, archive and captured context', () {
      final clock = ZfaVirtualClock(5);
      final archive = InMemoryFlightRecorderArchive();
      final recorder = _recorder(clock: clock, archive: archive);
      recorder.recordMarketContext(_market);
      recorder.recordConnectivity(ZfaConnectivityState.wifi);
      recorder.recordStoreRevision('orders', 'rev-1');
      recorder.recordBootMilestone('boot');
      expect(archive.read(), isNotEmpty);

      recorder.clear();

      expect(recorder.entryCount, 0);
      expect(recorder.byteSize, 0);
      expect(recorder.droppedRecords, 0);
      expect(recorder.nextSequence, 0);
      expect(recorder.marketContext, isNull);
      expect(recorder.connectivity, ZfaConnectivityState.offline);
      expect(recorder.storeRevisions, isEmpty);
      expect(archive.read(), isEmpty);
    });

    test('rejects data that is not a JSON value', () {
      final recorder = _recorder();
      expect(
        () => recorder.recordBootMilestone(
          'bad',
          data: <String, Object?>{'when': DateTime.utc(2026)},
        ),
        throwsA(
          isA<ArgumentError>()
              .having((error) => error.name, 'name', '/data')
              .having(
                (error) => error.message,
                'message',
                contains('/data/when'),
              ),
        ),
      );
      expect(recorder.entryCount, 0);
    });

    test('exposes unmodifiable views', () {
      final recorder = _recorder();
      recorder.recordBootMilestone('one');
      recorder.recordStoreRevision('orders', 'rev-1');

      final only = recorder.records.first;
      expect(() => recorder.records.add(only), throwsUnsupportedError);
      expect(
        () => recorder.storeRevisions['orders'] = 'other',
        throwsUnsupportedError,
      );
    });

    test(
      'a non-virtual clock contributes its current instant as the epoch',
      () {
        final instant = DateTime.utc(2026, 5, 1, 12);
        final recorder = _recorder(clock: _FixedClock(instant));

        final bundle = recorder.export(appVersion: '1.0.0');

        expect(bundle.clockEpoch, instant);
        expect(bundle.createdAt, instant);
        expect(bundle.connectivity, ZfaConnectivityState.offline.name);
        expect(bundle.marketContext, isNull);
        expect(bundle.failure, isNull);
        expect(bundle.bootId, isNull);
        expect(bundle.records, isEmpty);
      },
    );
  });
}
