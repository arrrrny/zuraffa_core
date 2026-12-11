import 'package:test/test.dart';
import 'package:zuraffa_core/zuraffa_core.dart';

/// The load-bearing proof gate (ZFC-016).
///
/// This is the CI seam that makes [ZfaProofSuite] mean something: it fails the
/// build the day a real kernel flow stops certifying. It also proves the suite
/// is not vacuous — a blinded mutant and an empty flow must both fail closed,
/// and each wire-boundary mutant's original-vs-mutant direction is pinned so a
/// defect that merely "differs" cannot masquerade as a kill.
void main() {
  group('ZfaProofSuite — wire-boundary certification', () {
    test('the wire-boundary flow certifies', () {
      final report = ZfaProofSuite(
        flows: <ZfaProofFlow>[const ZfaWireBoundaryProof().flow()],
      ).certifyAll();

      expect(report.flows, <String>['wire-boundary']);
      expect(report.totalMutants, 10);
      expect(report.emptyFlows, isEmpty);
      expect(report.survivingIds, isEmpty);
      expect(report.certified, isTrue);
    });

    test('totalMutants sums across multiple non-empty flows', () {
      final report = ZfaProofSuite(
        flows: <ZfaProofFlow>[
          const ZfaWireBoundaryProof().flow(),
          ZfaProofFlow('extra', _killedHarness()),
        ],
      ).certifyAll();

      expect(report.flows, <String>['wire-boundary', 'extra']);
      expect(report.totalMutants, 11);
      expect(report.certified, isTrue);
    });

    test('each wire-boundary mutant is killed in the pinned direction', () {
      final mutants = const ZfaWireBoundaryProof().debugMutants;
      expect(mutants.map((m) => m.id), <String>[
        'WB-TYPE',
        'WB-PATH',
        'WB-KIND',
        'WB-NET-STATUS',
        'WB-NET-RETRY-AFTER',
        'WB-NET-REQUEST-URI',
        'WB-RATE-RETRY-AFTER',
        'WB-RATE-SCOPE',
        'WB-AUTH-PROVIDER',
        'WB-AUTH-RENEWAL-HINT',
      ]);

      Map<String, Object?> observed(String id, ZfaMutantVariant variant) =>
          mutants.firstWhere((m) => m.id == id).observe(variant);

      expect(observed('WB-TYPE', ZfaMutantVariant.original), <String, Object?>{
        'ok': true,
        'isRetryable': false,
        'paths': <String>[],
        'actuals': <String>[],
      });
      expect(observed('WB-TYPE', ZfaMutantVariant.mutant), <String, Object?>{
        'ok': false,
        'isRetryable': null,
        'paths': <String>['/message'],
        'actuals': <String>['int ("42")'],
      });

      expect(observed('WB-PATH', ZfaMutantVariant.original), <String, Object?>{
        'ok': false,
        'isRetryable': null,
        'paths': <String>['/message'],
        'actuals': <String>['int ("42")'],
      });
      expect(observed('WB-PATH', ZfaMutantVariant.mutant), <String, Object?>{
        'ok': false,
        'isRetryable': null,
        'paths': <String>[],
        'actuals': <String>['int ("42")'],
      });

      expect(observed('WB-KIND', ZfaMutantVariant.original), <String, Object?>{
        'ok': false,
        'isRetryable': null,
        'paths': <String>['/kind'],
        'actuals': <String>['String ("nope")'],
      });
      expect(observed('WB-KIND', ZfaMutantVariant.mutant), <String, Object?>{
        'ok': true,
        'isRetryable': false,
        'paths': <String>[],
        'actuals': <String>[],
      });

      final fieldMutants = <String, Object?>{
        'WB-NET-STATUS': 503,
        'WB-NET-RETRY-AFTER': const Duration(seconds: 12),
        'WB-NET-REQUEST-URI': Uri.parse('https://api.example.test/items'),
        'WB-RATE-RETRY-AFTER': const Duration(seconds: 30),
        'WB-RATE-SCOPE': 'api.github.com',
        'WB-AUTH-PROVIDER': 'github',
        'WB-AUTH-RENEWAL-HINT': 'gh auth login',
      };
      for (final entry in fieldMutants.entries) {
        expect(
          observed(entry.key, ZfaMutantVariant.original),
          <String, Object?>{'ok': true, 'field': entry.value},
          reason: entry.key,
        );
        expect(observed(entry.key, ZfaMutantVariant.mutant), <String, Object?>{
          'ok': true,
          'field': null,
        }, reason: entry.key);
      }
    });
  });

  group('ZfaProofSuite — fails closed', () {
    test('a blinded mutant is reported as a survivor', () {
      final report = ZfaProofSuite(
        flows: <ZfaProofFlow>[ZfaProofFlow('blind', _blindHarness())],
      ).certifyAll();

      expect(report.certified, isFalse);
      expect(report.survivingIds, <String>['blind:MT-BLIND']);
      expect(report.emptyFlows, isEmpty);
    });

    test('an empty flow is named and fails closed', () {
      final report = ZfaProofSuite(
        flows: <ZfaProofFlow>[
          ZfaProofFlow(
            'empty',
            ZfaProofHarness(mutants: const <ZfaSeededMutant>[]),
          ),
        ],
      ).certifyAll();

      expect(report.certified, isFalse);
      expect(report.emptyFlows, <String>['empty']);
      expect(report.totalMutants, 0);
    });

    test('an empty suite is a vacuous non-certification', () {
      final report = ZfaProofSuite(flows: const <ZfaProofFlow>[]).certifyAll();

      expect(report.totalMutants, 0);
      expect(report.emptyFlows, isEmpty);
      expect(report.survivingIds, isEmpty);
      expect(report.certified, isFalse);
    });

    test('a blank flow name is refused with a diagnosable error', () {
      expect(
        () => ZfaProofSuite(
          flows: <ZfaProofFlow>[
            ZfaProofFlow(
              '  ',
              ZfaProofHarness(mutants: const <ZfaSeededMutant>[]),
            ),
          ],
        ),
        throwsA(
          isA<ArgumentError>()
              .having((e) => e.message, 'message', 'blank flow name')
              .having((e) => e.name, 'name', 'flows'),
        ),
      );
    });

    test('a duplicated flow name is refused with a diagnosable error', () {
      final flow = ZfaWireBoundaryProof().flow();
      expect(
        () => ZfaProofSuite(flows: <ZfaProofFlow>[flow, flow]),
        throwsA(
          isA<ArgumentError>()
              .having((e) => e.message, 'message', 'duplicate flow name')
              .having((e) => e.name, 'name', 'flows')
              .having((e) => e.invalidValue, 'invalidValue', 'wire-boundary'),
        ),
      );
    });
  });
}

/// A harness whose single mutant ignores the variant, so no probe can kill it.
ZfaProofHarness _blindHarness() =>
    ZfaProofHarness(mutants: const <ZfaSeededMutant>[_BlindMutant()]);

/// A harness whose single mutant the probe distinguishes (killed).
ZfaProofHarness _killedHarness() =>
    ZfaProofHarness(mutants: const <ZfaSeededMutant>[_KilledMutant()]);

final class _KilledMutant implements ZfaSeededMutant {
  const _KilledMutant();

  @override
  String get id => 'MT-KILLED';

  @override
  String get description => 'doubles the input when faulty';

  @override
  Map<String, Object?> observe(ZfaMutantVariant variant) => <String, Object?>{
    'value': variant == ZfaMutantVariant.mutant ? 2 : 1,
  };
}

final class _BlindMutant implements ZfaSeededMutant {
  const _BlindMutant();

  @override
  String get id => 'MT-BLIND';

  @override
  String get description => 'not exercised by any probe';

  @override
  Map<String, Object?> observe(ZfaMutantVariant variant) =>
      const <String, Object?>{'value': 1};
}
