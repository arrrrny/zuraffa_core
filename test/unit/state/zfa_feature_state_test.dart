import 'package:test/test.dart';
import 'package:zuraffa_core/zuraffa_core.dart';

import '../store/fixtures.dart';
import '../../support/single_key_descriptor_doubles.dart';
import '../../support/zorphy_polymorphic_doubles.dart';

/// A [ZorphyPatch] double over [Product] whose [compose] actually merges the two
/// field maps. The shared [ProductPatch.compose] returns `next` unconditionally,
/// so a merge test built on it passes even when `PatchDraft.merge` drops the
/// current patch (ZFC-010 review finding 🟡). This double makes the test able to
/// fail on that regression.
final class _MergingProductPatch implements ZorphyPatch<Product> {
  const _MergingProductPatch(this.changes);

  final Map<String, Object?> changes;

  @override
  bool get isEmpty => changes.isEmpty;

  @override
  bool get isNotEmpty => !isEmpty;

  @override
  Set<String> get changedPaths => <String>{
    for (final key in changes.keys) '/$key',
  };

  @override
  Product apply(Product target) => Product(
    id: changes['id'] as String? ?? target.id,
    name: changes['name'] as String? ?? target.name,
    price: (changes['price'] as num?)?.toDouble() ?? target.price,
  );

  @override
  ZorphyPatch<Product> compose(covariant ZorphyPatch<Product> next) {
    if (next is! _MergingProductPatch) return next;
    return _MergingProductPatch(<String, Object?>{...changes, ...next.changes});
  }

  @override
  ZorphyPatch<Product> invert(Product before) =>
      const _MergingProductPatch(<String, Object?>{});

  @override
  Map<String, Object?> toWire() => changes;
}

/// A test-only entity whose principal key is an arbitrary [Object]. It pins the
/// raw-key invariant: an int key `1` and a String key `'1'` must NOT collide
/// (ZFC-010 review finding 🟠) — the bug a `.toString()` key produced.
final class _ObjectKeyed
    with ZorphyPolymorphicDoubles
    implements ZorphyEntityBase<Object> {
  const _ObjectKeyed(this.key);

  final Object key;
}

/// The reflection-free descriptor test double for [_ObjectKeyed].
final class _ObjectKeyedDescriptor
    with SingleKeyDescriptorDoubles<_ObjectKeyed>
    implements ZorphyEntityDescriptor<_ObjectKeyed> {
  const _ObjectKeyedDescriptor();

  @override
  String get typeName => 'ObjectKeyed';

  @override
  int get schemaVersion => 1;

  @override
  Map<String, Object?> Function(Map<String, Object?> _, int _)?
  get migrateWire => null;

  @override
  ZorphyDescriptorField<_ObjectKeyed, Object?> get principalKeyField =>
      ZorphyDescriptorField<_ObjectKeyed, Object?>(
        'key',
        (entity) => entity.key,
        (entity, value) => _ObjectKeyed(value as Object),
      );

  @override
  List<ZorphyDescriptorField<_ObjectKeyed, Object?>> get fields =>
      <ZorphyDescriptorField<_ObjectKeyed, Object?>>[principalKeyField];

  @override
  ZorphyPatch<_ObjectKeyed> diff(_ObjectKeyed previous, _ObjectKeyed next) =>
      throw UnimplementedError('not exercised');

  @override
  _ObjectKeyed applyPatch(
    _ObjectKeyed entity,
    ZorphyPatch<_ObjectKeyed> patch,
  ) => patch.apply(entity);

  @override
  Map<String, Object?> toWire(_ObjectKeyed entity) => <String, Object?>{
    'key': entity.key,
  };

  @override
  ZorphyBoundaryResult<_ObjectKeyed> fromWire(
    Map<String, Object?> raw, {
    ZorphyWireMode mode = ZorphyWireMode.tolerant,
  }) => BoundaryOk<_ObjectKeyed>(_ObjectKeyed(raw['key'] as Object));

  @override
  Object principalKeyOf(_ObjectKeyed entity) => entity.key;

  @override
  ZorphyDescriptorField<_ObjectKeyed, Object?>? fieldByPath(
    String jsonPointer,
  ) => principalKeyField;

  @override
  Set<String> conflictingPaths(
    ZorphyPatch<_ObjectKeyed> a,
    ZorphyPatch<_ObjectKeyed> b,
  ) => a.conflictingPaths(b);

  @override
  ZorphyPatch<_ObjectKeyed> composePatches(
    ZorphyPatch<_ObjectKeyed> base,
    ZorphyPatch<_ObjectKeyed> next,
  ) => base.compose(next);
}

