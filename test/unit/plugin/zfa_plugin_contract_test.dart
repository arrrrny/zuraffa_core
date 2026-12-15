import 'package:test/test.dart';
import 'package:zuraffa_core/zuraffa_core.dart';

void main() {
  group('ZfaPluginContract', () {
    test('the archetype declares the pinned defaults it generates from', () {
      // The `$` spec is what `zorphy build` emits the concrete class from, so
      // its defaults are the source of truth the generated sibling copies.
      const archetype = $ZfaPluginContract();
      expect(archetype.protocol, 'json-rpc');
      expect(archetype.capabilities, <String>['json-rpc', 'stdio']);
    });

    test('pins pluginApiVersion to 1', () {
      expect(kZfaPluginApiVersion, 1);
    });

    test(
      'describes the JSON GeneratedFileSpec protocol over stdio JSON-RPC',
      () {
        const contract = ZfaPluginContract();
        expect(kZfaPluginApiVersion, 1);
        expect(contract.protocol, 'json-rpc');
        expect(contract.transport, 'stdio');
        expect(contract.configKey, 'zfa.yaml');
        expect(contract.generatedFileSpecType, 'GeneratedFileSpec');
        expect(contract.capabilities, <String>['json-rpc', 'stdio']);
      },
    );

    test('value equality and hashCode reflect the pinned descriptor', () {
      const a = ZfaPluginContract();
      const b = ZfaPluginContract();
      expect(a == b, isTrue, reason: 'distinct instances are value-equal');
      expect(a, b);
      expect(a.hashCode, b.hashCode);
      expect(a == Object(), isFalse, reason: 'a non-contract is unequal');
      // A non-canonical instance forces the `other is ZfaPluginContract` branch
      // of `==` (const instances are identical, so they never reach it).
      final nonCanonical = ZfaPluginContract();
      expect(a == nonCanonical, isTrue);
    });

    test('toWire emits a JSON map pinned to the contract version', () {
      const contract = ZfaPluginContract();
      final wire = contract.toWire();
      expect(wire['pluginApiVersion'], 1);
      expect(wire['protocol'], 'json-rpc');
      expect(wire['transport'], 'stdio');
      expect(wire['configKey'], 'zfa.yaml');
      expect(wire['generatedFileSpecType'], 'GeneratedFileSpec');
      expect(wire['capabilities'], isNotEmpty);
    });

    test('toString renders the pinned contract fields', () {
      const contract = ZfaPluginContract();
      expect(
        contract.toString(),
        contains('ZfaPluginContract(pluginApiVersion: 1'),
      );
      expect(contract.toString(), contains('protocol: json-rpc'));
      expect(
        contract.toString(),
        contains('generatedFileSpecType: GeneratedFileSpec'),
      );
    });

    test('fromWire round-trips a contract map', () {
      const contract = ZfaPluginContract();
      final decoded = ZfaPluginContract.fromWire(contract.toWire());
      expect(decoded.isOk, isTrue);
      expect(decoded.getOrThrow(), contract);
    });

    test('tryDecodePluginContract round-trips a contract wire form', () {
      const contract = ZfaPluginContract();
      expect(tryDecodePluginContract(contract.toWire()), contract);
    });

    test('tryDecodePluginContract returns the canonical pinned descriptor', () {
      // The version identifies the ABI completely: a payload that passes the
      // boundary codec is canonicalized to the pinned fields, exactly as the
      // old `fromWire` did, instead of trusting the values it carried.
      final result = tryDecodePluginContract(<String, Object?>{
        'pluginApiVersion': kZfaPluginApiVersion,
        'protocol': 'http',
      });
      expect(result, const ZfaPluginContract());
      expect(result?.protocol, 'json-rpc');
    });

    test('tryDecodePluginContract rejects a mismatched pluginApiVersion', () {
      final result = tryDecodePluginContract(<String, Object?>{
        'pluginApiVersion': 2,
        'protocol': 'json-rpc',
        'transport': 'stdio',
        'configKey': 'zfa.yaml',
        'generatedFileSpecType': 'GeneratedFileSpec',
        'capabilities': <Object?>['json-rpc'],
      });
      expect(result, isNull);
    });

    test('tryDecodePluginContract rejects a malformed (non-map) payload', () {
      expect(tryDecodePluginContract(null), isNull);
      expect(tryDecodePluginContract('nope'), isNull);
    });

    test('tryDecodePluginContract rejects a boundary violation', () {
      final result = tryDecodePluginContract(<String, Object?>{
        'pluginApiVersion': kZfaPluginApiVersion,
        'capabilities': 'not-a-list',
      });
      expect(result, isNull);
    });
  });
}
