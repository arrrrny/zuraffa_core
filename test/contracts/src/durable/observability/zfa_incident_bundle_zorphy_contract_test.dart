// GENERATED CONTRACT TEST - DO NOT MODIFY BY HAND.
// Kills ==, !=, hashCode, copyWith, toWire/fromWire BoundaryErr and resolvePath mutants in the generated part.

import 'package:test/test.dart';
import 'package:zorphy_annotation/zorphy_annotation.dart';
import 'package:zuraffa_core/src/durable/observability/zfa_incident_bundle.dart';

void main() {
  group('ZfaIncidentBundle generated contract', () {
    test('resolves every declared JSON pointer', () {
      final lensSchemaVersion = ZfaIncidentBundle.resolvePath('/schemaVersion');
      expect(lensSchemaVersion, isNotNull);
      expect(lensSchemaVersion!.path, equals('/schemaVersion'));
      final lensCreatedAt = ZfaIncidentBundle.resolvePath('/createdAt');
      expect(lensCreatedAt, isNotNull);
      expect(lensCreatedAt!.path, equals('/createdAt'));
      final lensAppVersion = ZfaIncidentBundle.resolvePath('/appVersion');
      expect(lensAppVersion, isNotNull);
      expect(lensAppVersion!.path, equals('/appVersion'));
      final lensBootId = ZfaIncidentBundle.resolvePath('/bootId');
      expect(lensBootId, isNotNull);
      expect(lensBootId!.path, equals('/bootId'));
      final lensClockEpoch = ZfaIncidentBundle.resolvePath('/clockEpoch');
      expect(lensClockEpoch, isNotNull);
      expect(lensClockEpoch!.path, equals('/clockEpoch'));
      final lensConnectivity = ZfaIncidentBundle.resolvePath('/connectivity');
      expect(lensConnectivity, isNotNull);
      expect(lensConnectivity!.path, equals('/connectivity'));
      final lensMarketContext = ZfaIncidentBundle.resolvePath('/marketContext');
      expect(lensMarketContext, isNotNull);
      expect(lensMarketContext!.path, equals('/marketContext'));
      final lensStoreRevisions = ZfaIncidentBundle.resolvePath(
        '/storeRevisions',
      );
      expect(lensStoreRevisions, isNotNull);
      expect(lensStoreRevisions!.path, equals('/storeRevisions'));
      final lensFailure = ZfaIncidentBundle.resolvePath('/failure');
      expect(lensFailure, isNotNull);
      expect(lensFailure!.path, equals('/failure'));
      final lensDroppedRecords = ZfaIncidentBundle.resolvePath(
        '/droppedRecords',
      );
      expect(lensDroppedRecords, isNotNull);
      expect(lensDroppedRecords!.path, equals('/droppedRecords'));
      final lensRecords = ZfaIncidentBundle.resolvePath('/records');
      expect(lensRecords, isNotNull);
      expect(lensRecords!.path, equals('/records'));
    });
    test('rejects a wire missing a required field', () {
      final emptyWire = <String, Object?>{};
      final emptyResultWire = Map<String, Object?>.of(emptyWire);
      final emptyResult = ZfaIncidentBundle.fromWire(emptyResultWire);
      expect(emptyResult.isOk, isFalse);
      expect(emptyResult, isA<BoundaryErr<ZfaIncidentBundle>>());
      expect(
        (emptyResult as BoundaryErr<ZfaIncidentBundle>).violations.any(
          (FieldViolation v) =>
              v.path == '/schemaVersion' &&
              v.expected.isNotEmpty &&
              v.actual.isNotEmpty,
        ),
        isTrue,
      );
      expect(() => emptyResult.getOrThrow(), throwsStateError);
    });
  });
}
