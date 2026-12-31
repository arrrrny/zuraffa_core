import 'package:test/test.dart';
import 'package:zuraffa_core/durable.dart';
import 'package:zuraffa_core/runtime.dart';
import 'package:zuraffa_core/testing.dart';

ZfaBackgroundSchedule _schedule(
  String id, {
  Duration initialDelay = const Duration(seconds: 30),
}) => ZfaBackgroundSchedule(
  id: id,
  taskName: 'sync-outbox',
  interval: const Duration(minutes: 15),
  initialDelay: initialDelay,
  requiresNetwork: true,
  backoffPolicy: ZfaBackgroundBackoffPolicy.exponential,
);

void main() {
  group('negative initialDelay', () {
    test('schedulePeriodic rejects a negative initialDelay with PolicyDeniedFailure', () async {
      final scheduler = InMemoryBackgroundScheduler();
      final result = await scheduler.schedulePeriodic(
        _schedule('neg-periodic', initialDelay: const Duration(seconds: -1)),
        ZfaContext.root(),
      );
      expect(result.isErr, isTrue);
      expect(result.errorOrNull, isA<PolicyDeniedFailure>());
    });

    test(
      'scheduleOneOff rejects a negative initialDelay with PolicyDeniedFailure',
      () async {
        final scheduler = InMemoryBackgroundScheduler();
        final result = await scheduler.scheduleOneOff(
          _schedule('neg-oneoff', initialDelay: const Duration(seconds: -1)),
          ZfaContext.root(),
        );
        expect(result.isErr, isTrue);
        expect(result.errorOrNull, isA<PolicyDeniedFailure>());
      },
    );

    test('a zero initialDelay is accepted', () async {
      final scheduler = InMemoryBackgroundScheduler();
      final context = ZfaContext.root();
      final result = await scheduler.schedulePeriodic(
        _schedule('zero-delay', initialDelay: Duration.zero),
        context,
      );
      expect(result.isOk, isTrue);
      expect(result.errorOrNull, isNull);
      // The zero-delay schedule is registered — verify the side effect, not
      // just the Ok envelope (issue #719: no standalone bare .isOk).
      final listed = await scheduler.listScheduled(context);
      expect(listed.isOk, isTrue);
      expect(listed.valueOrNull!.map((s) => s.id), contains('zero-delay'));
    });
  });

  group('checkpoint snapshot cycle/depth guard', () {
    /// A list nested [depth] levels around a leaf: `nestedPayload(0)` is the leaf
    /// itself, `nestedPayload(1)` one list around it, and so on.
    Object? nestedPayload(int depth) {
      Object? node = 'leaf';
      for (var i = 0; i < depth; i++) {
        node = <Object?>[node];
      }
      return node;
    }

    test(
      'a cyclic checkpoint payload throws ArgumentError instead of overflowing',
      () {
        final scheduler = InMemoryBackgroundScheduler();
        final cyclic = <String, Object?>{'self': null};
        cyclic['self'] = cyclic;
        expect(
          () => scheduler.saveCheckpoint('cyclic', cyclic),
          throwsA(isA<ArgumentError>()),
        );
      },
    );

    test(
      'a snapshot nested through a map copies it through the ancestor chain',
      () {
        // The map branch appends the ancestor set before recursing, so a map
        // nested inside another map takes the non-null `ancestors` path.
        final scheduler = InMemoryBackgroundScheduler();
        scheduler.saveCheckpoint('nested', <String, Object?>{
          'outer': <String, Object?>{
            'inner': <String, Object?>{'leaf': 1},
          },
        });
        final stored =
            scheduler.checkpointOf('nested')!['outer'] as Map<String, Object?>;
        expect((stored['inner'] as Map<String, Object?>)['leaf'], 1);
      },
    );

    test('a cycle through a list back to a map throws ArgumentError', () {
      // The map branch's cycle guard fires when an ancestor set (here a list
      // holding the map) contains the map again on the way back around.
      final scheduler = InMemoryBackgroundScheduler();
      final map = <String, Object?>{};
      map['list'] = <Object?>[map];
      expect(
        () => scheduler.saveCheckpoint('cycle2', map),
        throwsA(isA<ArgumentError>()),
      );
    });
    test('a cyclic list checkpoint payload throws ArgumentError', () {
      final scheduler = InMemoryBackgroundScheduler();
      final cyclic = <Object?>[];
      cyclic.add(cyclic);
      expect(
        () => scheduler.saveCheckpoint('cyclic-list', <String, Object?>{
          'list': cyclic,
        }),
        throwsA(isA<ArgumentError>()),
      );
    });

    test('a map nested two levels deep is snapshotted with its ancestors', () {
      final scheduler = InMemoryBackgroundScheduler();
      scheduler.saveCheckpoint('nested-map', <String, Object?>{
        'outer': <String, Object?>{
          'inner': <String, Object?>{'x': 1},
        },
      });
      final outer =
          scheduler.checkpointOf('nested-map')!['outer']
              as Map<String, Object?>;
      final inner = outer['inner'] as Map<String, Object?>;
      expect(inner, <String, Object?>{'x': 1});
    });

    test('a payload nested 65 levels deep throws ArgumentError', () {
      final scheduler = InMemoryBackgroundScheduler();
      expect(
        () => scheduler.saveCheckpoint('deep', <String, Object?>{
          'payload': nestedPayload(65),
        }),
        throwsA(isA<ArgumentError>()),
      );
    });

    test('a payload nested 64 levels deep is accepted', () {
      final scheduler = InMemoryBackgroundScheduler();
      expect(
        () => scheduler.saveCheckpoint('ok', <String, Object?>{
          'payload': nestedPayload(64),
        }),
        returnsNormally,
      );
    });

    test(
      'a stored checkpoint is a deep copy: mutating the source does not leak',
      () {
        final scheduler = InMemoryBackgroundScheduler();
        final source = <String, Object?>{
          'payload': <String, Object?>{
            'tags': <String>['v1'],
          },
        };
        scheduler.saveCheckpoint('copy', source);
        ((source['payload']! as Map<String, Object?>)['tags']! as List<Object?>)
            .add('v2');
        final stored =
            scheduler.checkpointOf('copy')!['payload'] as Map<String, Object?>;
        expect(stored['tags'], <String>['v1']);
      },
    );

    test(
      'a nested map is snapshotted with its ancestors folded into the copy',
      () {
        final scheduler = InMemoryBackgroundScheduler();
        scheduler.saveCheckpoint('nested-map', <String, Object?>{
          'outer': <String, Object?>{
            'inner': <String, Object?>{'leaf': 'v'},
          },
        });
        expect(scheduler.checkpointOf('nested-map'), <String, Object?>{
          'outer': <String, Object?>{
            'inner': <String, Object?>{'leaf': 'v'},
          },
        });
      },
    );

    test(
      'a cyclic list payload throws ArgumentError instead of overflowing',
      () {
        final scheduler = InMemoryBackgroundScheduler();
        final cyclicList = <Object?>[];
        cyclicList.add(cyclicList);
        expect(
          () => scheduler.saveCheckpoint('cyclic-list', <String, Object?>{
            'payload': cyclicList,
          }),
          throwsA(isA<ArgumentError>()),
        );
      },
    );
  });
}
