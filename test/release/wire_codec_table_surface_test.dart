import 'package:test/test.dart';
import 'package:zuraffa_core/zuraffa_core.dart';

void main() {
  test(
    'generated wire codec tables round-trip their public union surfaces',
    () {
      final failure = NetworkFailure.fromTrusted(
        message: 'network',
        isRetryable: true,
      );
      expect(AppFailureWireCodecs.table.typeNameOf(failure), 'network_failure');
      final failureWire = AppFailureWireCodecs.table.encodeWire(failure);
      expect(failureWire, failure.toWire());
      expect(
        AppFailureWireCodecs.table.decodeWire('network_failure', failureWire!),
        failure,
      );
      expect(
        AppFailureWireCodecs.table.decodeWire('missing', failureWire),
        isNull,
      );

      final policy = CacheFirstPolicy.fromTrusted();
      expect(
        CachePolicyWireCodecs.table.typeNameOf(policy),
        'cache_first_policy',
      );
      final policyWire = CachePolicyWireCodecs.table.encodeWire(policy);
      expect(policyWire, policy.toWire());
      expect(
        CachePolicyWireCodecs.table.decodeWire(
          'cache_first_policy',
          policyWire!,
        ),
        policy,
      );

      final persistence = InMemoryPersistenceDescriptor.fromTrusted();
      expect(
        ZfaPersistenceDescriptorWireCodecs.table.typeNameOf(persistence),
        'in_memory_persistence_descriptor',
      );
      final persistenceWire = ZfaPersistenceDescriptorWireCodecs.table
          .encodeWire(persistence);
      expect(persistenceWire, persistence.toWire());
      expect(
        ZfaPersistenceDescriptorWireCodecs.table.decodeWire(
          'in_memory_persistence_descriptor',
          persistenceWire!,
        ),
        persistence,
      );

      final singleton = EagerSingletonPolicy.fromTrusted();
      expect(
        ZfaSingletonPolicyWireCodecs.table.typeNameOf(singleton),
        'eager_singleton_policy',
      );
      final singletonWire = ZfaSingletonPolicyWireCodecs.table.encodeWire(
        singleton,
      );
      expect(singletonWire, singleton.toWire());
      expect(
        ZfaSingletonPolicyWireCodecs.table.decodeWire(
          'eager_singleton_policy',
          singletonWire!,
        ),
        singleton,
      );

      final recovery = RecoverOnStartupPolicy.fromTrusted();
      expect(
        ZfaRecoveryPolicyWireCodecs.table.typeNameOf(recovery),
        'recover_on_startup_policy',
      );
      final recoveryWire = ZfaRecoveryPolicyWireCodecs.table.encodeWire(
        recovery,
      );
      expect(recoveryWire, recovery.toWire());
      expect(
        ZfaRecoveryPolicyWireCodecs.table.decodeWire(
          'recover_on_startup_policy',
          recoveryWire!,
        ),
        recovery,
      );
    },
  );
}
