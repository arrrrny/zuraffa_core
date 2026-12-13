import 'package:test/test.dart';
import 'package:zuraffa_core/testing.dart';

void main() {
  group('MockScenarioPolicy', () {
    test('defines the canonical mock scenarios in declaration order', () {
      expect(MockScenarioPolicy.values, const <MockScenarioPolicy>[
        MockScenarioPolicy.happyPath,
        MockScenarioPolicy.empty,
        MockScenarioPolicy.failure,
        MockScenarioPolicy.timeout,
        MockScenarioPolicy.cancelled,
      ]);
    });

    test('exposes stable enum names for codegen and scenario switches', () {
      expect(
        MockScenarioPolicy.values.map((v) => v.name).toList(),
        const <String>['happyPath', 'empty', 'failure', 'timeout', 'cancelled'],
      );
    });
  });
}
