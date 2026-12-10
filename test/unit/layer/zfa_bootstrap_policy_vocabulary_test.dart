import 'package:test/test.dart';
import 'package:zuraffa_core/zuraffa_core.dart';

/// ZFC-D1 (#154) — the bootstrap descriptor vocabulary.
///
/// The composition root is the most important service in a generated host, so
/// its two behavioural decisions are policy types, not `bool` flags: an
/// exhaustive `switch` over a sealed union is the only way a new policy can be
/// added without every consumer revisiting its decision.
///
/// Every expectation here is a value a consumer (the `zuraffa_codegen`
/// bootstrap emitter) can depend on: the variant names, the wire kinds a peer
/// host decodes, and the value the generated layer folds.
void main() {
  group('\$ZfaSingletonPolicy', () {
    test('is a sealed union of exactly eager and lazy', () {
      final policies = <ZfaSingletonPolicy>[
        ZfaSingletonPolicy.eager(),
        ZfaSingletonPolicy.lazy(),
      ];
      expect(policies.map((p) => p.runtimeType).toSet(), <Type>{
        EagerSingletonPolicy,
        LazySingletonPolicy,
      });
      expect(ZfaSingletonPolicy.eager(), isA<ZfaSingletonPolicy>());
      expect(ZfaSingletonPolicy.lazy(), isA<ZfaSingletonPolicy>());
    });

    test('an exhaustive switch needs no default arm', () {
      // No `default:` — the union is sealed, so the analyzer itself proves the
      // set is closed. A third policy breaks this function at compile time.
      String describe(ZfaSingletonPolicy policy) => switch (policy) {
        EagerSingletonPolicy() => 'up-front',
        LazySingletonPolicy() => 'first-resolve',
      };
      expect(describe(ZfaSingletonPolicy.eager()), 'up-front');
      expect(describe(ZfaSingletonPolicy.lazy()), 'first-resolve');
    });

    test('each variant round-trips its wire kind', () {
      final eager = ZfaSingletonPolicy.eager();
      expect(eager.toWire(), <String, Object?>{
        'kind': 'eager_singleton_policy',
      });
      final eagerBack = ZfaSingletonPolicy.fromWire(eager.toWire());
      expect(eagerBack.isOk, isTrue);
      expect(eagerBack.fold((v) => v, (f) => fail('$f')), eager);

      final lazy = ZfaSingletonPolicy.lazy();
      expect(lazy.toWire(), <String, Object?>{'kind': 'lazy_singleton_policy'});
      final lazyBack = ZfaSingletonPolicy.fromWire(lazy.toWire());
      expect(lazyBack.fold((v) => v, (f) => fail('$f')), lazy);
    });

    test('two policies of the same variant are value-equal', () {
      expect(ZfaSingletonPolicy.eager(), ZfaSingletonPolicy.eager());
      expect(
        ZfaSingletonPolicy.eager().hashCode,
        ZfaSingletonPolicy.eager().hashCode,
      );
      expect(ZfaSingletonPolicy.eager(), isNot(ZfaSingletonPolicy.lazy()));
    });
  });

  group('\$ZfaRecoveryPolicy', () {
    test('is a sealed union of exactly recoverOnStartup and deferRecovery', () {
      final policies = <ZfaRecoveryPolicy>[
        ZfaRecoveryPolicy.recoverOnStartup(),
        ZfaRecoveryPolicy.deferRecovery(),
      ];
      expect(policies.map((p) => p.runtimeType).toSet(), <Type>{
        RecoverOnStartupPolicy,
        DeferRecoveryPolicy,
      });
    });

    test('an exhaustive switch needs no default arm', () {
      String describe(ZfaRecoveryPolicy policy) => switch (policy) {
        RecoverOnStartupPolicy() => 'at-bootstrap',
        DeferRecoveryPolicy() => 'caller-driven',
      };
      expect(describe(ZfaRecoveryPolicy.recoverOnStartup()), 'at-bootstrap');
      expect(describe(ZfaRecoveryPolicy.deferRecovery()), 'caller-driven');
    });

    test('each variant round-trips its wire kind', () {
      final recover = ZfaRecoveryPolicy.recoverOnStartup();
      expect(recover.toWire(), <String, Object?>{
        'kind': 'recover_on_startup_policy',
      });
      expect(
        ZfaRecoveryPolicy.fromWire(recover.toWire())
            .fold((v) => v, (f) => fail('$f')),
        recover,
      );
      final defer = ZfaRecoveryPolicy.deferRecovery();
      expect(defer.toWire(), <String, Object?>{
        'kind': 'defer_recovery_policy',
      });
      expect(
        ZfaRecoveryPolicy.fromWire(defer.toWire()).fold((v) => v, (f) => f),
        defer,
      );
    });
  });

  group('ZfaDiBootstrapDescriptor carries the policies, not flags', () {
    test('value equality covers both policy fields', () {
      final a = ZfaDiBootstrapDescriptor.fromTrusted(
        entrypoint: 'bootstrap',
        singletonPolicy: ZfaSingletonPolicy.eager(),
        recoveryPolicy: ZfaRecoveryPolicy.recoverOnStartup(),
      );
      final b = ZfaDiBootstrapDescriptor.fromTrusted(
        entrypoint: 'bootstrap',
        singletonPolicy: ZfaSingletonPolicy.eager(),
        recoveryPolicy: ZfaRecoveryPolicy.recoverOnStartup(),
      );
      final otherSingleton = ZfaDiBootstrapDescriptor.fromTrusted(
        entrypoint: 'bootstrap',
        singletonPolicy: ZfaSingletonPolicy.lazy(),
        recoveryPolicy: ZfaRecoveryPolicy.recoverOnStartup(),
      );
      final otherRecovery = ZfaDiBootstrapDescriptor.fromTrusted(
        entrypoint: 'bootstrap',
        singletonPolicy: ZfaSingletonPolicy.eager(),
        recoveryPolicy: ZfaRecoveryPolicy.deferRecovery(),
      );
      expect(a, b);
      expect(a.hashCode, b.hashCode);
      expect(a, isNot(otherSingleton));
      expect(a, isNot(otherRecovery));
    });

    test('a peer host decodes the policies from the wire', () {
      final descriptor = ZfaDiBootstrapDescriptor.fromTrusted(
        entrypoint: 'bootstrap',
        singletonPolicy: ZfaSingletonPolicy.lazy(),
        recoveryPolicy: ZfaRecoveryPolicy.deferRecovery(),
      );
      final decoded = ZfaDiBootstrapDescriptor.fromWire(descriptor.toWire());
      expect(decoded.fold((v) => v, (f) => fail('$f')), descriptor);
      expect(
        decoded.fold((v) => v, (f) => fail('$f')).singletonPolicy,
        isA<LazySingletonPolicy>(),
      );
    });
  });

  group('\$ZfaTaskRecoveryOutcome', () {
    test('a recovered task reports ok as a null failure wire', () {
      final outcome = ZfaTaskRecoveryOutcome.fromTrusted(
        taskId: 'order@1#{}',
        taskName: 'order',
        durationMillis: 12,
      );
      expect(outcome.taskId, 'order@1#{}');
      expect(outcome.taskName, 'order');
      expect(outcome.durationMillis, 12);
      expect(outcome.failureWire, isNull);
      // A null field is ABSENT from the wire, not written as `null`: the
      // decoder treats absent and null identically, so an `ok` row costs no
      // bytes on the boundary.
      expect(outcome.toWire(), <String, Object?>{
        'taskId': 'order@1#{}',
        'taskName': 'order',
        'durationMillis': 12,
      });
    });

    test('a failed task carries the typed failure as a wire map', () {
      final failureWire = AppFailure.storage(message: 'disk').toWire();
      final outcome = ZfaTaskRecoveryOutcome.fromTrusted(
        taskId: 'order@1#{}',
        taskName: 'order',
        durationMillis: 3,
        failureWire: failureWire,
      );
      expect(outcome.failureWire, failureWire);
      expect(outcome.toWire()['failureWire'], failureWire);
      final decoded = ZfaTaskRecoveryOutcome.fromWire(outcome.toWire());
      expect(decoded.fold((v) => v, (f) => fail('$f')), outcome);
    });

    test('two outcomes are value-equal only when every field matches', () {
      final a = ZfaTaskRecoveryOutcome.fromTrusted(
        taskId: 't',
        taskName: 'n',
        durationMillis: 1,
      );
      final b = ZfaTaskRecoveryOutcome.fromTrusted(
        taskId: 't',
        taskName: 'n',
        durationMillis: 1,
      );
      final slower = ZfaTaskRecoveryOutcome.fromTrusted(
        taskId: 't',
        taskName: 'n',
        durationMillis: 2,
      );
      expect(a, b);
      expect(a.hashCode, b.hashCode);
      expect(a, isNot(slower));
    });
  });
}
