// GENERATED CONTRACT TEST - DO NOT MODIFY BY HAND.
// Kills ==, !=, hashCode, copyWith, toWire/fromWire BoundaryErr and resolvePath mutants in the generated part.

import 'package:test/test.dart';
import 'package:zorphy_annotation/zorphy_annotation.dart';
import 'package:zuraffa_core/src/runtime/route/zfa_route_state.dart';

void main() {
  group('ZfaRouteState generated contract', () {
    test('round-trips, compares structurally, and renders every field', () {
      final baseline = ZfaRouteState.fromTrusted(
        location: 'location-alpha-0',
        path: 'path-alpha-1',
        matchedLocation: 'matchedLocation-alpha-2',
        pathParameters: <String, String>{
          'pathParametersKey-alpha-4': 'pathParametersValue-alpha-5',
        },
        queryParameters: <String, String>{
          'queryParametersKey-alpha-5': 'queryParametersValue-alpha-6',
        },
        windowId: 'windowId-alpha-5',
        ingress: ZfaRouteIngress.navigation,
      );
      final clone = ZfaRouteState.fromTrusted(
        location: 'location-alpha-0',
        path: 'path-alpha-1',
        matchedLocation: 'matchedLocation-alpha-2',
        pathParameters: <String, String>{
          'pathParametersKey-alpha-4': 'pathParametersValue-alpha-5',
        },
        queryParameters: <String, String>{
          'queryParametersKey-alpha-5': 'queryParametersValue-alpha-6',
        },
        windowId: 'windowId-alpha-5',
        ingress: ZfaRouteIngress.navigation,
      );
      expect(baseline, equals(clone));
      expect(clone, equals(baseline));
      expect(baseline.hashCode, equals(clone.hashCode));
      expect(baseline, isNot(equals(Object())));
      expect(baseline.copyWith(), equals(baseline));
      final wire = baseline.toWire();
      final decoded = ZfaRouteState.fromWire(Map<String, Object?>.of(wire));
      expect(decoded.isOk, isTrue);
      expect(decoded.valueOrNull, equals(baseline));
      expect(decoded.getOrThrow().hashCode, equals(baseline.hashCode));
      final trusted = ZfaRouteState.fromTrusted(
        location: 'location-alpha-0',
        path: 'path-alpha-0',
        matchedLocation: 'matchedLocation-alpha-0',
        pathParameters: <String, String>{
          'pathParametersKey-alpha-1': 'pathParametersValue-alpha-2',
        },
        queryParameters: <String, String>{
          'queryParametersKey-alpha-1': 'queryParametersValue-alpha-2',
        },
        windowId: 'windowId-alpha-0',
        ingress: ZfaRouteIngress.navigation,
      );
      expect(trusted, isA<ZfaRouteState>());
      final rendered = baseline.toString();
      expect(rendered, contains('ZfaRouteState'));
      expect(rendered, contains('location'));
      expect(rendered, contains('path'));
      expect(rendered, contains('matchedLocation'));
      expect(rendered, contains('pathParameters'));
      expect(rendered, contains('queryParameters'));
      expect(rendered, contains('windowId'));
      expect(rendered, contains('tabId'));
      expect(rendered, contains('profileId'));
      expect(rendered, contains('ingress'));
      expect(rendered, contains('sourceUri'));
    });
    test('resolves every declared JSON pointer', () {
      final lensLocation = ZfaRouteState.resolvePath('/location');
      expect(lensLocation, isNotNull);
      expect(lensLocation!.path, equals('/location'));
      final lensPath = ZfaRouteState.resolvePath('/path');
      expect(lensPath, isNotNull);
      expect(lensPath!.path, equals('/path'));
      final lensMatchedLocation = ZfaRouteState.resolvePath('/matchedLocation');
      expect(lensMatchedLocation, isNotNull);
      expect(lensMatchedLocation!.path, equals('/matchedLocation'));
      final lensPathParameters = ZfaRouteState.resolvePath('/pathParameters');
      expect(lensPathParameters, isNotNull);
      expect(lensPathParameters!.path, equals('/pathParameters'));
      final lensQueryParameters = ZfaRouteState.resolvePath('/queryParameters');
      expect(lensQueryParameters, isNotNull);
      expect(lensQueryParameters!.path, equals('/queryParameters'));
      final lensWindowId = ZfaRouteState.resolvePath('/windowId');
      expect(lensWindowId, isNotNull);
      expect(lensWindowId!.path, equals('/windowId'));
      final lensTabId = ZfaRouteState.resolvePath('/tabId');
      expect(lensTabId, isNotNull);
      expect(lensTabId!.path, equals('/tabId'));
      final lensProfileId = ZfaRouteState.resolvePath('/profileId');
      expect(lensProfileId, isNotNull);
      expect(lensProfileId!.path, equals('/profileId'));
      final lensIngress = ZfaRouteState.resolvePath('/ingress');
      expect(lensIngress, isNotNull);
      expect(lensIngress!.path, equals('/ingress'));
      final lensSourceUri = ZfaRouteState.resolvePath('/sourceUri');
      expect(lensSourceUri, isNotNull);
      expect(lensSourceUri!.path, equals('/sourceUri'));
    });
    test('isolates every field in ==, hashCode and copyWith', () {
      final baseline = ZfaRouteState.fromTrusted(
        location: 'location-alpha-0',
        path: 'path-alpha-1',
        matchedLocation: 'matchedLocation-alpha-2',
        pathParameters: <String, String>{
          'pathParametersKey-alpha-4': 'pathParametersValue-alpha-5',
        },
        queryParameters: <String, String>{
          'queryParametersKey-alpha-5': 'queryParametersValue-alpha-6',
        },
        windowId: 'windowId-alpha-5',
        ingress: ZfaRouteIngress.navigation,
      );
      final updated0 = baseline.copyWith(location: 'location-beta-1');
      expect(updated0.location, equals('location-beta-1'));
      expect(updated0, isNot(equals(baseline)));
      expect(baseline, isNot(equals(updated0)));
      expect(updated0 != baseline, isTrue);
      expect(baseline != updated0, isTrue);
      expect(updated0.hashCode, isNot(equals(baseline.hashCode)));
      final updated1 = baseline.copyWith(path: 'path-beta-2');
      expect(updated1.path, equals('path-beta-2'));
      expect(updated1, isNot(equals(baseline)));
      expect(baseline, isNot(equals(updated1)));
      expect(updated1 != baseline, isTrue);
      expect(baseline != updated1, isTrue);
      expect(updated1.hashCode, isNot(equals(baseline.hashCode)));
      final updated2 = baseline.copyWith(
        matchedLocation: 'matchedLocation-beta-3',
      );
      expect(updated2.matchedLocation, equals('matchedLocation-beta-3'));
      expect(updated2, isNot(equals(baseline)));
      expect(baseline, isNot(equals(updated2)));
      expect(updated2 != baseline, isTrue);
      expect(baseline != updated2, isTrue);
      expect(updated2.hashCode, isNot(equals(baseline.hashCode)));
      final updated3 = baseline.copyWith(
        pathParameters: <String, String>{
          'pathParametersKey-alpha-4': 'pathParametersValue-beta-6',
        },
      );
      expect(
        updated3.pathParameters,
        equals(<String, String>{
          'pathParametersKey-alpha-4': 'pathParametersValue-beta-6',
        }),
      );
      expect(updated3, isNot(equals(baseline)));
      expect(baseline, isNot(equals(updated3)));
      expect(updated3 != baseline, isTrue);
      expect(baseline != updated3, isTrue);
      expect(updated3.hashCode, isNot(equals(baseline.hashCode)));
      final updated4 = baseline.copyWith(
        queryParameters: <String, String>{
          'queryParametersKey-alpha-5': 'queryParametersValue-beta-7',
        },
      );
      expect(
        updated4.queryParameters,
        equals(<String, String>{
          'queryParametersKey-alpha-5': 'queryParametersValue-beta-7',
        }),
      );
      expect(updated4, isNot(equals(baseline)));
      expect(baseline, isNot(equals(updated4)));
      expect(updated4 != baseline, isTrue);
      expect(baseline != updated4, isTrue);
      expect(updated4.hashCode, isNot(equals(baseline.hashCode)));
      final updated5 = baseline.copyWith(windowId: 'windowId-beta-6');
      expect(updated5.windowId, equals('windowId-beta-6'));
      expect(updated5, isNot(equals(baseline)));
      expect(baseline, isNot(equals(updated5)));
      expect(updated5 != baseline, isTrue);
      expect(baseline != updated5, isTrue);
      expect(updated5.hashCode, isNot(equals(baseline.hashCode)));
      final updated6 = baseline.copyWith(tabId: 'tabId-beta-7');
      expect(updated6.tabId, equals('tabId-beta-7'));
      expect(updated6, isNot(equals(baseline)));
      expect(baseline, isNot(equals(updated6)));
      expect(updated6 != baseline, isTrue);
      expect(baseline != updated6, isTrue);
      expect(updated6.hashCode, isNot(equals(baseline.hashCode)));
      final cleared6 = updated6.copyWith(tabId: null);
      expect(cleared6.tabId, isNull);
      expect(cleared6 != updated6, isTrue);
      expect(cleared6, isNot(equals(updated6)));
      final updated7 = baseline.copyWith(profileId: 'profileId-beta-8');
      expect(updated7.profileId, equals('profileId-beta-8'));
      expect(updated7, isNot(equals(baseline)));
      expect(baseline, isNot(equals(updated7)));
      expect(updated7 != baseline, isTrue);
      expect(baseline != updated7, isTrue);
      expect(updated7.hashCode, isNot(equals(baseline.hashCode)));
      final cleared7 = updated7.copyWith(profileId: null);
      expect(cleared7.profileId, isNull);
      expect(cleared7 != updated7, isTrue);
      expect(cleared7, isNot(equals(updated7)));
      final updated8 = baseline.copyWith(ingress: ZfaRouteIngress.deepLink);
      expect(updated8.ingress, equals(ZfaRouteIngress.deepLink));
      expect(updated8, isNot(equals(baseline)));
      expect(baseline, isNot(equals(updated8)));
      expect(updated8 != baseline, isTrue);
      expect(baseline != updated8, isTrue);
      expect(updated8.hashCode, isNot(equals(baseline.hashCode)));
      final updated9 = baseline.copyWith(sourceUri: 'sourceUri-beta-10');
      expect(updated9.sourceUri, equals('sourceUri-beta-10'));
      expect(updated9, isNot(equals(baseline)));
      expect(baseline, isNot(equals(updated9)));
      expect(updated9 != baseline, isTrue);
      expect(baseline != updated9, isTrue);
      expect(updated9.hashCode, isNot(equals(baseline.hashCode)));
      final cleared9 = updated9.copyWith(sourceUri: null);
      expect(cleared9.sourceUri, isNull);
      expect(cleared9 != updated9, isTrue);
      expect(cleared9, isNot(equals(updated9)));
    });
    test('names the offending pointer on a bad wire field', () {
      final baseline = ZfaRouteState.fromTrusted(
        location: 'location-alpha-0',
        path: 'path-alpha-1',
        matchedLocation: 'matchedLocation-alpha-2',
        pathParameters: <String, String>{
          'pathParametersKey-alpha-4': 'pathParametersValue-alpha-5',
        },
        queryParameters: <String, String>{
          'queryParametersKey-alpha-5': 'queryParametersValue-alpha-6',
        },
        windowId: 'windowId-alpha-5',
        ingress: ZfaRouteIngress.navigation,
      );
      final validWire = baseline.toWire();
      final bad0Wire = Map<String, Object?>.of(validWire);
      bad0Wire['location'] = Object();
      final bad0 = ZfaRouteState.fromWire(bad0Wire);
      expect(bad0.isOk, isFalse);
      expect(bad0, isA<BoundaryErr<ZfaRouteState>>());
      expect(
        (bad0 as BoundaryErr<ZfaRouteState>).violations.any(
          (FieldViolation v) =>
              v.path == '/location' &&
              v.expected.isNotEmpty &&
              v.actual.isNotEmpty,
        ),
        isTrue,
      );
      expect(() => bad0.getOrThrow(), throwsStateError);
      final bad1Wire = Map<String, Object?>.of(validWire);
      bad1Wire['path'] = Object();
      final bad1 = ZfaRouteState.fromWire(bad1Wire);
      expect(bad1.isOk, isFalse);
      expect(bad1, isA<BoundaryErr<ZfaRouteState>>());
      expect(
        (bad1 as BoundaryErr<ZfaRouteState>).violations.any(
          (FieldViolation v) =>
              v.path == '/path' && v.expected.isNotEmpty && v.actual.isNotEmpty,
        ),
        isTrue,
      );
      expect(() => bad1.getOrThrow(), throwsStateError);
      final bad2Wire = Map<String, Object?>.of(validWire);
      bad2Wire['matchedLocation'] = Object();
      final bad2 = ZfaRouteState.fromWire(bad2Wire);
      expect(bad2.isOk, isFalse);
      expect(bad2, isA<BoundaryErr<ZfaRouteState>>());
      expect(
        (bad2 as BoundaryErr<ZfaRouteState>).violations.any(
          (FieldViolation v) =>
              v.path == '/matchedLocation' &&
              v.expected.isNotEmpty &&
              v.actual.isNotEmpty,
        ),
        isTrue,
      );
      expect(() => bad2.getOrThrow(), throwsStateError);
      final bad3Wire = Map<String, Object?>.of(validWire);
      bad3Wire['pathParameters'] = Object();
      final bad3 = ZfaRouteState.fromWire(bad3Wire);
      expect(bad3.isOk, isFalse);
      expect(bad3, isA<BoundaryErr<ZfaRouteState>>());
      expect(
        (bad3 as BoundaryErr<ZfaRouteState>).violations.any(
          (FieldViolation v) =>
              v.path == '/pathParameters' &&
              v.expected.isNotEmpty &&
              v.actual.isNotEmpty,
        ),
        isTrue,
      );
      expect(() => bad3.getOrThrow(), throwsStateError);
      final bad4Wire = Map<String, Object?>.of(validWire);
      bad4Wire['queryParameters'] = Object();
      final bad4 = ZfaRouteState.fromWire(bad4Wire);
      expect(bad4.isOk, isFalse);
      expect(bad4, isA<BoundaryErr<ZfaRouteState>>());
      expect(
        (bad4 as BoundaryErr<ZfaRouteState>).violations.any(
          (FieldViolation v) =>
              v.path == '/queryParameters' &&
              v.expected.isNotEmpty &&
              v.actual.isNotEmpty,
        ),
        isTrue,
      );
      expect(() => bad4.getOrThrow(), throwsStateError);
      final bad5Wire = Map<String, Object?>.of(validWire);
      bad5Wire['windowId'] = Object();
      final bad5 = ZfaRouteState.fromWire(bad5Wire);
      expect(bad5.isOk, isFalse);
      expect(bad5, isA<BoundaryErr<ZfaRouteState>>());
      expect(
        (bad5 as BoundaryErr<ZfaRouteState>).violations.any(
          (FieldViolation v) =>
              v.path == '/windowId' &&
              v.expected.isNotEmpty &&
              v.actual.isNotEmpty,
        ),
        isTrue,
      );
      expect(() => bad5.getOrThrow(), throwsStateError);
      final bad6Wire = Map<String, Object?>.of(validWire);
      bad6Wire['tabId'] = Object();
      final bad6 = ZfaRouteState.fromWire(bad6Wire);
      expect(bad6.isOk, isFalse);
      expect(bad6, isA<BoundaryErr<ZfaRouteState>>());
      expect(
        (bad6 as BoundaryErr<ZfaRouteState>).violations.any(
          (FieldViolation v) =>
              v.path == '/tabId' &&
              v.expected.isNotEmpty &&
              v.actual.isNotEmpty,
        ),
        isTrue,
      );
      expect(() => bad6.getOrThrow(), throwsStateError);
      final omittedNullable_6Wire = Map<String, Object?>.of(validWire);
      omittedNullable_6Wire.remove('tabId');
      final omittedNullable_6 = ZfaRouteState.fromWire(omittedNullable_6Wire);
      expect(omittedNullable_6.isOk, isTrue);
      expect(omittedNullable_6.valueOrNull?.tabId, isNull);
      final nullNullable_6Wire = Map<String, Object?>.of(validWire);
      nullNullable_6Wire['tabId'] = null;
      final nullNullable_6 = ZfaRouteState.fromWire(nullNullable_6Wire);
      expect(nullNullable_6.isOk, isTrue);
      expect(nullNullable_6.valueOrNull?.tabId, isNull);
      final bad7Wire = Map<String, Object?>.of(validWire);
      bad7Wire['profileId'] = Object();
      final bad7 = ZfaRouteState.fromWire(bad7Wire);
      expect(bad7.isOk, isFalse);
      expect(bad7, isA<BoundaryErr<ZfaRouteState>>());
      expect(
        (bad7 as BoundaryErr<ZfaRouteState>).violations.any(
          (FieldViolation v) =>
              v.path == '/profileId' &&
              v.expected.isNotEmpty &&
              v.actual.isNotEmpty,
        ),
        isTrue,
      );
      expect(() => bad7.getOrThrow(), throwsStateError);
      final omittedNullable_7Wire = Map<String, Object?>.of(validWire);
      omittedNullable_7Wire.remove('profileId');
      final omittedNullable_7 = ZfaRouteState.fromWire(omittedNullable_7Wire);
      expect(omittedNullable_7.isOk, isTrue);
      expect(omittedNullable_7.valueOrNull?.profileId, isNull);
      final nullNullable_7Wire = Map<String, Object?>.of(validWire);
      nullNullable_7Wire['profileId'] = null;
      final nullNullable_7 = ZfaRouteState.fromWire(nullNullable_7Wire);
      expect(nullNullable_7.isOk, isTrue);
      expect(nullNullable_7.valueOrNull?.profileId, isNull);
      final bad8Wire = Map<String, Object?>.of(validWire);
      bad8Wire['ingress'] = Object();
      final bad8 = ZfaRouteState.fromWire(bad8Wire);
      expect(bad8.isOk, isFalse);
      expect(bad8, isA<BoundaryErr<ZfaRouteState>>());
      expect(
        (bad8 as BoundaryErr<ZfaRouteState>).violations.any(
          (FieldViolation v) =>
              v.path == '/ingress' &&
              v.expected.isNotEmpty &&
              v.actual.isNotEmpty,
        ),
        isTrue,
      );
      expect(() => bad8.getOrThrow(), throwsStateError);
      final bad9Wire = Map<String, Object?>.of(validWire);
      bad9Wire['sourceUri'] = Object();
      final bad9 = ZfaRouteState.fromWire(bad9Wire);
      expect(bad9.isOk, isFalse);
      expect(bad9, isA<BoundaryErr<ZfaRouteState>>());
      expect(
        (bad9 as BoundaryErr<ZfaRouteState>).violations.any(
          (FieldViolation v) =>
              v.path == '/sourceUri' &&
              v.expected.isNotEmpty &&
              v.actual.isNotEmpty,
        ),
        isTrue,
      );
      expect(() => bad9.getOrThrow(), throwsStateError);
      final omittedNullable_9Wire = Map<String, Object?>.of(validWire);
      omittedNullable_9Wire.remove('sourceUri');
      final omittedNullable_9 = ZfaRouteState.fromWire(omittedNullable_9Wire);
      expect(omittedNullable_9.isOk, isTrue);
      expect(omittedNullable_9.valueOrNull?.sourceUri, isNull);
      final nullNullable_9Wire = Map<String, Object?>.of(validWire);
      nullNullable_9Wire['sourceUri'] = null;
      final nullNullable_9 = ZfaRouteState.fromWire(nullNullable_9Wire);
      expect(nullNullable_9.isOk, isTrue);
      expect(nullNullable_9.valueOrNull?.sourceUri, isNull);
    });
    test('names the offending entry path inside a map-typed field', () {
      final baseline = ZfaRouteState.fromTrusted(
        location: 'location-alpha-0',
        path: 'path-alpha-1',
        matchedLocation: 'matchedLocation-alpha-2',
        pathParameters: <String, String>{
          'pathParametersKey-alpha-4': 'pathParametersValue-alpha-5',
        },
        queryParameters: <String, String>{
          'queryParametersKey-alpha-5': 'queryParametersValue-alpha-6',
        },
        windowId: 'windowId-alpha-5',
        ingress: ZfaRouteIngress.navigation,
      );
      final validWire = baseline.toWire();
      final badEntry0Wire = Map<String, Object?>.of(validWire);
      badEntry0Wire['pathParameters'] = <String, Object?>{'entry': Object()};
      final badEntry0 = ZfaRouteState.fromWire(badEntry0Wire);
      expect(badEntry0.isOk, isFalse);
      expect(badEntry0, isA<BoundaryErr<ZfaRouteState>>());
      expect(
        (badEntry0 as BoundaryErr<ZfaRouteState>).violations.any(
          (FieldViolation v) =>
              v.path == '/pathParameters/entry' &&
              v.expected.isNotEmpty &&
              v.actual.isNotEmpty,
        ),
        isTrue,
      );
      expect(() => badEntry0.getOrThrow(), throwsStateError);
      final badEntry1Wire = Map<String, Object?>.of(validWire);
      badEntry1Wire['queryParameters'] = <String, Object?>{'entry': Object()};
      final badEntry1 = ZfaRouteState.fromWire(badEntry1Wire);
      expect(badEntry1.isOk, isFalse);
      expect(badEntry1, isA<BoundaryErr<ZfaRouteState>>());
      expect(
        (badEntry1 as BoundaryErr<ZfaRouteState>).violations.any(
          (FieldViolation v) =>
              v.path == '/queryParameters/entry' &&
              v.expected.isNotEmpty &&
              v.actual.isNotEmpty,
        ),
        isTrue,
      );
      expect(() => badEntry1.getOrThrow(), throwsStateError);
    });
    test('describes every field with its own wire key and pointer', () {
      expect(ZfaRouteStateFields.location.name, equals('location'));
      expect(ZfaRouteStateFields.location.jsonKey, equals('location'));
      expect(ZfaRouteStateFields.location.pointer, equals('/location'));
      expect(ZfaRouteStateFields.path.name, equals('path'));
      expect(ZfaRouteStateFields.path.jsonKey, equals('path'));
      expect(ZfaRouteStateFields.path.pointer, equals('/path'));
      expect(
        ZfaRouteStateFields.matchedLocation.name,
        equals('matchedLocation'),
      );
      expect(
        ZfaRouteStateFields.matchedLocation.jsonKey,
        equals('matchedLocation'),
      );
      expect(
        ZfaRouteStateFields.matchedLocation.pointer,
        equals('/matchedLocation'),
      );
      expect(ZfaRouteStateFields.pathParameters.name, equals('pathParameters'));
      expect(
        ZfaRouteStateFields.pathParameters.jsonKey,
        equals('pathParameters'),
      );
      expect(
        ZfaRouteStateFields.pathParameters.pointer,
        equals('/pathParameters'),
      );
      expect(
        ZfaRouteStateFields.queryParameters.name,
        equals('queryParameters'),
      );
      expect(
        ZfaRouteStateFields.queryParameters.jsonKey,
        equals('queryParameters'),
      );
      expect(
        ZfaRouteStateFields.queryParameters.pointer,
        equals('/queryParameters'),
      );
      expect(ZfaRouteStateFields.windowId.name, equals('windowId'));
      expect(ZfaRouteStateFields.windowId.jsonKey, equals('windowId'));
      expect(ZfaRouteStateFields.windowId.pointer, equals('/windowId'));
      expect(ZfaRouteStateFields.tabId.name, equals('tabId'));
      expect(ZfaRouteStateFields.tabId.jsonKey, equals('tabId'));
      expect(ZfaRouteStateFields.tabId.pointer, equals('/tabId'));
      expect(ZfaRouteStateFields.profileId.name, equals('profileId'));
      expect(ZfaRouteStateFields.profileId.jsonKey, equals('profileId'));
      expect(ZfaRouteStateFields.profileId.pointer, equals('/profileId'));
      expect(ZfaRouteStateFields.ingress.name, equals('ingress'));
      expect(ZfaRouteStateFields.ingress.jsonKey, equals('ingress'));
      expect(ZfaRouteStateFields.ingress.pointer, equals('/ingress'));
      expect(ZfaRouteStateFields.sourceUri.name, equals('sourceUri'));
      expect(ZfaRouteStateFields.sourceUri.jsonKey, equals('sourceUri'));
      expect(ZfaRouteStateFields.sourceUri.pointer, equals('/sourceUri'));
      expect(ZfaRouteStateFields.all.length, 10);
      expect(ZfaRouteStateFields.all.first.name, equals('location'));
      expect(
        ZfaRouteStateFields.all.map((f) => f.name).toSet(),
        equals(<String>{
          'location',
          'path',
          'matchedLocation',
          'pathParameters',
          'queryParameters',
          'windowId',
          'tabId',
          'profileId',
          'ingress',
          'sourceUri',
        }),
      );
    });
    test('seeds deterministic, list-agreeing mock fixtures', () {
      final seededOnce = ZfaRouteStateMockData.single(seed: 3);
      expect(seededOnce, equals(ZfaRouteStateMockData.single(seed: 3)));
      final seededList = ZfaRouteStateMockData.list(count: 4);
      expect(seededList.length, 4);
      expect(
        seededList.elementAt(0),
        equals(ZfaRouteStateMockData.single(seed: 0)),
      );
      expect(
        seededList.elementAt(1),
        equals(ZfaRouteStateMockData.single(seed: 1)),
      );
      expect(
        seededList.elementAt(2),
        equals(ZfaRouteStateMockData.single(seed: 2)),
      );
      expect(
        seededList.elementAt(3),
        equals(ZfaRouteStateMockData.single(seed: 3)),
      );
      expect(
        ZfaRouteStateMockData.single(seed: 3),
        isNot(equals(ZfaRouteStateMockData.single(seed: 9))),
      );
    });
  });
}
