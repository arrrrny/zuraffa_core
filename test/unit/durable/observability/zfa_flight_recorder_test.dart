import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:test/test.dart';
import 'package:zorphy_annotation/zorphy_annotation.dart';
import 'package:zuraffa_core/durable.dart';
import 'package:zuraffa_core/runtime.dart';

final class _ChargeIntent implements ZorphyIntentBase, ZorphyWireEncodable {
  const _ChargeIntent({required this.amount, required this.cardToken});

  final int amount;
  final String cardToken;

  @override
  Map<String, Object?> toWire() => <String, Object?>{
    // Stable archetype discriminator the recorder keys its default record name
    // on — mirrors a generated @ZorphyIntent's wire `kind`. Never the runtime
    // type, which --obfuscate renames and which embeds generic args.
    'kind': 'ChargeIntent',
    'amount': amount,
    'cardToken': cardToken,
  };
}

final class _NoDiscriminatorIntent
    implements ZorphyIntentBase, ZorphyWireEncodable {
  const _NoDiscriminatorIntent({required this.amount});

  final int amount;

  @override
  Map<String, Object?> toWire() => <String, Object?>{'amount': amount};
}

/// An intent whose wire discriminator is present but empty — not an identifying
/// stable name, so it must also fail closed rather than be keyed as ''.
final class _EmptyKindIntent implements ZorphyIntentBase, ZorphyWireEncodable {
  const _EmptyKindIntent({required this.amount});

  final int amount;

  @override
  Map<String, Object?> toWire() => <String, Object?>{
    'kind': '',
    'amount': amount,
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

  @override
  Timer createTimer(Duration by, void Function() callback) =>
      Timer(by, callback);
}

final class _CountingArchive implements ZfaFlightRecorderArchive {
  List<ZfaFlightRecord> _records = const <ZfaFlightRecord>[];
  int writes = 0;
  int clears = 0;

  @override
  List<ZfaFlightRecord> read() => List<ZfaFlightRecord>.unmodifiable(_records);

  @override
  void write(List<ZfaFlightRecord> records) {
    writes++;
    _records = List<ZfaFlightRecord>.of(records);
  }

  @override
  void clear() {
    clears++;
    _records = const <ZfaFlightRecord>[];
  }
}

/// A [_CountingArchive] whose [failOnWrite]th write throws instead of storing.
final class _FlakyArchive implements ZfaFlightRecorderArchive {
  _FlakyArchive({required this.failOnWrite});

  final int failOnWrite;
  List<ZfaFlightRecord> _records = const <ZfaFlightRecord>[];
  int writes = 0;

  @override
  List<ZfaFlightRecord> read() => List<ZfaFlightRecord>.unmodifiable(_records);

  @override
  void write(List<ZfaFlightRecord> records) {
    writes++;
    if (writes == failOnWrite) {
      throw StateError('archive unavailable');
    }
    _records = List<ZfaFlightRecord>.of(records);
  }

