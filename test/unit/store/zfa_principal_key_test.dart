import 'dart:convert';
import 'dart:typed_data';

import 'package:test/test.dart';
import 'package:zuraffa_core/zuraffa_core.dart';
import 'package:zorphy_annotation/zorphy_annotation.dart';

import 'composite_key_fixtures.dart';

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

    test('keeps a scalar and a same-shaped composite on distinct wires', () {
      // The ambiguity the envelope exists for: on Keyed the key field IS
      // `key`, so without a shape marker `'x'` and `{'key': 'x'}` encode to
      // the same map and address one row.
      final scalar = zfaEncodePrincipalKey(KeyedDescriptor.instance, 'x');
      final composite = zfaEncodePrincipalKey(KeyedDescriptor.instance, {
        'key': 'x',
      });
      expect(scalar, <String, Object?>{'key': 'x'});
      expect(composite, <String, Object?>{
        '@key': <String, Object?>{'key': 'x'},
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
  });

  group('zfaPrincipalKeyDigest', () {
    test('is the canonical text of the encoded key, never a hashCode', () {
      final digest = zfaPrincipalKeyDigest(KeyedDescriptor.instance, 'p1');
      expect(digest, 'm{"key":s"p1"}');
      expect(digest, isNot('p1'.hashCode.toString()));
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
    test('unwraps a scalar key from its single-field wire', () {
      final decoded = zfaDecodePrincipalKey(KeyedDescriptor.instance, {
        'key': 'p1',
      });
      expect(decoded, isA<BoundaryOk<Object>>());
      expect((decoded as BoundaryOk<Object>).value, 'p1');
    });

    test('answers the composite map for a multi-component wire', () {
      final decoded = zfaDecodePrincipalKey(SellerProductDescriptor.instance, {
        'sellerId': 'acme',
        'sku': 'A1',
      });
      expect((decoded as BoundaryOk<Object>).value, <String, Object?>{
        'sellerId': 'acme',
        'sku': 'A1',
      });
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
      'a single-entry wire NOT named after the key field is a composite',
      () {
        // `length == 1` alone must not make a composite a scalar: only the
        // descriptor's own field name unwraps.
        final decoded = zfaDecodePrincipalKey(
          SellerProductDescriptor.instance,
          {'sellerId': 'acme'},
        );
        expect((decoded as BoundaryOk<Object>).value, <String, Object?>{
          'sellerId': 'acme',
        });
      },
    );

    test(
      'a wire carrying the key field among other components is a composite',
      () {
        final decoded = zfaDecodePrincipalKey(KeyedDescriptor.instance, {
          'key': 'p1',
          'extra': 1,
        });
        expect((decoded as BoundaryOk<Object>).value, <String, Object?>{
          'key': 'p1',
          'extra': 1,
        });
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
      expect(empty.violations.single.actual, 'absent');
    });

    test('is a violation for a single field holding null', () {
      final nullKey = zfaDecodePrincipalKey(KeyedDescriptor.instance, {
        'key': null,
      });
      expect(nullKey, isA<BoundaryErr<Object>>());
      final violation = (nullKey as BoundaryErr<Object>).violations.single;
      expect(violation.path, '/key');
      expect(violation.expected, 'a non-null principal key');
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
  });

  group('zfaDescriptorOutboxCodec', () {
    test('encodes the key through the descriptor and the patch through its own codec', () {
      final codec =
          zfaDescriptorOutboxCodec<SellerProduct, Map<String, Object?>>(
            SellerProductDescriptor.instance,
            patchFromWire: (wire) => BoundaryOk(SellerProductPatch(wire)),
          );
      expect(codec.encodeKey(<String, Object?>{'sellerId': 'acme'}), {
        '@key': <String, Object?>{'sellerId': 'acme'},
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
      expect((decoded as BoundaryOk<Map<String, Object?>>).value, {
        'sellerId': 'acme',
        'sku': 'A1',
      });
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

    test('a supplied keyFromWire replaces the default decode', () {
      final codec =
          zfaDescriptorOutboxCodec<SellerProduct, Map<String, Object?>>(
            SellerProductDescriptor.instance,
            patchFromWire: (wire) => BoundaryOk(SellerProductPatch(wire)),
            keyFromWire: (wire) =>
                BoundaryOk(<String, Object?>{'custom': wire['sellerId']}),
          );
      final decoded = codec.decodeKey(<String, Object?>{'sellerId': 'acme'});
      expect((decoded as BoundaryOk<Map<String, Object?>>).value, {
        'custom': 'acme',
      });
    });

    test('answers a typed boundary error when the wire is not a key of K', () {
      final codec =
          zfaDescriptorOutboxCodec<SellerProduct, Map<String, Object?>>(
            SellerProductDescriptor.instance,
            patchFromWire: (wire) => BoundaryOk(SellerProductPatch(wire)),
          );
      // A scalar-shaped wire decodes to a `String`, which is not the
      // composite `Map<String, Object?>` key type K.
      final decoded = codec.decodeKey(<String, Object?>{'key': 'scalar'});
      expect(decoded, isA<BoundaryErr<Map<String, Object?>>>());
      final error = decoded as BoundaryErr<Map<String, Object?>>;
      expect(error.targetType, 'SellerProduct');
      expect(error.violations.single.path, '');
      expect(error.violations.single.expected, 'Map<String, Object?>');
      expect(error.violations.single.actual, isNotEmpty);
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
