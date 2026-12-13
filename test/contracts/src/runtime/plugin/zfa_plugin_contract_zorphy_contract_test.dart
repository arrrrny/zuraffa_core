// GENERATED CONTRACT TEST - DO NOT MODIFY BY HAND.
// Kills ==, !=, hashCode, copyWith, toWire/fromWire BoundaryErr and resolvePath mutants in the generated part.

import 'package:test/test.dart';
import 'package:zorphy_annotation/zorphy_annotation.dart';
import 'package:zuraffa_core/src/runtime/plugin/zfa_plugin_contract.dart';

void main() {
  group('ZfaPluginContract generated contract', () {
    test('round-trips, compares structurally, and renders every field', () {
      final baseline = ZfaPluginContract.fromTrusted(
        pluginApiVersion: 100,
        protocol: 'protocol-alpha-1',
        transport: 'transport-alpha-2',
        configKey: 'configKey-alpha-3',
        generatedFileSpecType: 'generatedFileSpecType-alpha-4',
        capabilities: <String>['capabilitiesItem-alpha-6'],
      );
      final clone = ZfaPluginContract.fromTrusted(
        pluginApiVersion: 100,
        protocol: 'protocol-alpha-1',
        transport: 'transport-alpha-2',
        configKey: 'configKey-alpha-3',
        generatedFileSpecType: 'generatedFileSpecType-alpha-4',
        capabilities: <String>['capabilitiesItem-alpha-6'],
      );
      expect(baseline, equals(clone));
      expect(clone, equals(baseline));
      expect(baseline.hashCode, equals(clone.hashCode));
      expect(baseline, isNot(equals(Object())));
      expect(baseline.copyWith(), equals(baseline));
      final wire = baseline.toWire();
      final decoded = ZfaPluginContract.fromWire(Map<String, Object?>.of(wire));
      expect(decoded.isOk, isTrue);
      expect(decoded.valueOrNull, equals(baseline));
      expect(decoded.getOrThrow().hashCode, equals(baseline.hashCode));
      final trusted = ZfaPluginContract.fromTrusted(
        pluginApiVersion: 100,
        protocol: 'protocol-alpha-0',
        transport: 'transport-alpha-0',
        configKey: 'configKey-alpha-0',
        generatedFileSpecType: 'generatedFileSpecType-alpha-0',
        capabilities: <String>['capabilitiesItem-alpha-1'],
      );
      expect(trusted, isA<ZfaPluginContract>());
      final rendered = baseline.toString();
      expect(rendered, contains('ZfaPluginContract'));
      expect(rendered, contains('pluginApiVersion'));
      expect(rendered, contains('protocol'));
      expect(rendered, contains('transport'));
      expect(rendered, contains('configKey'));
      expect(rendered, contains('generatedFileSpecType'));
      expect(rendered, contains('capabilities'));
    });
    test('resolves every declared JSON pointer', () {
      final lensPluginApiVersion = ZfaPluginContract.resolvePath(
        '/pluginApiVersion',
      );
      expect(lensPluginApiVersion, isNotNull);
      expect(lensPluginApiVersion!.path, equals('/pluginApiVersion'));
      final lensProtocol = ZfaPluginContract.resolvePath('/protocol');
      expect(lensProtocol, isNotNull);
      expect(lensProtocol!.path, equals('/protocol'));
      final lensTransport = ZfaPluginContract.resolvePath('/transport');
      expect(lensTransport, isNotNull);
      expect(lensTransport!.path, equals('/transport'));
      final lensConfigKey = ZfaPluginContract.resolvePath('/configKey');
      expect(lensConfigKey, isNotNull);
      expect(lensConfigKey!.path, equals('/configKey'));
      final lensGeneratedFileSpecType = ZfaPluginContract.resolvePath(
        '/generatedFileSpecType',
      );
      expect(lensGeneratedFileSpecType, isNotNull);
      expect(lensGeneratedFileSpecType!.path, equals('/generatedFileSpecType'));
      final lensCapabilities = ZfaPluginContract.resolvePath('/capabilities');
      expect(lensCapabilities, isNotNull);
      expect(lensCapabilities!.path, equals('/capabilities'));
    });
    test('isolates every field in ==, hashCode and copyWith', () {
      final baseline = ZfaPluginContract.fromTrusted(
        pluginApiVersion: 100,
        protocol: 'protocol-alpha-1',
        transport: 'transport-alpha-2',
        configKey: 'configKey-alpha-3',
        generatedFileSpecType: 'generatedFileSpecType-alpha-4',
        capabilities: <String>['capabilitiesItem-alpha-6'],
      );
      final updated0 = baseline.copyWith(pluginApiVersion: 200);
      expect(updated0.pluginApiVersion, equals(200));
      expect(updated0, isNot(equals(baseline)));
      expect(baseline, isNot(equals(updated0)));
      expect(updated0 != baseline, isTrue);
      expect(baseline != updated0, isTrue);
      expect(updated0.hashCode, isNot(equals(baseline.hashCode)));
      final updated1 = baseline.copyWith(protocol: 'protocol-beta-2');
      expect(updated1.protocol, equals('protocol-beta-2'));
      expect(updated1, isNot(equals(baseline)));
      expect(baseline, isNot(equals(updated1)));
      expect(updated1 != baseline, isTrue);
      expect(baseline != updated1, isTrue);
      expect(updated1.hashCode, isNot(equals(baseline.hashCode)));
      final updated2 = baseline.copyWith(transport: 'transport-beta-3');
      expect(updated2.transport, equals('transport-beta-3'));
      expect(updated2, isNot(equals(baseline)));
      expect(baseline, isNot(equals(updated2)));
      expect(updated2 != baseline, isTrue);
      expect(baseline != updated2, isTrue);
      expect(updated2.hashCode, isNot(equals(baseline.hashCode)));
      final updated3 = baseline.copyWith(configKey: 'configKey-beta-4');
      expect(updated3.configKey, equals('configKey-beta-4'));
      expect(updated3, isNot(equals(baseline)));
      expect(baseline, isNot(equals(updated3)));
      expect(updated3 != baseline, isTrue);
      expect(baseline != updated3, isTrue);
      expect(updated3.hashCode, isNot(equals(baseline.hashCode)));
      final updated4 = baseline.copyWith(
        generatedFileSpecType: 'generatedFileSpecType-beta-5',
      );
      expect(
        updated4.generatedFileSpecType,
        equals('generatedFileSpecType-beta-5'),
      );
      expect(updated4, isNot(equals(baseline)));
      expect(baseline, isNot(equals(updated4)));
      expect(updated4 != baseline, isTrue);
      expect(baseline != updated4, isTrue);
      expect(updated4.hashCode, isNot(equals(baseline.hashCode)));
      final updated5 = baseline.copyWith(
        capabilities: <String>[
          'capabilitiesItem-alpha-6',
          'capabilitiesItem-beta-7',
        ],
      );
      expect(
        updated5.capabilities,
        equals(<String>['capabilitiesItem-alpha-6', 'capabilitiesItem-beta-7']),
      );
      expect(updated5, isNot(equals(baseline)));
      expect(baseline, isNot(equals(updated5)));
      expect(updated5 != baseline, isTrue);
      expect(baseline != updated5, isTrue);
      expect(updated5.hashCode, isNot(equals(baseline.hashCode)));
    });
    test('names the offending pointer on a bad wire field', () {
      final baseline = ZfaPluginContract.fromTrusted(
        pluginApiVersion: 100,
        protocol: 'protocol-alpha-1',
        transport: 'transport-alpha-2',
        configKey: 'configKey-alpha-3',
        generatedFileSpecType: 'generatedFileSpecType-alpha-4',
        capabilities: <String>['capabilitiesItem-alpha-6'],
      );
      final validWire = baseline.toWire();
      final bad0Wire = Map<String, Object?>.of(validWire);
      bad0Wire['pluginApiVersion'] = Object();
      final bad0 = ZfaPluginContract.fromWire(bad0Wire);
      expect(bad0.isOk, isFalse);
      expect(bad0, isA<BoundaryErr<ZfaPluginContract>>());
      expect(
        (bad0 as BoundaryErr<ZfaPluginContract>).violations.any(
          (FieldViolation v) =>
              v.path == '/pluginApiVersion' &&
              v.expected.isNotEmpty &&
              v.actual.isNotEmpty,
        ),
        isTrue,
      );
      expect(() => bad0.getOrThrow(), throwsStateError);
      final bad1Wire = Map<String, Object?>.of(validWire);
      bad1Wire['protocol'] = Object();
      final bad1 = ZfaPluginContract.fromWire(bad1Wire);
      expect(bad1.isOk, isFalse);
      expect(bad1, isA<BoundaryErr<ZfaPluginContract>>());
      expect(
        (bad1 as BoundaryErr<ZfaPluginContract>).violations.any(
          (FieldViolation v) =>
              v.path == '/protocol' &&
              v.expected.isNotEmpty &&
              v.actual.isNotEmpty,
        ),
        isTrue,
      );
      expect(() => bad1.getOrThrow(), throwsStateError);
      final bad2Wire = Map<String, Object?>.of(validWire);
      bad2Wire['transport'] = Object();
      final bad2 = ZfaPluginContract.fromWire(bad2Wire);
      expect(bad2.isOk, isFalse);
      expect(bad2, isA<BoundaryErr<ZfaPluginContract>>());
      expect(
        (bad2 as BoundaryErr<ZfaPluginContract>).violations.any(
          (FieldViolation v) =>
              v.path == '/transport' &&
              v.expected.isNotEmpty &&
              v.actual.isNotEmpty,
        ),
        isTrue,
      );
      expect(() => bad2.getOrThrow(), throwsStateError);
      final bad3Wire = Map<String, Object?>.of(validWire);
      bad3Wire['configKey'] = Object();
      final bad3 = ZfaPluginContract.fromWire(bad3Wire);
      expect(bad3.isOk, isFalse);
      expect(bad3, isA<BoundaryErr<ZfaPluginContract>>());
      expect(
        (bad3 as BoundaryErr<ZfaPluginContract>).violations.any(
          (FieldViolation v) =>
              v.path == '/configKey' &&
              v.expected.isNotEmpty &&
              v.actual.isNotEmpty,
        ),
        isTrue,
      );
      expect(() => bad3.getOrThrow(), throwsStateError);
      final bad4Wire = Map<String, Object?>.of(validWire);
      bad4Wire['generatedFileSpecType'] = Object();
      final bad4 = ZfaPluginContract.fromWire(bad4Wire);
      expect(bad4.isOk, isFalse);
      expect(bad4, isA<BoundaryErr<ZfaPluginContract>>());
      expect(
        (bad4 as BoundaryErr<ZfaPluginContract>).violations.any(
          (FieldViolation v) =>
              v.path == '/generatedFileSpecType' &&
              v.expected.isNotEmpty &&
              v.actual.isNotEmpty,
        ),
        isTrue,
      );
      expect(() => bad4.getOrThrow(), throwsStateError);
      final bad5Wire = Map<String, Object?>.of(validWire);
      bad5Wire['capabilities'] = Object();
      final bad5 = ZfaPluginContract.fromWire(bad5Wire);
      expect(bad5.isOk, isFalse);
      expect(bad5, isA<BoundaryErr<ZfaPluginContract>>());
      expect(
        (bad5 as BoundaryErr<ZfaPluginContract>).violations.any(
          (FieldViolation v) =>
              v.path == '/capabilities' &&
              v.expected.isNotEmpty &&
              v.actual.isNotEmpty,
        ),
        isTrue,
      );
      expect(() => bad5.getOrThrow(), throwsStateError);
    });
    test('describes every field with its own wire key and pointer', () {
      expect(
        ZfaPluginContractFields.pluginApiVersion.name,
        equals('pluginApiVersion'),
      );
      expect(
        ZfaPluginContractFields.pluginApiVersion.jsonKey,
        equals('pluginApiVersion'),
      );
      expect(
        ZfaPluginContractFields.pluginApiVersion.pointer,
        equals('/pluginApiVersion'),
      );
      expect(ZfaPluginContractFields.protocol.name, equals('protocol'));
      expect(ZfaPluginContractFields.protocol.jsonKey, equals('protocol'));
      expect(ZfaPluginContractFields.protocol.pointer, equals('/protocol'));
      expect(ZfaPluginContractFields.transport.name, equals('transport'));
      expect(ZfaPluginContractFields.transport.jsonKey, equals('transport'));
      expect(ZfaPluginContractFields.transport.pointer, equals('/transport'));
      expect(ZfaPluginContractFields.configKey.name, equals('configKey'));
      expect(ZfaPluginContractFields.configKey.jsonKey, equals('configKey'));
      expect(ZfaPluginContractFields.configKey.pointer, equals('/configKey'));
      expect(
        ZfaPluginContractFields.generatedFileSpecType.name,
        equals('generatedFileSpecType'),
      );
      expect(
        ZfaPluginContractFields.generatedFileSpecType.jsonKey,
        equals('generatedFileSpecType'),
      );
      expect(
        ZfaPluginContractFields.generatedFileSpecType.pointer,
        equals('/generatedFileSpecType'),
      );
      expect(ZfaPluginContractFields.capabilities.name, equals('capabilities'));
      expect(
        ZfaPluginContractFields.capabilities.jsonKey,
        equals('capabilities'),
      );
      expect(
        ZfaPluginContractFields.capabilities.pointer,
        equals('/capabilities'),
      );
      expect(ZfaPluginContractFields.all.length, 6);
      expect(
        ZfaPluginContractFields.all.first.name,
        equals('pluginApiVersion'),
      );
      expect(
        ZfaPluginContractFields.all.map((f) => f.name).toSet(),
        equals(<String>{
          'pluginApiVersion',
          'protocol',
          'transport',
          'configKey',
          'generatedFileSpecType',
          'capabilities',
        }),
      );
    });
    test('seeds deterministic, list-agreeing mock fixtures', () {
      final seededOnce = ZfaPluginContractMockData.single(seed: 3);
      expect(seededOnce, equals(ZfaPluginContractMockData.single(seed: 3)));
      final seededList = ZfaPluginContractMockData.list(count: 4);
      expect(seededList.length, 4);
      expect(
        seededList.elementAt(0),
        equals(ZfaPluginContractMockData.single(seed: 0)),
      );
      expect(
        seededList.elementAt(1),
        equals(ZfaPluginContractMockData.single(seed: 1)),
      );
      expect(
        seededList.elementAt(2),
        equals(ZfaPluginContractMockData.single(seed: 2)),
      );
      expect(
        seededList.elementAt(3),
        equals(ZfaPluginContractMockData.single(seed: 3)),
      );
      expect(
        ZfaPluginContractMockData.single(seed: 3),
        isNot(equals(ZfaPluginContractMockData.single(seed: 9))),
      );
    });
  });
}