void main() {
  group('ZfaFeatureState<T>', () {
    final descriptor = ProductDescriptor.instance;
    const product = Product(id: 'p1', name: 'Widget', price: 9.99);

    test('is normalized by the descriptor principal key', () {
      final state = ZfaFeatureState<Product>(descriptor: descriptor);
      state.put(
        product,
        AsyncSlice<Product>.ready(data: product, isRefreshing: false),
      );

      // Keyed by the principal key ('p1'), not by the whole entity.
      expect(state.sliceFor(product), isA<AsyncSliceReady<Product>>());
      expect(state.get('p1'), isA<AsyncSliceReady<Product>>());
      expect(state.keys, <Object>['p1']);
    });

    test('exposes the descriptor it keys through', () {
      final state = ZfaFeatureState<Product>(descriptor: descriptor);
      expect(state.descriptor, same(descriptor));
    });

    test(
      'distinct principal keys of different runtime types do not collide',
      () {
        final state = ZfaFeatureState<_ObjectKeyed>(
          descriptor: const _ObjectKeyedDescriptor(),
        );
        const intKey = _ObjectKeyed(1);
        const stringKey = _ObjectKeyed('1');
        state.put(
          intKey,
          AsyncSlice<_ObjectKeyed>.ready(data: intKey, isRefreshing: false),
        );
        state.put(stringKey, AsyncSlice<_ObjectKeyed>.loading());

        // `1` (int) and '1' (String) are distinct keys — no silent overwrite.
        expect(state.length, 2);
        expect(state.sliceFor(intKey), isA<AsyncSliceReady<_ObjectKeyed>>());
        expect(
          state.sliceFor(stringKey),
          isA<AsyncSliceLoading<_ObjectKeyed>>(),
        );
      },
    );

    test('a missing key reads as null', () {
      final state = ZfaFeatureState<Product>(descriptor: descriptor);
      expect(state.get('missing'), isNull);
      expect(
        state.sliceFor(const Product(id: 'x', name: 'n', price: 0)),
        isNull,
      );
    });

    test('structurally equal composite keys address one slice', () {
      final state = ZfaFeatureState<_ObjectKeyed>(
        descriptor: const _ObjectKeyedDescriptor(),
      );
      final first = _ObjectKeyed(<String, Object?>{
        'seller': 'acme',
        'sku': 'A1',
      });
      // The same identity from a second decode: a fresh, equal map instance.
      final second = _ObjectKeyed(<String, Object?>{
        'sku': 'A1',
        'seller': 'acme',
      });

      state.put(first, AsyncSlice<_ObjectKeyed>.loading());

      expect(state.sliceFor(second), isA<AsyncSliceLoading<_ObjectKeyed>>());
      expect(
        state.get(<String, Object?>{'seller': 'acme', 'sku': 'A1'}),
        isA<AsyncSliceLoading<_ObjectKeyed>>(),
      );
      expect(state.length, 1, reason: 'one identity, one slice');

      expect(
        state.remove(<String, Object?>{'sku': 'A1', 'seller': 'acme'}),
        isTrue,
      );
      expect(state.length, 0);
      expect(
        state.get(<String, Object?>{'seller': 'acme', 'sku': 'A1'}),
        isNull,
      );
    });

    test('a list key keeps its order and compares structurally', () {
      final state = ZfaFeatureState<_ObjectKeyed>(
        descriptor: const _ObjectKeyedDescriptor(),
      );
      state.put(
        _ObjectKeyed(<Object>[1, 2]),
        AsyncSlice<_ObjectKeyed>.loading(),
      );

      expect(state.get(<Object>[1, 2]), isA<AsyncSliceLoading<_ObjectKeyed>>());
      expect(state.get(<Object>[2, 1]), isNull);
    });

    test('a delimiter-bearing string key does not collide with its split', () {
      final state = ZfaFeatureState<_ObjectKeyed>(
        descriptor: const _ObjectKeyedDescriptor(),
      );
      final tricky = _ObjectKeyed(<String, Object?>{'a': 'x,"b":String:y'});
      final split = _ObjectKeyed(<String, Object?>{'a': 'x', 'b': 'y'});

      state.put(tricky, AsyncSlice<_ObjectKeyed>.loading());

      // The canonical text is injective: the embedded delimiters cannot
      // impersonate the two entries of `split`.
      expect(state.get(split.key), isNull);
      expect(state.get(tricky.key), isA<AsyncSliceLoading<_ObjectKeyed>>());
      expect(state.length, 1);

      final listTricky = _ObjectKeyed(<Object>['a,String:b']);
      final listSplit = _ObjectKeyed(<Object>['a', 'b']);
      state.put(listTricky, AsyncSlice<_ObjectKeyed>.loading());
      expect(state.get(listSplit.key), isNull);
      expect(state.get(listTricky.key), isA<AsyncSliceLoading<_ObjectKeyed>>());
      expect(state.length, 2);
    });

    test('a map key with a non-String key type canonicalizes by entry', () {
      final state = ZfaFeatureState<_ObjectKeyed>(
        descriptor: const _ObjectKeyedDescriptor(),
      );
      // `Map<Object, Object?>` is not a `Map<String, Object?>`, and its
      // toString order is insertion order: both maps are one identity.
      final first = _ObjectKeyed(<Object, Object?>{'b': 2, 'a': 1});
      final second = _ObjectKeyed(<Object, Object?>{'a': 1, 'b': 2});

      state.put(first, AsyncSlice<_ObjectKeyed>.loading());

      expect(state.sliceFor(second), isA<AsyncSliceLoading<_ObjectKeyed>>());
      expect(state.length, 1);
    });

    test('the keys iterable keeps the typed key, not the canonical text', () {
      final state = ZfaFeatureState<_ObjectKeyed>(
        descriptor: const _ObjectKeyedDescriptor(),
      );
      final key = <String, Object?>{'seller': 'acme', 'sku': 'A1'};
      state.put(_ObjectKeyed(key), AsyncSlice<_ObjectKeyed>.loading());

      expect(state.keys.single, key);
    });

    test('put replaces the slice for a key', () {
      final state = ZfaFeatureState<Product>(descriptor: descriptor);
      state.put(product, AsyncSlice<Product>.loading());
      state.put(
        product,
        AsyncSlice<Product>.failed(
          failure: AppFailure.storage(message: 'full'),
        ),
      );
      expect(state.get('p1'), isA<AsyncSliceFailed<Product>>());
      expect(state.length, 1);
    });

    test('remove drops a key and reports whether one was removed', () {
      final state = ZfaFeatureState<Product>(descriptor: descriptor);
      state.put(
        product,
        AsyncSlice<Product>.ready(data: product, isRefreshing: false),
      );
      expect(state.remove('p1'), isTrue);
      expect(state.remove('p1'), isFalse);
      expect(state.length, 0);
      // `remove` also drops the typed key. `length` reads `_byKey` alone, so a
      // `remove` that forgot `_typedKeys` still passed that assertion while
      // `keys` went on reporting a slice that no longer exists — which is the
      // mutant the sweep found on line 66. `keys` is the observable that line
      // drives, so it is what the test has to name.
      expect(
        state.keys,
        isEmpty,
        reason: 'remove must forget the typed key, or keys resurrects it',
      );
    });

    test('two entities with distinct principal keys coexist', () {
      final state = ZfaFeatureState<Product>(descriptor: descriptor);
      const a = Product(id: 'a', name: 'A', price: 1);
      const b = Product(id: 'b', name: 'B', price: 2);
      state.put(a, AsyncSlice<Product>.ready(data: a, isRefreshing: false));
      state.put(b, AsyncSlice<Product>.ready(data: b, isRefreshing: false));
      expect(state.length, 2);
      expect(state.keys, containsAll(<String>['a', 'b']));
    });
  });

  group('PatchDraft<T>', () {
    test('an empty draft carries no patch', () {
      final draft = PatchDraft<Product>();
      expect(draft.isEmpty, isTrue);
      expect(draft.patch, isNull);
      expect(draft.patch?.toWire(), isNull);
    });

    test('wraps a patch and renders its wire form', () {
      final draft = PatchDraft<Product>(
        initial: const ProductPatch(<String, Object?>{'name': 'New'}),
      );
      expect(draft.isEmpty, isFalse);
      expect(draft.patch?.toWire(), <String, Object?>{'name': 'New'});
    });

    test('merge composes a patch onto the draft', () {
      final draft = PatchDraft<Product>(
        initial: const _MergingProductPatch(<String, Object?>{'name': 'New'}),
      );
      final merged = draft.merge(
        const _MergingProductPatch(<String, Object?>{'price': 19.99}),
      );
      // Both the current and the next patch survive the compose — the test
      // fails if `merge` drops the current patch.
      expect(merged.patch?.toWire(), <String, Object?>{
        'name': 'New',
        'price': 19.99,
      });
      // The original draft is untouched (value semantics).
      expect(draft.patch?.toWire(), <String, Object?>{'name': 'New'});
    });

    test('merge onto an empty draft adopts the patch', () {
      final draft = PatchDraft<Product>();
      final merged = draft.merge(
        const ProductPatch(<String, Object?>{'name': 'Solo'}),
      );
      expect(merged.patch?.toWire(), <String, Object?>{'name': 'Solo'});
    });
  });

  group('ZfaFeatureState key canonicalization (#693)', () {
    test('a Set key is canonical: order does not create a second slice', () {
      final state = ZfaFeatureState<_ObjectKeyed>(
        descriptor: const _ObjectKeyedDescriptor(),
      );
      state.put(
        _ObjectKeyed(<String>{'a', 'b'}),
        AsyncSlice<_ObjectKeyed>.loading(),
      );
      expect(
        state.get(<String>{'b', 'a'}),
        isA<AsyncSliceLoading<_ObjectKeyed>>(),
      );
      expect(state.length, 1);
    });

    test('a DateTime key canonicalizes to the instant, so a zone equivalent addresses the same slice', () {
      final state = ZfaFeatureState<_ObjectKeyed>(
        descriptor: const _ObjectKeyedDescriptor(),
      );
      final utc = DateTime.utc(2020, 1, 1, 0, 0);
      state.put(_ObjectKeyed(utc), AsyncSlice<_ObjectKeyed>.loading());
      expect(
        state.get(utc.toLocal()),
        isA<AsyncSliceLoading<_ObjectKeyed>>(),
        reason: 'an equal instant in another zone is the same key',
      );
      expect(state.length, 1);
    });

    test('a -0.0 key equals a 0.0 key', () {
      final state = ZfaFeatureState<_ObjectKeyed>(
        descriptor: const _ObjectKeyedDescriptor(),
      );
      state.put(_ObjectKeyed(-0.0), AsyncSlice<_ObjectKeyed>.loading());
      expect(state.get(0.0), isA<AsyncSliceLoading<_ObjectKeyed>>());
      expect(state.length, 1);
    });

    test(
      'a moderately deep nested key still resolves (under the depth guard)',
      () {
        final state = ZfaFeatureState<_ObjectKeyed>(
          descriptor: const _ObjectKeyedDescriptor(),
        );
        var deep = <Object?>[];
        for (var i = 0; i < 20; i++) {
          deep = <Object?>[deep];
        }
        state.put(_ObjectKeyed(deep), AsyncSlice<_ObjectKeyed>.loading());
        expect(state.get(deep), isA<AsyncSliceLoading<_ObjectKeyed>>());
      },
    );

    test('a cyclic key fails closed instead of recursing forever', () {
      final state = ZfaFeatureState<_ObjectKeyed>(
        descriptor: const _ObjectKeyedDescriptor(),
      );
      final cyclic = <String, Object?>{};
      cyclic['self'] = cyclic;
      expect(
        () =>
            state.put(_ObjectKeyed(cyclic), AsyncSlice<_ObjectKeyed>.loading()),
        throwsStateError,
      );
    });

    test('an over-deep key fails closed instead of recursing unboundedly', () {
      final state = ZfaFeatureState<_ObjectKeyed>(
        descriptor: const _ObjectKeyedDescriptor(),
      );
      var deep = <Object?>[];
      for (var i = 0; i < 200; i++) {
        deep = <Object?>[deep];
      }
      expect(
        () => state.put(_ObjectKeyed(deep), AsyncSlice<_ObjectKeyed>.loading()),
        throwsStateError,
      );
    });
  });
}
