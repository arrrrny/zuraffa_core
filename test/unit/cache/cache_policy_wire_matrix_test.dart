import 'package:test/test.dart';
import 'package:zuraffa_core/zuraffa_core.dart';
import 'package:zorphy_annotation/zorphy_annotation.dart';

/// ZFC-017 ledger row 4 — the kill set that lets `cache_policy.zorphy.dart`
/// enter `mutation-scope.xml`.
///
/// The generated wire surface of the union had 100% LINE coverage but no
/// assertions on the strings and numbers the codec produces, so 77 of its 136
/// mutants survived: the JSON-Pointer literals (`'/ttl'` → `'*ttl'`,
/// `builtin.arith.div`), the depth-guard message (`depth <= 64` →
/// `depth == 64`), the `maxDepth = 64` / mock-seeder constants (`64` → `-64`,
/// `seed + 180` → `seed - 180`), the strict-mode `unknown_field` rejection, the
/// violation lists emptied by `builtin.list.clear`, and the
/// `builtin.function.removeVoidCall*` deletions of `violations.add(...)`.
///
/// Every expectation below is a value a consumer can depend on, so the row
/// kills the mutants rather than excluding them.
void main() {
  /// Reads the single violation of a boundary error, failing if the result is
  /// not an error or carries a different number of violations.
  FieldViolation singleViolation(ZorphyBoundaryResult<Object?> result) {
    final err = result as BoundaryErr<Object?>;
    expect(err.violations, hasLength(1));
    return err.violations.single;
  }

  group('kind dispatch and its violation report', () {
    test('an unknown discriminator reports the pointer and the enum text', () {
      final v = singleViolation(CachePolicy.fromWire({'kind': 'bogus'}));
      expect(v.path, '/kind');
      expect(
        v.expected,
        'String (one of: no_cache_policy, cache_first_policy, '
        'network_first_policy, stale_while_revalidate_policy)',
      );
      expect(v.actual, 'String ("bogus")');
    });

    test('a missing discriminator reports the tag type as null', () {
      // `_boundaryDescribe` answers `null` for a null value and the clipped
      // `Type ("text")` form otherwise; the null arm is only reachable through
      // a payload with no `kind` at all.
      final v = singleViolation(CachePolicy.fromWire(<String, Object?>{}));
      expect(v.path, '/kind');
      expect(v.actual, 'null');
    });

    test('a non-string discriminator keeps its runtime type', () {
      final v = singleViolation(CachePolicy.fromWire({'kind': 7}));
      expect(v.path, '/kind');
      expect(v.actual, 'int ("7")');
    });

    test('an over-long discriminator is clipped at 60 characters', () {
      final long = 'x' * 65;
      final v = singleViolation(CachePolicy.fromWire({'kind': long}));
      expect(v.actual, 'String ("${'x' * 60}\u{2026}")');
      expect(v.actual, endsWith('")'));
      expect(v.actual, contains('\u{2026}'));
    });
  });

  // Calling each leaf's own fromWire is what makes its PARAMETER DEFAULTS
  // observable: the union forwards `mode` / `depth` / `maxDepth` explicitly, so
  // a flipped default (64 -> -64) or an inverted strict check inside the leaf is
  // invisible unless the leaf is entered directly.
  group('leaf entry points', () {
    test('cache-first strict rejects an undeclared key of its own', () {
      final v = singleViolation(
        CacheFirstPolicy.fromWire(const {
          'kind': 'cache_first_policy',
          'surprise': 1,
        }, mode: ZorphyWireMode.strict),
      );
      expect(v.path, '/surprise');
      expect(v.code, 'unknown_field');
      expect(v.actual, 'unknown key');
    });

    test('network-first strict rejects an undeclared key of its own', () {
      final v = singleViolation(
        NetworkFirstPolicy.fromWire(const {
          'kind': 'network_first_policy',
          'surprise': 1,
        }, mode: ZorphyWireMode.strict),
      );
      expect(v.path, '/surprise');
      expect(v.code, 'unknown_field');
    });

    test('stale-while-revalidate strict rejects an undeclared key', () {
      final v = singleViolation(
        StaleWhileRevalidatePolicy.fromWire(const {
          'kind': 'stale_while_revalidate_policy',
          'maxAge': Duration(seconds: 1),
          'surprise': 1,
        }, mode: ZorphyWireMode.strict),
      );
      expect(v.path, '/surprise');
      expect(v.code, 'unknown_field');
    });

    test('each leaf accepts its declared set under strict mode', () {
      expect(
        CacheFirstPolicy.fromWire(const {
          'kind': 'cache_first_policy',
          'ttl': Duration(seconds: 2),
        }, mode: ZorphyWireMode.strict).isOk,
        isTrue,
      );
      expect(
        NetworkFirstPolicy.fromWire(const {
          'kind': 'network_first_policy',
        }, mode: ZorphyWireMode.strict).isOk,
        isTrue,
      );
      expect(
        StaleWhileRevalidatePolicy.fromWire(const {
          'kind': 'stale_while_revalidate_policy',
          'maxAge': Duration(seconds: 4),
        }, mode: ZorphyWireMode.strict).isOk,
        isTrue,
      );
    });

    test('each leaf without a depth argument still decodes', () {
      expect(
        CacheFirstPolicy.fromWire(const {'kind': 'cache_first_policy'}).isOk,
        isTrue,
      );
      expect(
        NetworkFirstPolicy.fromWire(const {'kind': 'network_first_policy'})
            .isOk,
        isTrue,
      );
      expect(
        StaleWhileRevalidatePolicy.fromWire(const {
          'kind': 'stale_while_revalidate_policy',
          'maxAge': Duration(seconds: 1),
        }).isOk,
        isTrue,
      );
      expect(
        NoCachePolicy.fromWire(const {'kind': 'no_cache_policy'}).isOk,
        isTrue,
      );
    });

    test('a network-first ttl of the wrong type reports /ttl', () {
      final v = singleViolation(
        NetworkFirstPolicy.fromWire(const {
          'kind': 'network_first_policy',
          'ttl': 'not-a-duration',
        }),
      );
      expect(v.path, '/ttl');
      expect(v.expected, 'Duration (microseconds int)');
      expect(v.actual, 'String ("not-a-duration")');
    });

    test(
      'a stale-while-revalidate maxAge of the wrong type reports /maxAge',
      () {
        final v = singleViolation(
          StaleWhileRevalidatePolicy.fromWire(const {
            'kind': 'stale_while_revalidate_policy',
            'maxAge': true,
          }),
        );
        expect(v.path, '/maxAge');
        expect(v.expected, 'Duration (microseconds int)');
        expect(v.actual, 'bool ("true")');
      },
    );

    test(
      'a stale-while-revalidate maxAge missing entirely reports /maxAge',
      () {
        final v = singleViolation(
          StaleWhileRevalidatePolicy.fromWire(const {
            'kind': 'stale_while_revalidate_policy',
          }),
        );
        expect(v.path, '/maxAge');
        expect(v.actual, 'null');
      },
    );
  });

  group('depth guard', () {
    const cases = <String, Object?>{
      'NoCachePolicy': null,
      'CacheFirstPolicy': null,
      'NetworkFirstPolicy': null,
      'StaleWhileRevalidatePolicy': null,
    };

    for (final name in cases.keys) {
      test('$name.fromWire refuses depth beyond maxDepth', () {
        final wire = <String, Object?>{
          'kind': switch (name) {
            'NoCachePolicy' => 'no_cache_policy',
            'CacheFirstPolicy' => 'cache_first_policy',
            'NetworkFirstPolicy' => 'network_first_policy',
            _ => 'stale_while_revalidate_policy',
          },
        };
        final v = switch (name) {
          'NoCachePolicy' => singleViolation(
            NoCachePolicy.fromWire(wire, depth: 65, maxDepth: 64),
          ),
          'CacheFirstPolicy' => singleViolation(
            CacheFirstPolicy.fromWire(wire, depth: 65, maxDepth: 64),
          ),
          'NetworkFirstPolicy' => singleViolation(
            NetworkFirstPolicy.fromWire(wire, depth: 65, maxDepth: 64),
          ),
          _ => singleViolation(
            StaleWhileRevalidatePolicy.fromWire(wire, depth: 65, maxDepth: 64),
          ),
        };
        expect(v.path, '');
        expect(v.expected, 'depth <= 64');
        expect(v.actual, 'depth 65');
        expect(v.code, 'max_depth_exceeded');
      });
    }

    test('the default maxDepth is 64, and depth == 64 still decodes', () {
      const wire = {'kind': 'no_cache_policy'};
      expect(NoCachePolicy.fromWire(wire, depth: 64).isOk, isTrue);
      expect(NoCachePolicy.fromWire(wire, depth: 65).isOk, isFalse);
      expect(
        NoCachePolicy.fromWire(wire)
            .fold((_) => 'default-ok', (_) => 'default-err'),
        'default-ok',
      );
    });

    for (final entry in <String, CachePolicy>{
      'NoCachePolicy': const NoCachePolicy.fromTrusted(),
      'CacheFirstPolicy': CacheFirstPolicy.fromTrusted(),
      'NetworkFirstPolicy': NetworkFirstPolicy.fromTrusted(),
      'StaleWhileRevalidatePolicy':
          const StaleWhileRevalidatePolicy.fromTrusted(
            maxAge: Duration(days: 1),
          ),
    }.entries) {
      test('${entry.value.runtimeType}.toWire throws the guarded message', () {
        expect(
          () => entry.value.toWire(depth: 65),
          throwsA(
            isA<StateError>().having(
              (e) => e.message,
              'message',
              contains('max_depth_exceeded: depth 65 > maxDepth 64 while'),
            ),
          ),
        );
        expect(() => entry.value.toWire(depth: 64), returnsNormally);
      });
    }
  });

  group('strict mode rejects undeclared keys', () {
    test('tolerant mode ignores them', () {
      expect(
        NoCachePolicy.fromWire(const {'kind': 'no_cache_policy', 'surprise': 1})
            .isOk,
        isTrue,
      );
      expect(
        CacheFirstPolicy.fromWire(const {
          'kind': 'cache_first_policy',
          'surprise': 1,
        }).isOk,
        isTrue,
      );
    });

    test('strict mode reports each unknown key under its escaped pointer', () {
      final v = singleViolation(
        NoCachePolicy.fromWire(const {
          'kind': 'no_cache_policy',
          'surprise': 1,
        }, mode: ZorphyWireMode.strict),
      );
      expect(v.path, '/surprise');
      expect(v.expected, 'a declared field');
      expect(v.actual, 'unknown key');
      expect(v.code, 'unknown_field');
    });

    test('strict mode accepts the declared field set', () {
      expect(
        StaleWhileRevalidatePolicy.fromWire(const {
          'kind': 'stale_while_revalidate_policy',
          'maxAge': Duration(seconds: 4),
        }, mode: ZorphyWireMode.strict).isOk,
        isTrue,
      );
      expect(
        CacheFirstPolicy.fromWire(const {
          'kind': 'cache_first_policy',
          'ttl': Duration(seconds: 2),
        }, mode: ZorphyWireMode.strict).isOk,
        isTrue,
      );
    });
  });

  // 3.0.2's regenerated leaves read `raw['schemaVersion']` (absent => 1),
  // raise `/schemaVersion` for a non-int or a value > the current version, and
  // strip the key before the strict unknown-key scan. Existing `schemaVersion`
  // tests only drive `ZfaStore.decode`, so this pins the field-kind behavior on
  // the boundary-codec path (AGENTS rule 6) and enters the `< 1` no-op branch.
  group('schemaVersion envelope', () {
    const kinds = <String, Object?>{
      'no_cache_policy': null,
      'cache_first_policy': null,
      'network_first_policy': null,
      'stale_while_revalidate_policy': Duration(seconds: 1),
    };

    Map<String, Object?> wire(String name) => <String, Object?>{
      'kind': name,
      if (kinds[name] != null) 'maxAge': kinds[name],
    };

    for (final name in kinds.keys) {
      test('$name absent schemaVersion => 1, decodes', () {
        expect(CachePolicy.fromWire(wire(name)).isOk, isTrue, reason: name);
      });

      test('$name non-int schemaVersion reports /schemaVersion', () {
        final v = singleViolation(
          CachePolicy.fromWire(<String, Object?>{
            ...wire(name),
            'schemaVersion': '1',
          }),
        );
        expect(v.path, '/schemaVersion', reason: name);
        expect(v.expected, 'int', reason: name);
      });

      test('$name schemaVersion > current reports int <= 1', () {
        final v = singleViolation(
          CachePolicy.fromWire(<String, Object?>{
            ...wire(name),
            'schemaVersion': 2,
          }),
        );
        expect(v.path, '/schemaVersion', reason: name);
        expect(v.expected, 'int <= 1', reason: name);
      });

      test('$name schemaVersion < 1 is a no-op and decodes', () {
        expect(
          CachePolicy.fromWire(<String, Object?>{
            ...wire(name),
            'schemaVersion': 0,
          }).isOk,
          isTrue,
          reason: name,
        );
      });

      test('$name strict strips schemaVersion: 1, not unknown', () {
        expect(
          CachePolicy.fromWire(<String, Object?>{
            ...wire(name),
            'schemaVersion': 1,
          }, mode: ZorphyWireMode.strict).isOk,
          isTrue,
          reason: name,
        );
      });
    }
  });

  group('field coercion violations', () {
    test('a ttl of the wrong type reports the /ttl pointer', () {
      final v = singleViolation(
        CacheFirstPolicy.fromWire(const {
          'kind': 'cache_first_policy',
          'ttl': 'not-a-duration',
        }),
      );
      expect(v.path, '/ttl');
      expect(v.expected, 'Duration (microseconds int)');
      expect(v.actual, 'String ("not-a-duration")');
    });

    test('a maxAge of the wrong type reports the /maxAge pointer', () {
      final v = singleViolation(
        StaleWhileRevalidatePolicy.fromWire(const {
          'kind': 'stale_while_revalidate_policy',
          'maxAge': 'nope',
        }),
      );
      expect(v.path, '/maxAge');
      expect(v.expected, 'Duration (microseconds int)');
      expect(v.actual, 'String ("nope")');
    });
  });

  group('toWire shapes', () {
    test('an absent ttl is not written back as null', () {
      expect(CacheFirstPolicy.fromTrusted().toWire(), {
        'kind': 'cache_first_policy',
      });
      expect(NetworkFirstPolicy.fromTrusted().toWire(), {
        'kind': 'network_first_policy',
      });
      expect(CacheFirstPolicy.fromTrusted(ttl: Duration(seconds: 5)).toWire(), {
        'kind': 'cache_first_policy',
        'ttl': const Duration(seconds: 5).inMicroseconds,
      });
    });

    test('maxAge is always written for stale-while-revalidate', () {
      expect(
        StaleWhileRevalidatePolicy.fromTrusted(maxAge: const Duration(days: 7))
            .toWire(),
        {
          'kind': 'stale_while_revalidate_policy',
          'maxAge': const Duration(days: 7).inMicroseconds,
        },
      );
    });

    test('the union root dispatches toWire to the concrete variant', () {
      final CachePolicy union = CacheFirstPolicy.fromTrusted(
        ttl: Duration(seconds: 3),
      );
      expect(union.toWire(), {
        'kind': 'cache_first_policy',
        'ttl': const Duration(seconds: 3).inMicroseconds,
      });
    });
  });

  group('pointer resolution', () {
    test('the union resolves ttl and maxAge and nothing else', () {
      final ttl = CachePolicy.resolvePath('/ttl');
      expect(ttl, isNotNull);
      expect(ttl!.path, '/ttl');
      expect(CachePolicy.resolvePath('/maxAge')?.path, '/maxAge');
      expect(CachePolicy.resolvePath('/kind'), isNull);
      expect(CachePolicy.resolvePath('ttl'), isNull);
      expect(CachePolicy.resolvePath(''), isNull);
    });

    test('the ttl lens reads and writes both ttl-bearing variants', () {
      final lens = CachePolicy.resolvePath('/ttl')!;
      final first = CacheFirstPolicy.fromTrusted(ttl: Duration(seconds: 1));
      final network = NetworkFirstPolicy.fromTrusted(ttl: Duration(seconds: 2));
      expect(lens.get(first), const Duration(seconds: 1));
      expect(lens.get(network), const Duration(seconds: 2));
      expect(lens.get(const NoCachePolicy.fromTrusted()), isNull);
      expect(
        lens.set(first, const Duration(seconds: 9)),
        CacheFirstPolicy.fromTrusted(ttl: Duration(seconds: 9)),
      );
      expect(
        lens.set(network, const Duration(seconds: 9)),
        NetworkFirstPolicy.fromTrusted(ttl: Duration(seconds: 9)),
      );
      expect(
        lens.set(const NoCachePolicy.fromTrusted(), const Duration(seconds: 9)),
        isA<NoCachePolicy>(),
      );
    });

    test('the maxAge lens reads and writes only stale-while-revalidate', () {
      final lens = CachePolicy.resolvePath('/maxAge')!;
      expect(lens.path, '/maxAge');
      final swr = StaleWhileRevalidatePolicy.fromTrusted(
        maxAge: Duration(seconds: 4),
      );
      expect(lens.get(swr), const Duration(seconds: 4));
      expect(
        lens.set(swr, const Duration(seconds: 8)),
        StaleWhileRevalidatePolicy.fromTrusted(maxAge: Duration(seconds: 8)),
      );
      expect(lens.get(CacheFirstPolicy.fromTrusted()), isNull);
      expect(
        lens.set(CacheFirstPolicy.fromTrusted(), const Duration(seconds: 8)),
        isA<CacheFirstPolicy>(),
      );
    });

    test('a variant resolves only its own pointers', () {
      expect(NoCachePolicy.resolvePath('/ttl'), isNull);
      expect(NoCachePolicy.resolvePath('/anything'), isNull);
      expect(CacheFirstPolicy.resolvePath('/ttl')?.path, '/ttl');
      expect(CacheFirstPolicy.resolvePath('/maxAge'), isNull);
      expect(NetworkFirstPolicy.resolvePath('/ttl')?.path, '/ttl');
      expect(
        StaleWhileRevalidatePolicy.resolvePath('/maxAge')?.path,
        '/maxAge',
      );
    });
  });

  group('typed lenses and field descriptors', () {
    test('each lens carries its own JSON-Pointer path', () {
      expect(CacheFirstPolicy.lenses.ttl.path, '/ttl');
      expect(NetworkFirstPolicy.lenses.ttl.path, '/ttl');
      expect(StaleWhileRevalidatePolicy.lenses.maxAge.path, '/maxAge');
      expect(
        CacheFirstPolicy.lenses.ttl.get(
          CacheFirstPolicy.fromTrusted(ttl: Duration(seconds: 1)),
        ),
        const Duration(seconds: 1),
      );
      expect(
        StaleWhileRevalidatePolicy.lenses.maxAge
            .set(
              StaleWhileRevalidatePolicy.fromTrusted(
                maxAge: const Duration(seconds: 1),
              ),
              const Duration(seconds: 2),
            )
            .maxAge,
        const Duration(seconds: 2),
      );
    });

    test('field descriptors name, key and point at the same field', () {
      expect(CacheFirstPolicyFields.ttl.name, 'ttl');
      expect(CacheFirstPolicyFields.ttl.jsonKey, 'ttl');
      expect(CacheFirstPolicyFields.ttl.pointer, '/ttl');
      expect(NetworkFirstPolicyFields.ttl.pointer, '/ttl');
      expect(StaleWhileRevalidatePolicyFields.maxAge.pointer, '/maxAge');
      expect(StaleWhileRevalidatePolicyFields.maxAge.jsonKey, 'maxAge');
      expect(CacheFirstPolicyFields.all, hasLength(1));
      expect(NetworkFirstPolicyFields.all.single.pointer, '/ttl');
      expect(StaleWhileRevalidatePolicyFields.all.single.pointer, '/maxAge');
    });
  });

  group('copyWith sentinel', () {
    test('an explicit null maxAge keeps the current value', () {
      final original = StaleWhileRevalidatePolicy.fromTrusted(
        maxAge: Duration(seconds: 3),
      );
      expect(
        original.copyWith(maxAge: null).maxAge,
        const Duration(seconds: 3),
      );
      expect(
        original.copyWith(maxAge: const Duration(seconds: 7)).maxAge,
        const Duration(seconds: 7),
      );
      expect(original.copyWith().maxAge, const Duration(seconds: 3));
    });

    test('ttl is replaceable and clearable on both ttl variants', () {
      final first = CacheFirstPolicy.fromTrusted(ttl: Duration(seconds: 3));
      expect(
        first.copyWith(ttl: const Duration(seconds: 5)).ttl,
        const Duration(seconds: 5),
      );
      expect(first.copyWith().ttl, const Duration(seconds: 3));
      final network = NetworkFirstPolicy.fromTrusted(ttl: Duration(seconds: 3));
      expect(network.copyWith(ttl: null).ttl, isNull);
    });
  });

  group('mock seeder constants', () {
    test('ttl seeds offset from 180 hours', () {
      expect(
        CacheFirstPolicyMockData.single(seed: 0).ttl,
        const Duration(hours: 180),
      );
      expect(
        CacheFirstPolicyMockData.single(seed: 3).ttl,
        const Duration(hours: 183),
      );
      expect(
        NetworkFirstPolicyMockData.single(seed: 0).ttl,
        const Duration(hours: 180),
      );
      expect(
        NetworkFirstPolicyMockData.single(seed: 5).ttl,
        const Duration(hours: 185),
      );
    });

    test('maxAge seeds offset from 675 hours', () {
      expect(
        StaleWhileRevalidatePolicyMockData.single(seed: 0).maxAge,
        const Duration(hours: 675),
      );
      expect(
        StaleWhileRevalidatePolicyMockData.single(seed: 2).maxAge,
        const Duration(hours: 677),
      );
    });

    test('list defaults to ten entries and honours a count', () {
      expect(CachePolicyMockData.list(), hasLength(10));
      expect(NoCachePolicyMockData.list(), hasLength(10));
      expect(CacheFirstPolicyMockData.list(), hasLength(10));
      expect(NetworkFirstPolicyMockData.list(), hasLength(10));
      expect(StaleWhileRevalidatePolicyMockData.list(), hasLength(10));
      expect(CachePolicyMockData.list(count: 3), hasLength(3));
      expect(CachePolicyMockData.list(count: 0), isEmpty);
    });

    test('the union mock rotates through every variant', () {
      expect(
        CachePolicyMockData.list(count: 8).map((p) => p.runtimeType).toList(),
        <Type>[
          NoCachePolicy,
          CacheFirstPolicy,
          NetworkFirstPolicy,
          StaleWhileRevalidatePolicy,
          NoCachePolicy,
          CacheFirstPolicy,
          NetworkFirstPolicy,
          StaleWhileRevalidatePolicy,
        ],
      );
      expect(NoCachePolicyMockData.single(seed: 1), isA<NoCachePolicy>());
    });

    test('every mock value round-trips through the wire', () {
      for (final policy in CachePolicyMockData.list(count: 12)) {
        final back = CachePolicy.fromWire(policy.toWire());
        expect(back.valueOrNull, policy);
      }
    });
  });
}
