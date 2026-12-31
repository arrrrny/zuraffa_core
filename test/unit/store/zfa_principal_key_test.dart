import 'dart:convert';
import 'dart:typed_data';

import 'package:test/test.dart';
import 'package:zuraffa_core/zuraffa_core.dart';

import 'composite_key_fixtures.dart';
import '../../release/fixtures/zfa_wire_patch_fixture.dart';

/// An enum key kind — the canonical wire form of an enum is its `name`.
enum TicketTier { free, pro }

/// Runs [body] and answers the typed [AppFailure] it threw — the assertion form
/// the kernel's refusals are documented in.
AppFailure _caughtFailure(void Function() body) {
  try {
    body();
  } on AppFailure catch (failure) {
    return failure;
  }
  fail('expected a typed AppFailure');
}

/// Builds a List nested [depth] deep around a leaf, for the key depth-bound
/// tests: the root List sits at depth 0, so the leaf lands at depth [depth].
Object? _nestedKeyList(int depth) {
  Object? node = 'leaf';
  for (var index = 0; index < depth; index++) {
    node = <Object?>[node];
  }
  return node;
}

void main() {
  group('zfaCanonicalKeyText', () {
    test('tags every scalar kind so a printed value cannot collide', () {
      expect(zfaCanonicalKeyText(1), 'i1');
      expect(zfaCanonicalKeyText('1'), 's"1"');
      expect(zfaCanonicalKeyText(true), 'btrue');
      expect(zfaCanonicalKeyText('true'), 's"true"');
      expect(zfaCanonicalKeyText(1.5), 'd1.5');
      // `1` and `1.0` print differently under `toString()`, and a num key must
      // keep that distinction rather than folding int into double.
      expect(zfaCanonicalKeyText(1.0), 'd1.0');
      expect(zfaCanonicalKeyText(null), 'n');
    });

    test('normalizes signed zero so equal doubles share one text', () {
      expect(zfaCanonicalKeyText(0.0), zfaCanonicalKeyText(-0.0));
      expect(zfaCanonicalKeyText(-0.0), 'd0.0');
    });

    test('refuses non-finite doubles, which have no JSON form', () {
      for (final value in <double>[
        double.nan,
        double.infinity,
        double.negativeInfinity,
      ]) {
        expect(
          _caughtFailure(() => zfaCanonicalKeyText(value)).code,
          'key.unsupported',
        );
      }
    });

    test('refuses bytes, which are not a JSON value', () {
      // `Uint8List` IS a `List<int>`; without an explicit refusal it would
      // digest exactly like the equivalent int list.
      expect(
        _caughtFailure(
          () => zfaCanonicalKeyText(Uint8List.fromList(<int>[1, 2])),
        ).code,
        'key.unsupported',
      );
      expect(
        _caughtFailure(
          () => zfaPrincipalKeyWireValue(Uint8List.fromList(<int>[1, 2])),
        ).code,
        'key.unsupported',
      );
    });

    test('refuses Int8List and Float64List as binary keys, not int/double lists', () {
      // `Int8List`/`Float64List` are TypedData but not Uint8List; without an
      // `is TypedData` check they fall into the List branch and get keyed as a
      // plain int/double list — the bug this pins.
      for (final binary in <Object?>[
        Int8List.fromList(<int>[1, 2]),
        Float64List.fromList(<double>[1.5, 2.5]),
      ]) {
        expect(
          _caughtFailure(() => zfaCanonicalKeyText(binary)).code,
          'key.unsupported',
        );
        expect(
          _caughtFailure(() => zfaPrincipalKeyWireValue(binary)).code,
          'key.unsupported',
        );
      }
    });

    test(
      'refuses a cyclic list with a typed failure instead of recursing forever',
      () {
        final cyclic = <Object?>[];
        cyclic.add(cyclic);
        expect(
          _caughtFailure(() => zfaCanonicalKeyText(cyclic)).code,
          'key.unsupported',
        );
      },
    );

    test('refuses a cyclic map with a typed failure, on both transports', () {
      final cyclic = <String, Object?>{};
      cyclic['self'] = cyclic;
      expect(
        _caughtFailure(() => zfaCanonicalKeyText(cyclic)).code,
        'key.unsupported',
      );
      expect(
        _caughtFailure(() => zfaPrincipalKeyWireValue(cyclic)).code,
        'key.unsupported',
      );
    });

    test('refuses a structure nested deeper than the key depth bound, on both '
        'transports', () {
      // 65 nested lists: the depth-65 leaf exceeds the maxDepth-64 bound.
      expect(
        _caughtFailure(() => zfaCanonicalKeyText(_nestedKeyList(65))).code,
        'key.unsupported',
      );
      expect(
        _caughtFailure(() => zfaPrincipalKeyWireValue(_nestedKeyList(65))).code,
        'key.unsupported',
      );
    });

    test(
      'accepts a structure exactly at the key depth bound (no false refusal)',
      () {
        // Negative control: 64 nested lists must still canonicalize on both paths.
        expect(zfaCanonicalKeyText(_nestedKeyList(64)), isNotEmpty);
        expect(zfaPrincipalKeyWireValue(_nestedKeyList(64)), isNotEmpty);
      },
    );

    test('tags DateTime by its UTC instant', () {
      final local = DateTime.parse('2026-11-23T00:00:00.000Z').toLocal();
      expect(
        zfaCanonicalKeyText(local),
        't2026-11-23T00:00:00.000Z',
        reason: 'two keys naming one instant must share a digest',
      );
    });

    test('tags an enum by its name', () {
      expect(zfaCanonicalKeyText(TicketTier.pro), 'e"pro"');
    });

    test('keeps list order but ignores the list instance', () {
      expect(zfaCanonicalKeyText(<int>[1, 2]), 'l[i1,i2]');
      expect(
        zfaCanonicalKeyText(<int>[2, 1]),
        isNot(zfaCanonicalKeyText(<int>[1, 2])),
        reason: 'a list is ordered identity, not a set',
      );
    });

    test(
      'sorts map entries so two equal maps agree regardless of insertion',
      () {
        final a = <String, Object?>{'sku': 'A1', 'sellerId': 'acme'};
        final b = <String, Object?>{'sellerId': 'acme', 'sku': 'A1'};
        expect(zfaCanonicalKeyText(a), zfaCanonicalKeyText(b));
        expect(zfaCanonicalKeyText(a), 'm{"sellerId":s"acme","sku":s"A1"}');
      },
    );

    test('nests structurally', () {
      expect(
        zfaCanonicalKeyText(<String, Object?>{
          'sellerId': 'acme',
          'skus': <String>['A1', 'A2'],
        }),
        'm{"sellerId":s"acme","skus":l[s"A1",s"A2"]}',
      );
    });

    test('refuses a kind it cannot canonicalize, with a typed failure', () {
      final refusal = _caughtFailure(() => zfaCanonicalKeyText(Object()));
      expect(refusal.code, 'key.unsupported');
      final violation = (refusal as BoundaryViolationFailure).violations.single;
      expect(violation.path, '');
      expect(violation.expected, 'a JSON value kind');
      expect(violation.actual, isNotEmpty);
      expect(violation.code, 'key.unsupported');
    });
  });

  group('zfaEncodePrincipalKey', () {
    test('wraps a scalar key under its principal-key field name', () {
      expect(
        zfaEncodePrincipalKey(KeyedDescriptor.instance, 'p1'),
        <String, Object?>{'key': 'p1'},
      );
      expect(
        zfaEncodePrincipalKey(KeyedDescriptor.instance, <int>[1, 2]),
        <String, Object?>{
          'key': <Object?>[1, 2],
        },
      );
    });

    test('envelopes a composite key map, preserving declaration order', () {
      expect(
        zfaEncodePrincipalKey(
          SellerProductDescriptor.instance,
          <String, Object?>{'sellerId': 'acme', 'sku': 'A1'},
        ),
        <String, Object?>{
          '@key': <String, Object?>{'sellerId': 'acme', 'sku': 'A1'},
        },
      );
    });

    test('a composite descriptor refuses a non-components key', () {
      // The envelope's inner value is the components map; a composite identity
      // has no other encodable shape the kernel can derive from the descriptor.
      expect(
        () => zfaEncodePrincipalKey(SellerProductDescriptor.instance, 'scalar'),
        throwsA(isA<AppFailure>()),
      );
    });

    test('refuses the RECORD a generated composite descriptor decodes to', () {
      // zorphy#997's composite key type is a record, and a record is not a Map:
      // the kernel has no reflection to read its components back, so
      // re-encoding a decoded key is a typed refusal. A caller keeps the wire it
      // decoded from instead.
      final decoded = zfaDecodePrincipalKey(
        RecordKeyedDescriptor.instance,
        const <String, Object?>{'sellerId': 'acme', 'sku': 'A1'},
      );
      expect(decoded, isA<BoundaryOk<RecordKeyedKey>>());
      final record = (decoded as BoundaryOk<RecordKeyedKey>).value;
      expect(record, (sellerId: 'acme', sku: 'A1'));
      expect(
        _caughtFailure(
          () => zfaEncodePrincipalKey(RecordKeyedDescriptor.instance, record),
        ).code,
        'key.unsupported',
      );
    });

    test('keeps a scalar and a same-shaped map on distinct wires', () {
      // A Map-valued key field is ONE component under its own name, never a
      // composite identity: Keyed declares a single key field, so its arity
      // decides the shape and `'x'` and `{'key': 'x'}` stay distinct wires.
      final scalar = zfaEncodePrincipalKey(KeyedDescriptor.instance, 'x');
      final composite = zfaEncodePrincipalKey(KeyedDescriptor.instance, {
        'key': 'x',
      });
      expect(scalar, <String, Object?>{'key': 'x'});
      expect(composite, <String, Object?>{
        'key': <String, Object?>{'key': 'x'},
      });
      expect(
        zfaPrincipalKeyDigest(KeyedDescriptor.instance, 'x'),
        isNot(zfaPrincipalKeyDigest(KeyedDescriptor.instance, {'key': 'x'})),
      );
    });

    test('writes every kind into a JSON-safe wire value', () {
      expect(
        zfaEncodePrincipalKey(
          KeyedDescriptor.instance,
          DateTime.parse('2026-11-23T00:00:00.000Z'),
        ),
        <String, Object?>{'key': '2026-11-23T00:00:00.000Z'},
      );
      expect(
        zfaEncodePrincipalKey(KeyedDescriptor.instance, TicketTier.pro),
        <String, Object?>{'key': 'pro'},
      );
      expect(
        zfaEncodePrincipalKey(KeyedDescriptor.instance, <int>[1, 2]),
        <String, Object?>{
          'key': <Object?>[1, 2],
        },
      );
    });

    test('recurses into a component that is itself a map', () {
      // A composite component may carry a nested structure, and the wire form
      // has to be JSON-safe at every depth — a nested `DateTime` or enum left
      // unserialized would throw inside `jsonEncode` at the storage boundary.
      final wire = zfaEncodePrincipalKey(SellerProductDescriptor.instance, {
        'sellerId': 'acme',
        'attributes': <String, Object?>{
          'listedAt': DateTime.parse('2026-11-23T00:00:00.000Z'),
          'tier': TicketTier.pro,
        },
      });

      expect(wire, <String, Object?>{
        '@key': <String, Object?>{
          'sellerId': 'acme',
          'attributes': <String, Object?>{
            'listedAt': '2026-11-23T00:00:00.000Z',
            'tier': 'pro',
          },
        },
      });
      expect(
        () => jsonEncode(wire),
        returnsNormally,
        reason: 'a nested component must survive the storage boundary',
      );
    });

    test('refuses a key kind it cannot put on the wire', () {
      expect(
        _caughtFailure(
          () => zfaEncodePrincipalKey(KeyedDescriptor.instance, Object()),
        ).code,
        'key.unsupported',
      );
    });

    test('persists a null scalar key as the field null wire', () {
      expect(
        zfaEncodePrincipalKey(KeyedDescriptor.instance, null),
        <String, Object?>{'key': null},
      );
    });

    test('still refuses a null composite key, which has no components', () {
      // A composite identity is a components map by contract; null is not one,
      // so the widening of the scalar parameter must not widen this branch.
      expect(
        _caughtFailure(
          () => zfaEncodePrincipalKey(SellerProductDescriptor.instance, null),
        ).code,
        'key.unsupported',
      );
    });
  });

  group('positional record keys (issue 656)', () {
    test('a positional 2-field record matches the Map wire and digest', () {
      final mapWire = zfaEncodePrincipalKey(SellerProductDescriptor.instance, {
        'sellerId': 'acme',
        'sku': 'A1',
      });
      final recordWire = zfaEncodePrincipalKey(
        SellerProductDescriptor.instance,
        ('acme', 'A1'),
      );
      // The record and the equivalent components map are the SAME key: identical
      // wire and identical digest, so a persisted row addressed either way is
      // the same row (acceptance 1 + the no-drift negative control).
      expect(recordWire, mapWire);
      expect(recordWire, <String, Object?>{
        '@key': <String, Object?>{'sellerId': 'acme', 'sku': 'A1'},
      });
      expect(
        zfaPrincipalKeyDigest(SellerProductDescriptor.instance, ('acme', 'A1')),
        zfaPrincipalKeyDigest(SellerProductDescriptor.instance, {
          'sellerId': 'acme',
          'sku': 'A1',
        }),
      );
    });

    test('a positional 3-field record maps declaration order and matches the Map wire', () {
      final mapWire = zfaEncodePrincipalKey(TripleKeyedDescriptor.instance, {
        'sellerId': 'acme',
        'sku': 'A1',
        'zone': 'eu',
      });
      final recordWire = zfaEncodePrincipalKey(TripleKeyedDescriptor.instance, (
        'acme',
        'A1',
        'eu',
      ));
      // Acceptance 2: each positional component maps to its declaration-order
      // field name (sellerId, sku, zone), and the wire/digest equal the Map form.
      expect(recordWire, mapWire);
      expect(recordWire, <String, Object?>{
        '@key': <String, Object?>{
          'sellerId': 'acme',
          'sku': 'A1',
          'zone': 'eu',
        },
      });
      expect(
        zfaPrincipalKeyDigest(TripleKeyedDescriptor.instance, (
          'acme',
          'A1',
          'eu',
        )),
        zfaPrincipalKeyDigest(TripleKeyedDescriptor.instance, {
          'sellerId': 'acme',
          'sku': 'A1',
          'zone': 'eu',
        }),
      );
    });

    test(
      'refuses a 3-positional record on a 2-field descriptor (wrong arity)',
      () {
        expect(
          _caughtFailure(
            () => zfaEncodePrincipalKey(SellerProductDescriptor.instance, (
              'a',
              'b',
              'c',
            )),
          ).code,
          'key.unsupported',
        );
      },
    );

    test(
      'refuses a 2-positional record on a 3-field descriptor (wrong arity)',
      () {
        expect(
          _caughtFailure(
            () => zfaEncodePrincipalKey(TripleKeyedDescriptor.instance, (
              'a',
              'b',
            )),
          ).code,
          'key.unsupported',
        );
      },
    );

    test('refuses a named record on a composite descriptor', () {
      // A named record has no reflection-free field extraction, so it stays a
      // typed refusal even on a descriptor whose fields happen to match by name.
      expect(
        _caughtFailure(
          () => zfaEncodePrincipalKey(SellerProductDescriptor.instance, (
            sellerId: 'acme',
            sku: 'A1',
          )),
        ).code,
        'key.unsupported',
      );
    });

    test('refuses a record used as a component value', () {
      // A record nested as ONE component is not a JSON key value; the wire
      // encoder must still refuse it (fail closed, acceptance 3).
      final key = <String, Object?>{'sellerId': ('acme', 'A1'), 'sku': 'A1'};
      expect(
        _caughtFailure(
          () => zfaEncodePrincipalKey(SellerProductDescriptor.instance, key),
        ).code,
        'key.unsupported',
      );
    });
  });

  group('zfaPrincipalKeyDigest', () {
    test('is the canonical text of the encoded key, never a hashCode', () {
      final digest = zfaPrincipalKeyDigest(KeyedDescriptor.instance, 'p1');
      expect(digest, 'm{"key":s"p1"}');
      expect(digest, isNot('p1'.hashCode.toString()));
    });

    test('keeps a single-key Map identity across the arity shaping', () {
      // The wire is arity-shaped now, but the identity a pre-arity kernel
      // persisted was the envelope's text: an outbox entry written before the
      // upgrade must stay findable by the key computed after it.
      const key = <String, Object?>{'x': 1};
      expect(
        zfaEncodePrincipalKey(KeyedDescriptor.instance, key),
        <String, Object?>{'key': key},
      );
      expect(
        zfaPrincipalKeyDigest(KeyedDescriptor.instance, key),
        'm{"@key":m{"x":i1}}',
      );
      expect(
        zfaPrincipalKeyWireDigest(const <String, Object?>{
          '@key': <String, Object?>{'x': 1},
        }),
        zfaPrincipalKeyDigest(KeyedDescriptor.instance, key),
      );
      expect(
        zfaPrincipalKeyWireDigest(const <String, Object?>{
          'sellerId': 'acme',
          'sku': 'A1',
        }),
        zfaCanonicalKeyText(const <String, Object?>{
          'sellerId': 'acme',
          'sku': 'A1',
        }),
        reason: 'a multi-entry wire carries no legacy alias to normalize',
      );
    });

    test('gives one digest to equal composite keys built separately', () {
      final a = zfaPrincipalKeyDigest(
        SellerProductDescriptor.instance,
        <String, Object?>{'sellerId': 'acme', 'sku': 'A1'},
      );
      final b = zfaPrincipalKeyDigest(
        SellerProductDescriptor.instance,
        <String, Object?>{'sku': 'A1', 'sellerId': 'acme'},
      );
      expect(a, b);
    });

    test('separates keys that print identically', () {
      expect(
        zfaPrincipalKeyDigest(KeyedDescriptor.instance, 1),
        isNot(zfaPrincipalKeyDigest(KeyedDescriptor.instance, '1')),
      );
    });

    test('agrees with the digest of the key wire the outbox persists', () {
      final key = <String, Object?>{'sellerId': 'acme', 'sku': 'A1'};
      final wire = zfaEncodePrincipalKey(SellerProductDescriptor.instance, key);
      // A round-trip through JSON is what a persisted entry does; the digest
      // must survive it, or the replica addresses a different row.
      final persisted = (jsonDecode(jsonEncode(wire)) as Map)
          .cast<String, Object?>();
      expect(
        zfaPrincipalKeyWireDigest(persisted),
        zfaPrincipalKeyDigest(SellerProductDescriptor.instance, key),
      );
    });
  });

  group('zfaSamePrincipalKey', () {
    test('compares structurally, not by map identity', () {
      expect(
        zfaSamePrincipalKey(
          <String, Object?>{'id': 'p1'},
          <String, Object?>{'id': 'p1'},
        ),
        isTrue,
      );
    });

    test('keeps an int key distinct from the same-looking String key', () {
      expect(
        zfaSamePrincipalKey(
          <String, Object?>{'id': 1},
          <String, Object?>{'id': '1'},
        ),
        isFalse,
      );
    });
  });

  group('zfaDecodePrincipalKey', () {
    test('a scalar-keyed entity decodes to its scalar type, not Object', () {
      final decoded = zfaDecodePrincipalKey(
        ZfaWireDraft.descriptor,
        const <String, Object?>{'id': 'draft-1'},
      );
      expect(decoded, isA<BoundaryOk<String>>());
      expect((decoded as BoundaryOk<String>).value, 'draft-1');
    });

    test('unwraps a scalar key from its single-field wire', () {
      final decoded = zfaDecodePrincipalKey(KeyedDescriptor.instance, {
        'key': 'p1',
      });
      expect(decoded, isA<BoundaryOk<Object>>());
      expect((decoded as BoundaryOk<Object>).value, 'p1');
    });

    test(
      'a legacy envelope on a single-key descriptor decodes its Map key',
      () {
        // Pre-arity, a Map-valued key field was enveloped: here the envelope
        // wraps the key VALUE, not composite components, so a single-key
        // descriptor rewraps it under the field name before decoding.
        final decoded = zfaDecodePrincipalKey(
          KeyedDescriptor.instance,
          const <String, Object?>{
            '@key': <String, Object?>{'x': 1},
          },
        );
        expect(decoded, isA<BoundaryOk<Object>>());
        expect((decoded as BoundaryOk<Object>).value, <String, Object?>{
          'x': 1,
        });
      },
    );

    test('answers the descriptor\'s typed key for a composite wire', () {
      final decoded = zfaDecodePrincipalKey(SellerProductDescriptor.instance, {
        'sellerId': 'acme',
        'sku': 'A1',
      });
      expect(decoded, isA<BoundaryOk<SellerProductKey>>());
      expect(
        (decoded as BoundaryOk<SellerProductKey>).value,
        const SellerProductKey(sellerId: 'acme', sku: 'A1'),
      );
    });

    test('a lone component named like the key field decodes as a scalar', () {
      // The one ambiguous shape: a composite whose only component is named
      // after the descriptor's key field. It is pinned here so the kernel's
      // answer is a contract, not an accident — and `zorphy#843`'s generated
      // `decodeKey` retires the heuristic for good.
      final decoded = zfaDecodePrincipalKey(KeyedDescriptor.instance, {
        'key': <String, Object?>{'nested': 1},
      });
      expect((decoded as BoundaryOk<Object>).value, <String, Object?>{
        'nested': 1,
      });
    });

    test(
      'a single-entry wire NOT named after the key field is a descriptor error',
      () {
        // The descriptor owns the decision now: a composite wire missing one
        // of its declared components is a violation naming that component.
        final decoded = zfaDecodePrincipalKey(
          SellerProductDescriptor.instance,
          {'sellerId': 'acme'},
        );
        expect(decoded, isA<BoundaryErr<SellerProductKey>>());
        expect(
          (decoded as BoundaryErr<SellerProductKey>).violations.single.path,
          '/sku',
        );
      },
    );

    test(
      'a wire carrying the key field among other components decodes the field',
      () {
        // The descriptor reads its declared key field; unknown components are
        // not the kernel's to reinterpret.
        final decoded = zfaDecodePrincipalKey(KeyedDescriptor.instance, {
          'key': 'p1',
          'extra': 1,
        });
        expect((decoded as BoundaryOk<Object>).value, 'p1');
      },
    );

    test('is a violation, never a throw, for an empty or absent key', () {
      final empty = zfaDecodePrincipalKey(
        KeyedDescriptor.instance,
        const <String, Object?>{},
      );
      expect(empty, isA<BoundaryErr<Object>>());
      expect((empty as BoundaryErr<Object>).targetType, 'Keyed');
      expect(empty.violations.single.path, '/key');
      expect(empty.violations.single.actual, 'null');
      expect(empty.violations.single.code, 'missing_principal_key');
    });

    test('is a violation for a single field holding null', () {
      final nullKey = zfaDecodePrincipalKey(KeyedDescriptor.instance, {
        'key': null,
      });
      expect(nullKey, isA<BoundaryErr<Object>>());
      final violation = (nullKey as BoundaryErr<Object>).violations.single;
      expect(violation.path, '/key');
      expect(violation.expected, 'key');
    });

    test('is a violation for a composite envelope holding no components', () {
      final empty = zfaDecodePrincipalKey(
        KeyedDescriptor.instance,
        const <String, Object?>{'@key': <String, Object?>{}},
      );

      expect(empty, isA<BoundaryErr<Object>>());
      final violation = (empty as BoundaryErr<Object>).violations.single;
      expect(violation.path, '/@key');
      expect(violation.expected, 'a non-empty composite principal key');
      expect(
        violation.actual,
        contains('{}'),
        reason:
            'the empty map itself is the diagnostic, never a re-derived one',
      );
    });

    test('is a violation for a composite envelope holding a non-map', () {
      // The envelope is reserved, so a scalar under it is corrupt rather than a
      // scalar key: answering it would silently widen the wire vocabulary.
      final scalar = zfaDecodePrincipalKey(
        KeyedDescriptor.instance,
        const <String, Object?>{'@key': 'not-a-map'},
      );

      expect(scalar, isA<BoundaryErr<Object>>());
      final violation = (scalar as BoundaryErr<Object>).violations.single;
      expect(violation.path, '/@key');
      expect(violation.expected, 'a non-empty composite principal key');
      expect(violation.actual, contains('not-a-map'));
      expect(
        violation.actual,
        contains('String'),
        reason: 'the actual runtime type is what makes the finding actionable',
      );
    });

    test('is a violation for a composite envelope holding null', () {
      final nullEnvelope = zfaDecodePrincipalKey(
        KeyedDescriptor.instance,
        const <String, Object?>{'@key': null},
      );

      expect(nullEnvelope, isA<BoundaryErr<Object>>());
      final violation = (nullEnvelope as BoundaryErr<Object>).violations.single;
      expect(violation.path, '/@key');
      expect(violation.actual, 'null');
    });

    test(
      'a decoded value outside the typed key is a violation, never a cast',
      () {
        // The descriptor is the source of the key codec, but a descriptor that
        // answers something outside its entity's key type must not crash the
        // boundary: the kernel reports it as a typed violation.
        final decoded = zfaDecodePrincipalKey(
          LaxDescriptor.instance,
          const <String, Object?>{'id': 'x'},
        );

        expect(decoded, isA<BoundaryErr<String>>());
        final error = decoded as BoundaryErr<String>;
        expect(error.targetType, 'Lax');
        expect(error.violations.single.expected, 'String');
      },
    );

    test('accepts an erased entity whose key type parameter is nullable', () {
      final decoded = zfaDecodePrincipalKey<ZorphyEntityBase<Object?>, Object?>(
        KeyedDescriptor.instance,
        const <String, Object?>{'key': 'p1'},
      );
      expect(decoded, isA<BoundaryOk<Object?>>());
      expect((decoded as BoundaryOk<Object?>).value, 'p1');
    });

    test('decodes a null key when the descriptor key type is nullable', () {
      // The erased guard is vacuous for `K = Object?`, so a genuinely nullable
      // descriptor key must decode to a null BoundaryOk rather than be
      // rejected by the kernel; the descriptor is the validator.
      final decoded = zfaDecodePrincipalKey<ZorphyEntityBase<Object?>, Object?>(
        NullableKeyDescriptor.instance,
        const <String, Object?>{'key': null},
      );
      expect(decoded, isA<BoundaryOk<Object?>>());
      expect((decoded as BoundaryOk<Object?>).value, isNull);
    });
  });

  group('zfaDescriptorOutboxCodec', () {
    test('encodes the key through the descriptor and the patch through its own codec', () {
      final codec = zfaDescriptorOutboxCodec<SellerProduct, SellerProductKey>(
        SellerProductDescriptor.instance,
        patchFromWire: (wire) => BoundaryOk(SellerProductPatch(wire)),
      );
      const key = SellerProductKey(sellerId: 'acme', sku: 'A1');
      expect(codec.encodeKey(key), {
        '@key': <String, Object?>{'sellerId': 'acme', 'sku': 'A1'},
      });
      expect(
        codec.encodePatch(
          const SellerProductPatch(<String, Object?>{'title': 'Lamp'}),
        ),
        <String, Object?>{'title': 'Lamp'},
      );
      final decoded = codec.decodeKey(<String, Object?>{
        'sellerId': 'acme',
        'sku': 'A1',
      });
      expect((decoded as BoundaryOk<SellerProductKey>).value, key);
    });

    test('decodePatch delegates to the generated Patch.fromWire seam', () {
      final codec = zfaDescriptorOutboxCodec<Keyed, Object>(
        KeyedDescriptor.instance,
        patchFromWire: (wire) => BoundaryOk(KeyedPatch(wire)),
      );
      final decoded = codec.decodePatch(<String, Object?>{'label': 'A'});
      expect(
        (decoded as BoundaryOk<ZorphyPatch<Keyed>>).value.toWire(),
        <String, Object?>{'label': 'A'},
      );
    });

    test('answers a typed boundary error when a component is missing', () {
      final codec = zfaDescriptorOutboxCodec<SellerProduct, SellerProductKey>(
        SellerProductDescriptor.instance,
        patchFromWire: (wire) => BoundaryOk(SellerProductPatch(wire)),
      );
      // The descriptor validates each component, so a partial composite wire is
      // a violation at the missing component's own pointer.
      final decoded = codec.decodeKey(<String, Object?>{'sellerId': 'acme'});
      expect(decoded, isA<BoundaryErr<SellerProductKey>>());
      final error = decoded as BoundaryErr<SellerProductKey>;
      expect(error.targetType, 'SellerProduct');
      expect(error.violations.single.path, '/sku');
      expect(error.violations.single.code, 'missing_principal_key');
    });

    test('accepts an erased entity whose key type parameter is nullable', () {
      final codec =
          zfaDescriptorOutboxCodec<ZorphyEntityBase<Object?>, Object?>(
            KeyedDescriptor.instance,
            patchFromWire: (wire) => BoundaryOk(KeyedPatch(wire)),
          );
      final decoded = codec.decodeKey(const <String, Object?>{'key': 'p1'});
      expect(decoded, isA<BoundaryOk<Object?>>());
      expect((decoded as BoundaryOk<Object?>).value, 'p1');
    });
  });

  group('ZfaStore keys buckets by the canonical digest', () {
    ZfaStore keyedStore() => ZfaStore(
      registry: ZfaTypeRegistry(<ZorphyEntityDescriptor>[
        KeyedDescriptor.instance,
        SellerProductDescriptor.instance,
      ]),
    );

    test('two equal List keys from different instances share one entry', () {
      final store = keyedStore();
      store.upsert<Keyed>(
        KeyedDescriptor.instance,
        Keyed(key: <int>[1, 2], label: 'first'),
      );
      store.upsert<Keyed>(
        KeyedDescriptor.instance,
        Keyed(key: <int>[1, 2], label: 'second'),
      );
      expect(
        store.readAll<Keyed>(KeyedDescriptor.instance).single.label,
        'second',
        reason: 'an equal key is one row, and the later write wins it',
      );
      expect(
        store.read<Keyed>(KeyedDescriptor.instance, <int>[2, 1]),
        isNull,
        reason: 'list order is identity',
      );
    });

    test('an int key and the same-looking String key never collide', () {
      final store = keyedStore();
      store.upsert<Keyed>(
        KeyedDescriptor.instance,
        const Keyed(key: 1, label: 'int'),
      );
      store.upsert<Keyed>(
        KeyedDescriptor.instance,
        const Keyed(key: '1', label: 'string'),
      );
      expect(store.read<Keyed>(KeyedDescriptor.instance, 1)?.label, 'int');
      expect(store.read<Keyed>(KeyedDescriptor.instance, '1')?.label, 'string');
      expect(store.readAll<Keyed>(KeyedDescriptor.instance), hasLength(2));
    });

    test('patch and delete resolve a composite key structurally', () {
      final store = keyedStore();
      final descriptor = SellerProductDescriptor.instance;
      store.upsert<SellerProduct>(
        descriptor,
        const SellerProduct(
          key: <String, Object?>{'sellerId': 'acme', 'sku': 'A1'},
          title: 'Lamp',
        ),
      );
      final patched = store.patch<SellerProduct>(descriptor, <String, Object?>{
        'sku': 'A1',
        'sellerId': 'acme',
      }, const SellerProductPatch(<String, Object?>{'title': 'Shade'}));
      expect(patched?.title, 'Shade');
      expect(
        store.delete<SellerProduct>(descriptor, <String, Object?>{
          'sku': 'A1',
          'sellerId': 'acme',
        }),
        isTrue,
      );
      expect(store.readAll<SellerProduct>(descriptor), isEmpty);
    });
  });
}