  @override
  void clear() {
    _records = const <ZfaFlightRecord>[];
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

/// The package's own version, read from the root `pubspec.yaml` so the
/// asserted bundle version can never drift from the release line.
String _packageVersion() {
  for (final line in File('pubspec.yaml').readAsLinesSync()) {
    final match = RegExp(r'^version:\s*(\S+)').firstMatch(line);
    if (match != null) return match.group(1)!;
  }
  throw StateError('pubspec.yaml declares no version');
}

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
        appVersion: _packageVersion(),
        bootId: 'boot-1',
        failure: failure,
      );
      expect(bundle.schemaVersion, zfaIncidentBundleSchemaVersion);
      expect(bundle.createdAt, clock.now);
      expect(bundle.clockEpoch, clock.epoch);
      expect(bundle.appVersion, _packageVersion());
      expect(bundle.bootId, 'boot-1');
      expect(bundle.connectivity, ZfaConnectivityState.cellular.name);
      expect(bundle.connectivityState, ZfaConnectivityState.cellular);
      expect(bundle.marketContext, _market);
      expect(bundle.storeRevisions, <String, String>{'orders': 'rev-7'});
      expect(bundle.failure, isNotNull);
      expect(bundle.failure!.code, 'card.declined');
      expect(bundle.failure!.traceId, 'trace-1');
      expect(bundle.failure!.message, 'declined for $zfaRedactedMarker');
      expect(bundle.toTraceJson(), isNot(contains('person@example.com')));
      expect(bundle.droppedRecords, 0);
      expect(bundle.records, hasLength(7));
      expect(recorder.connectivity, ZfaConnectivityState.cellular);
      expect(recorder.marketContext, _market);
      expect(recorder.storeRevisions, <String, String>{'orders': 'rev-7'});
    });

    test('redacts intent wire fields by policy and explicit declaration', () {
      final declared = const ZfaPiiRedactionPolicy().withRedactedFields(
        // Keyed by the stable archetype discriminator — not the runtime type
        // ('_ChargeIntent'), which --obfuscate renames.
        'ChargeIntent',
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

    test(
      'recordIntent defaults to the stable discriminator, not the runtime type',
      () {
        // The default record name must be the intent's stable archetype
        // discriminator, never `runtimeType.toString()` (renamed by --obfuscate
        // and embedding generic arguments). The redaction policy is keyed by
        // that stable name, so a runtimeType default would miss it in a release
        // build and export the fields raw.
        final redaction = const ZfaPiiRedactionPolicy().withRedactedFields(
          'ChargeIntent',
          <String>{'amount'},
        );
        final recorder = _recorder(redaction: redaction);

        final record = recorder.recordIntent(
          const _ChargeIntent(amount: 42, cardToken: 'tok_live'),
          traceId: 'trace-1',
        );

        // Stable discriminator — not the runtime type ('_ChargeIntent').
        expect(record.name, 'ChargeIntent');
        expect(record.name, isNot('_ChargeIntent'));
        expect(record.data['amount'], zfaRedactedMarker);
        expect(record.data['cardToken'], zfaRedactedMarker);
      },
    );

    test('recordIntent fails closed (no runtimeType fallback) with no discriminator and no name', () {
      // A discriminator-less intent with no explicit name has no stable
      // identity; the recorder must fail closed rather than silently fall back
      // to the runtime type, which --obfuscate renames.
      final recorder = _recorder();
      expect(
        () => recorder.recordIntent(
          const _NoDiscriminatorIntent(amount: 1),
          traceId: 'trace-1',
        ),
        throwsA(isA<StateError>()),
      );
    });

    test(
      'recordIntent fails closed on an empty (non-identifying) discriminator',
      () {
        // An empty string is not a stable archetype name either; the recorder
        // must fail closed rather than key the policy on ''.
        final recorder = _recorder();
        expect(
          () => recorder.recordIntent(
            const _EmptyKindIntent(amount: 1),
            traceId: 'trace-1',
          ),
          throwsA(isA<StateError>()),
        );
      },
    );

    test('redacts the failure it exports into the bundle', () {
      final recorder = _recorder();
      final failure = AppFailure.policyDenied(
        message: 'declined for person@example.com',
        code: 'card.declined',
      );
      recorder.recordFailure(failure, traceId: 'trace-1');

      final bundle = recorder.export(appVersion: '1.0.0', failure: failure);

      expect(bundle.failure, isNotNull);
      expect(bundle.failure!.message, contains(zfaRedactedMarker));
      expect(
        () => const ZfaPiiRedactionPolicy().assertRedacted(bundle.toWire()),
        returnsNormally,
      );
      expect(bundle.toTraceJson(), isNot(contains('person@example.com')));
    });

    test('an explicit name replaces the runtime type on the record', () {
      final declared = const ZfaPiiRedactionPolicy().withRedactedFields(
        'ChargeIntent',
        <String>{'amount'},
      );
      final recorder = _recorder(redaction: declared);

      final intent = recorder.recordIntent(
        const _ChargeIntent(amount: 42, cardToken: 'tok_live'),
        traceId: 'trace-1',
        name: 'ChargeIntent',
      );
      expect(intent.name, 'ChargeIntent');
      expect(intent.data['amount'], zfaRedactedMarker);
      expect(intent.data['cardToken'], zfaRedactedMarker);

      final failure = recorder.recordFailure(
        AppFailure.timeout(message: 'slow', code: 'io.timeout'),
        traceId: 'trace-1',
        name: 'Timeout',
      );
      expect(failure.name, 'Timeout');
      expect(failure.data['code'], 'io.timeout');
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
      first.export(appVersion: '1.0.0');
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

    test(
      'restores telemetry/intent/failure records through the healing switch',
      () {
        // _restoreCapturedState (zfa_flight_recorder.dart:505-534) switches on the
        // record kind: connectivity/market/storeRevision are healed+redacted, while
        // boot/telemetry/intent/failure fall through the break cases (531-534).
        final clock = ZfaVirtualClock(8);
        final archive = InMemoryFlightRecorderArchive();
        final first = _recorder(clock: clock, maxEntries: 10, archive: archive);
        final telemetry = TelemetryRecord.fromTrusted(
          name: 'http.request',
          timestamp: clock.now,
          severity: TelemetrySeverity.info,
          attributes: <String, Object?>{'route': '/orders'},
          traceId: 'trace-1',
        );
        final failure = AppFailure.policyDenied(
          message: 'declined',
          code: 'card.declined',
          traceId: 'trace-1',
        );
        first.recordTelemetry(telemetry);
        first.recordIntent(
          const _ChargeIntent(amount: 1, cardToken: 'tok'),
          traceId: 'trace-1',
        );
        first.recordFailure(failure, traceId: 'trace-1');
        first.export(appVersion: '1.0.0');

        final second = _recorder(
          clock: clock,
          maxEntries: 10,
          archive: archive,
        );
        expect(second.entryCount, 3);
        expect(
          second.records.map((record) => record.kind),
          containsAll(<ZfaFlightRecordKind>[
            ZfaFlightRecordKind.telemetry,
            ZfaFlightRecordKind.intent,
            ZfaFlightRecordKind.failure,
          ]),
        );
      },
    );

    test('clear empties memory, archive and captured context', () {
      final clock = ZfaVirtualClock(5);
      final archive = InMemoryFlightRecorderArchive();
      final recorder = _recorder(clock: clock, archive: archive);
      recorder.recordMarketContext(_market);
      recorder.recordConnectivity(ZfaConnectivityState.wifi);
      recorder.recordStoreRevision('orders', 'rev-1');
      recorder.recordBootMilestone('boot');
      recorder.export(appVersion: '1.0.0');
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

    test('coalesces archive writes until a flush point', () {
      final archive = _CountingArchive();
      final recorder = _recorder(archive: archive);
      expect(archive.writes, 1); // the constructor syncs the re-bounded ring

      recorder.recordBootMilestone('one');
      recorder.recordBootMilestone('two');
      expect(archive.writes, 1);

      recorder.export(appVersion: '1.0.0');
      expect(archive.writes, 2);
      expect(archive.read().map((record) => record.name), <String>[
        'one',
        'two',
      ]);

      // A clear drops the mirror and the pending window with it.
      for (var index = 0; index < 3; index++) {
        recorder.recordBootMilestone('m$index');
      }
      recorder.clear();
      expect(archive.clears, 1);
      for (var index = 0; index < 15; index++) {
        recorder.recordBootMilestone('n$index');
      }
      expect(archive.writes, 2);
    });

    test('flushes the archive once the pending window fills', () {
      final archive = _CountingArchive();
      final recorder = _recorder(archive: archive, maxEntries: 32);
      for (var index = 0; index < 15; index++) {
        recorder.recordBootMilestone('m$index');
      }
      expect(archive.writes, 1);

      recorder.recordBootMilestone('m15');
      expect(archive.writes, 2);
      expect(archive.read(), hasLength(16));
    });

    test('retries the archive mirror after a failed write', () {
      final archive = _FlakyArchive(failOnWrite: 2);
      final recorder = _recorder(archive: archive, maxEntries: 32);
      expect(archive.writes, 1); // the constructor syncs the re-bounded ring

      for (var index = 0; index < 15; index++) {
        recorder.recordBootMilestone('m$index');
      }
      expect(archive.writes, 1);

      // The 16th append fills the pending window and its write throws: the
      // window stays pending, so the next append retries the mirror instead
      // of waiting another full window.
      expect(() => recorder.recordBootMilestone('m15'), throwsStateError);
      expect(archive.writes, 2);

      recorder.recordBootMilestone('m16');
      expect(archive.writes, 3);
      expect(archive.read().last.name, 'm16');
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

    test('a non-virtual clock uses the oldest record as the epoch', () {
      final start = DateTime.utc(2026, 5, 1, 12);
      final clock = _FixedClock(start);
      final recorder = _recorder(clock: clock);
      recorder.recordBootMilestone('one');
      clock.advance(const Duration(seconds: 4));
      recorder.recordBootMilestone('two');

      final bundle = recorder.export(appVersion: '1.0.0');

      expect(bundle.clockEpoch, start);
      expect(bundle.createdAt, start.add(const Duration(seconds: 4)));
    });

    test('a non-virtual clock contributes its current instant when empty', () {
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
    });

    test(
      'computes each record byte size once and never re-encodes on eviction',
      () {
        // AC1: eviction subtracts a stored size; the old implementation re-encoded
        // every evicted record with _sizeOf inside _trim(). No behavioural
        // difference exposes that, so the property is structural.
        final source = File(
          'lib/src/durable/observability/zfa_flight_recorder.dart',
        ).readAsStringSync();

        final trimStart = source.indexOf('void _trim()');
        expect(trimStart, greaterThan(-1));
        final trimEnd = source.indexOf('void _markArchiveDirty()', trimStart);
        expect(trimEnd, greaterThan(trimStart));
        final trimBody = source.substring(trimStart, trimEnd);
        expect(
          trimBody.split('_sizeOf(').length - 1,
          0,
          reason:
              '_trim() must not re-encode evicted records; '
              'it should subtract a stored size',
        );

        // The append path computes exactly one size per record.
        final appendStart = source.indexOf('ZfaFlightRecord _append(');
        expect(appendStart, greaterThan(-1));
        final appendEnd = source.indexOf('void _trim()', appendStart);
        final appendBody = source.substring(appendStart, appendEnd);
        expect(appendBody.split('_sizeOf(').length - 1, 1);
      },
    );

    test('keeps byte accounting exact across mixed-size multibyte evictions', () {
      final clock = ZfaVirtualClock(9);
      // Entry-cap eviction with payloads of varying multi-byte sizes: the ring
      // total must equal the sum of the surviving records' canonical UTF-8
      // sizes, proving the stored sizes are subtracted correctly.
      final byEntries = _recorder(clock: clock, maxEntries: 5);
      for (var index = 0; index < 60; index++) {
        byEntries.recordBootMilestone(
          'm$index',
          data: <String, Object?>{
            'note': 'ü' * (1 + index % 7), // 2 UTF-8 bytes per 'ü'
            'pad': 'x' * (index % 11),
          },
        );
      }
      var expectedEntries = 0;
      for (final record in byEntries.records) {
        expectedEntries += utf8
            .encode(zfaCanonicalJson(record.toWire()))
            .length;
      }
      expect(byEntries.byteSize, expectedEntries);
      expect(byEntries.entryCount, 5);
      expect(byEntries.droppedRecords, 55);
      expect(byEntries.records.last.name, 'm59');

      // Byte-cap eviction with mixed sizes: a cap just above one small record
      // forces byte-driven evictions while sizes keep varying.
      final probe = _recorder(clock: clock);
      probe.recordBootMilestone(
        'probe',
        data: <String, Object?>{'note': 'ü' * 3},
      );
      final oneByte = probe.byteSize;
      final byBytes = _recorder(
        clock: clock,
        maxEntries: 1000,
        maxBytes: oneByte + 50,
      );
      for (var index = 0; index < 40; index++) {
        byBytes.recordBootMilestone(
          'b$index',
          data: <String, Object?>{
            'note': 'ü' * (1 + index % 5),
            'pad': 'y' * (index % 9),
          },
        );
      }
      var expectedBytes = 0;
      for (final record in byBytes.records) {
        expectedBytes += utf8.encode(zfaCanonicalJson(record.toWire())).length;
      }
      expect(byBytes.byteSize, expectedBytes);
      expect(byBytes.entryCount, lessThan(40));
      expect(byBytes.droppedRecords, greaterThan(0));
      expect(byBytes.records.last.name, 'b39');
    });

    group('_redactedFailure redacted-decoding fallback', () {
      test(
        'a non-string redacted field yields an UnexpectedFailure, not null',
        () {
          final redaction = const ZfaPiiRedactionPolicy().withRedactedFields(
            'NetworkFailure',
            <String>{'statusCode'},
          );
          final recorder = _recorder(redaction: redaction);
          final failure = AppFailure.network(
            message: 'upstream Bearer secret123 failed',
            code: 'upstream.timeout',
            traceId: 'trace-abc',
            statusCode: 503,
          );

          final bundle = recorder.export(appVersion: '1.0.0', failure: failure);

          expect(bundle.failure, isNotNull);
          expect(bundle.failure, isA<UnexpectedFailure>());
          expect(bundle.failure, isNot(isA<NetworkFailure>()));
          expect(bundle.failure!.traceId, 'trace-abc');
          expect(bundle.failure!.code, 'upstream.timeout');
          expect(bundle.failure!.message, 'upstream Bearer <redacted> failed');
          expect(bundle.failure!.message, isNot(contains('secret123')));
        },
      );

      test('a redacted message falls back to the redacted marker', () {
        final redaction = const ZfaPiiRedactionPolicy().withRedactedFields(
          'NetworkFailure',
          <String>{'statusCode', 'message'},
        );
        final recorder = _recorder(redaction: redaction);
        final failure = AppFailure.network(
          message: 'upstream secret123 failed',
          code: 'upstream.timeout',
          traceId: 'trace-abc',
          statusCode: 503,
        );

        final bundle = recorder.export(appVersion: '1.0.0', failure: failure);

        expect(bundle.failure, isA<UnexpectedFailure>());
        expect(bundle.failure!.message, zfaRedactedMarker);
        expect(bundle.failure!.traceId, 'trace-abc');
        expect(bundle.failure!.code, 'upstream.timeout');
      });

      test('an InterruptedFailure with a non-JSON partialOutput falls back, '
          'not null', () {
        final recorder = _recorder();
        final failure = InterruptedFailure(
          message: 'worker torn down',
          traceId: 'trace-abc',
          code: 'worker.interrupted',
          partialOutput: <String, Object?>{'when': DateTime.utc(2026, 1, 1)},
        );

        final bundle = recorder.export(appVersion: '1.0.0', failure: failure);

        expect(bundle.failure, isNotNull);
        expect(bundle.failure, isA<UnexpectedFailure>());
        expect(bundle.failure, isNot(isA<InterruptedFailure>()));
        expect(bundle.failure!.traceId, 'trace-abc');
        expect(bundle.failure!.code, 'worker.interrupted');
        expect(bundle.failure!.message, 'worker torn down');
        // The corrupt partialOutput must not survive into the exported failure:
        // the whole InterruptedFailure was replaced, not partially exported.
        expect(
          bundle.failure!.toWire().containsKey('partialOutput'),
          isFalse,
          reason: 'the non-JSON partialOutput was replaced, not exported',
        );
      });

      test(
        'negative control: a valid NetworkFailure round-trips unchanged',
        () {
          final recorder = _recorder();
          final failure = AppFailure.network(
            message: 'Bearer secret123 rejected',
            code: 'upstream.rejected',
            traceId: 'trace-abc',
          );

          final bundle = recorder.export(appVersion: '1.0.0', failure: failure);

          expect(bundle.failure, isA<NetworkFailure>());
          expect(bundle.failure!.message, 'Bearer <redacted> rejected');
          expect(bundle.failure!.traceId, 'trace-abc');
          expect(bundle.failure!.code, 'upstream.rejected');
        },
      );
    });
  });

  group('ZfaFlightRecorder stable failure name (#651)', () {
    test('zfaStableFailureName keys on the stable archetype name, not runtimeType', () {
      // Negative control: the key is the archetype's stable name, the value the
      // redaction policy is keyed by — never `runtimeType.toString()`, which
      // `--obfuscate` renames in a release build.
      expect(
        zfaStableFailureName(AppFailure.network(message: 'm', traceId: 't')),
        'NetworkFailure',
      );
      expect(
        zfaStableFailureName(AppFailure.rateLimit(message: 'm', traceId: 't')),
        'RateLimitFailure',
      );
      expect(
        zfaStableFailureName(AppFailure.timeout(message: 'm', traceId: 't')),
        'TimeoutFailure',
      );
      expect(
        zfaStableFailureName(
          AppFailure.boundaryViolation(
            message: 'm',
            violations: const <FieldViolation>[
              FieldViolation(path: '/x', expected: 'string', actual: 'int'),
            ],
            traceId: 't',
          ),
        ),
        'BoundaryViolationFailure',
      );
      expect(
        zfaStableFailureName(AppFailure.cancelled(message: 'm', traceId: 't')),
        'CancelledFailure',
      );
      expect(
        zfaStableFailureName(
          AppFailure.interrupted(message: 'm', traceId: 't'),
        ),
        'InterruptedFailure',
      );
      expect(
        zfaStableFailureName(
          AppFailure.compositeAbort(
            message: 'm',
            failures: <AppFailure>[AppFailure.timeout(message: 'c')],
            attemptedCompensations: 1,
            traceId: 't',
          ),
        ),
        'CompositeAbortFailure',
      );
      expect(
        zfaStableFailureName(AppFailure.conflict(message: 'm', traceId: 't')),
        'ConflictFailure',
      );
      expect(
        zfaStableFailureName(AppFailure.notFound(message: 'm', traceId: 't')),
        'NotFoundFailure',
      );
      expect(
        zfaStableFailureName(
          AppFailure.policyDenied(message: 'm', traceId: 't'),
        ),
        'PolicyDeniedFailure',
      );
      expect(
        zfaStableFailureName(
          AppFailure.unauthenticated(message: 'm', traceId: 't'),
        ),
        'UnauthenticatedFailure',
      );
      expect(
        zfaStableFailureName(AppFailure.storage(message: 'm', traceId: 't')),
        'StorageFailure',
      );
      expect(
        zfaStableFailureName(AppFailure.unexpected(message: 'm', traceId: 't')),
        'UnexpectedFailure',
      );
      expect(
        zfaStableFailureName(
          AppFailure.syncCursorRejected(message: 'm', traceId: 't'),
        ),
        'SyncCursorRejectedFailure',
      );
    });

    test('InterruptedFailure key equals its descriptor typeName (the one '
        'variant with a reflection-free descriptor)', () {
      // zorphy emits a static descriptor const with typeName for
      // InterruptedFailure only (arrrrny/zuraffa#1167, partial); the other 13
      // variants expose field-level descriptors, so the helper↔descriptor
      // identity is pinned here for this variant until the generator carries
      // it for every variant.
      expect(
        zfaStableFailureName(
          AppFailure.interrupted(message: 'm', traceId: 't'),
        ),
        InterruptedFailure.descriptor.typeName,
      );
    });

    test('redacts a declared field under the stable archetype name when name is '
        'omitted', () {
      // The policy is keyed by the archetype typeName ('NetworkFailure'), not
      // by anything `runtimeType.toString()` would need to be tricked into.
      final redaction = const ZfaPiiRedactionPolicy().withRedactedFields(
        'NetworkFailure',
        <String>{'vendorCode'},
      );
      final recorder = _recorder(
        clock: ZfaVirtualClock(0),
        redaction: redaction,
      );
      final failure = AppFailure.network(
        message: 'boom',
        traceId: 'trace-1',
        vendorCode: 'vendor_secret_123',
      );

      recorder.recordFailure(failure, traceId: 'trace-1'); // name omitted

      // The recorded failure's wire is redacted under the stable archetype key.
      expect(recorder.records.last.data['vendorCode'], zfaRedactedMarker);
      expect(
        recorder.records.last.data.values,
        isNot(contains('vendor_secret_123')),
      );
      expect(
        () => redaction.assertRedacted(recorder.records.last.data),
        returnsNormally,
      );

      // The export path (_redactedFailure) redacts the same way.
      final bundle = recorder.export(appVersion: '1.0.0', failure: failure);
      expect(bundle.failure, isA<NetworkFailure>());
      expect((bundle.failure! as NetworkFailure).vendorCode, zfaRedactedMarker);
      expect(bundle.toWire(), isNot(contains('vendor_secret_123')));

      // Isolation: a default policy (no stable-key entry) does not redact
      // 'vendorCode', so the redaction above is the stable-key policy, not a
      // default sensitive-key fragment.
      final plain = _recorder(clock: ZfaVirtualClock(0));
      plain.recordFailure(failure, traceId: 'trace-1');
      expect(plain.records.last.data['vendorCode'], 'vendor_secret_123');
    });

    test('an explicit name still wins for the policy lookup (record path)', () {
      final redaction = const ZfaPiiRedactionPolicy().withRedactedFields(
        'custom-name',
        <String>{'vendorCode'},
      );
      final recorder = _recorder(
        clock: ZfaVirtualClock(0),
        redaction: redaction,
      );
      final failure = AppFailure.network(
        message: 'boom',
        traceId: 'trace-1',
        vendorCode: 'vendor_secret_123',
      );

      // Explicit `name` drives the record's policy lookup, not the stable
      // archetype name.
      recorder.recordFailure(failure, traceId: 'trace-1', name: 'custom-name');
      expect(recorder.records.last.data['vendorCode'], zfaRedactedMarker);

      // Without the override the same policy (keyed 'custom-name') must not
      // match the stable 'NetworkFailure' key, so the field survives in the
      // record — proving the explicit name, not a default, did the redaction.
      final recorder2 = _recorder(
        clock: ZfaVirtualClock(0),
        redaction: redaction,
      );
      recorder2.recordFailure(failure, traceId: 'trace-1'); // no name
      expect(recorder2.records.last.data['vendorCode'], 'vendor_secret_123');
    });
  });

  group('ZfaFlightRecorder restart reconstruction and export redaction (#689)', () {
    test('restart reconstructs connectivity/market/storeRevisions from the archive', () {
      final clock = ZfaVirtualClock(11);
      final archive = InMemoryFlightRecorderArchive();
      final first = _recorder(clock: clock, archive: archive);
      first.recordMarketContext(_market);
      first.recordConnectivity(ZfaConnectivityState.cellular);
      first.recordStoreRevision('orders', 'rev-7');
      first.recordStoreRevision('payments', 'pay-rev-3');
      first.export(appVersion: '1.0.0'); // flush the archive mirror

      final second = _recorder(clock: clock, archive: archive);
      expect(second.connectivity, ZfaConnectivityState.cellular);
      expect(second.marketContext, _market);
      expect(second.storeRevisions, <String, String>{
        'orders': 'rev-7',
        'payments': 'pay-rev-3',
      });

      // The restored ring continues its sequence and live appends work.
      second.recordBootMilestone('after-restart');
      expect(second.records.last.sequence, 4);
      expect(second.records.last.name, 'after-restart');
      expect(second.storeRevisions, containsPair('orders', 'rev-7'));
    });

    test('export redacts the market context through its declared fields', () {
      final redaction = const ZfaPiiRedactionPolicy().withRedactedFields(
        'ZfaMarketContext',
        <String>{'currencyCode'},
      );
      final recorder = _recorder(redaction: redaction);
      recorder.recordMarketContext(_market);

      final bundle = recorder.export(appVersion: '1.0.0');

      expect(bundle.marketContext, isNotNull);
      expect(bundle.marketContext!.currencyCode, zfaRedactedMarker);
      expect(bundle.marketContext!.languageTag, 'tr');
      expect(bundle.marketContext!.countryCode, 'TR');
      // The ring record and the bundle agree: both redacted under the same key.
      final marketRecord = recorder.records.firstWhere(
        (record) => record.kind == ZfaFlightRecordKind.market,
      );
      expect(marketRecord.data['currencyCode'], zfaRedactedMarker);
    });

    test(
      'scrubs a store revision credential into the record and the bundle',
      () {
        final recorder = _recorder();
        recorder.recordStoreRevision('orders', 'rev Bearer tok_live123');
        recorder.recordStoreRevision('payments', 'pay person@example.com');

        final payments = recorder.records.firstWhere(
          (record) => record.name == 'store.payments',
        );
        expect(payments.data['revision'], 'pay $zfaRedactedMarker');
        expect(recorder.storeRevisions, <String, String>{
          'orders': 'rev Bearer $zfaRedactedMarker',
          'payments': 'pay $zfaRedactedMarker',
        });

        final bundle = recorder.export(appVersion: '1.0.0');
        expect(bundle.storeRevisions, recorder.storeRevisions);
        expect(bundle.toWire().toString(), isNot(contains('tok_live123')));
        expect(
          bundle.toWire().toString(),
          isNot(contains('person@example.com')),
        );
      },
    );

    test('a legacy archive with a raw store revision heals the ring and exports clean', () {
      final clock = ZfaVirtualClock(13);
      final archive = InMemoryFlightRecorderArchive();
      // A pre-fix archive: the old recordStoreRevision wrote the raw
      // revision into the ring record itself.
      archive.write(<ZfaFlightRecord>[
        ZfaFlightRecord.fromTrusted(
          sequence: 0,
          kind: ZfaFlightRecordKind.storeRevision,
          timestamp: clock.now,
          traceId: '',
          name: 'store.orders',
          data: <String, Object?>{
            'store': 'orders',
            'revision': 'rev Bearer tok_legacy999',
          },
        ),
      ]);

      final recorder = _recorder(clock: clock, archive: archive);

      // The restored map is redacted (it always was) — but the ring record
      // must be healed too, or export() emits the raw revision through the
      // records timeline.
      expect(recorder.storeRevisions, <String, String>{
        'orders': 'rev Bearer $zfaRedactedMarker',
      });
      expect(
        recorder.records.single.data['revision'],
        'rev Bearer $zfaRedactedMarker',
      );

      final bundle = recorder.export(appVersion: '1.0.0');
      expect(bundle.toWire().toString(), isNot(contains('tok_legacy999')));
      // The constructor re-persists the healed ring, so the archive mirror
      // carries the redacted form and a later restart does not re-leak.
      expect(
        archive.read().single.data['revision'],
        'rev Bearer $zfaRedactedMarker',
      );
    });

    test(
      'a corrupt market record on restart does not throw and keeps the ring',
      () {
        final clock = ZfaVirtualClock(12);
        final archive = InMemoryFlightRecorderArchive();
        archive.write(<ZfaFlightRecord>[
          ZfaFlightRecord.fromTrusted(
            sequence: 0,
            kind: ZfaFlightRecordKind.market,
            timestamp: clock.now,
            traceId: '',
            name: 'market.TR',
            // A market record whose currencyCode is not a string: the boundary
            // rejects the reconstruction, not the recorder startup.
            data: <String, Object?>{
              'languageTag': 'tr',
              'countryCode': 'TR',
              'currencyCode': 42,
              'timeZoneId': 'Europe/Istanbul',
              'isRtl': false,
            },
          ),
        ]);

        final recorder = _recorder(clock: clock, archive: archive);
        expect(recorder.marketContext, isNull);
        expect(recorder.entryCount, 1); // the corrupt record stays in the ring
        expect(recorder.nextSequence, 1);
      },
    );
  });
}
