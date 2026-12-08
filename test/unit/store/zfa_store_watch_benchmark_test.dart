import 'package:test/test.dart';
import 'package:zuraffa_core/zuraffa_core.dart';
import 'package:zorphy_annotation/zorphy_annotation.dart';

import 'fixtures.dart';

/// The workload the issue names: 10⁵ entities in the store, a screen bound to a
/// single [ZfaDocument], and a refresh pipeline patching other keys at 10³
/// patches/s. The proof is a COUNT, not a wall-clock guess: the document's
/// node must recompute once per patch to its own key and never for a patch to
/// another key. The measured rate is printed as evidence and asserted only
/// against a floor 100× below the target, so a busy shared runner reports the
/// measurement instead of flaking red.
const int _entityCount = 100000;
const int _patchCount = 1000;
const String _watchedKey = 'k-500';

void main() {
  final owner = Object();

  test('10⁵ entities, 10³ patches/s: a document recomputes once for its own '
      'key and never for another', () {
    final store = ZfaStore(
      registry: ZfaTypeRegistry(<ZorphyEntityDescriptor>[
        ProductDescriptor.instance,
      ]),
      owner: owner,
    );

    final seedStarted = DateTime.now();
    for (var i = 0; i < _entityCount; i++) {
      store.upsert<Product>(
        ProductDescriptor.instance,
        Product(id: 'k-$i', name: 'n$i', price: 1),
      );
    }
    final seedElapsed = DateTime.now().difference(seedStarted);

    final document = store.document<Product>(
      ProductDescriptor.instance,
      _watchedKey,
    );
    var recomputes = 0;
    ZfaEffect(owner, () {
      document.value;
      recomputes++;
    });
    expect(recomputes, 1, reason: 'the initial evaluation');

    // A refresh pipeline touching OTHER sellers' keys: 10³ patches, no
    // recompute of the bound screen.
    final foreignStarted = DateTime.now();
    for (var i = 0; i < _patchCount; i++) {
      store.patch<Product>(
        ProductDescriptor.instance,
        'k-${i + 20000}',
        ProductPatch(<String, Object?>{'price': (i + 2).toDouble()}),
      );
    }
    final foreignElapsed = DateTime.now().difference(foreignStarted);
    expect(
      recomputes,
      1,
      reason: '$_patchCount patches of other keys must recompute nothing',
    );

    // The same pipeline patching the key the screen is bound to: exactly one
    // recompute per patch.
    final ownStarted = DateTime.now();
    for (var i = 0; i < _patchCount; i++) {
      store.patch<Product>(
        ProductDescriptor.instance,
        _watchedKey,
        ProductPatch(<String, Object?>{'price': (i + 2).toDouble()}),
      );
    }
    final ownElapsed = DateTime.now().difference(ownStarted);
    expect(recomputes, 1 + _patchCount);
    expect(document.value?.price, _patchCount + 1);

    final ownRate = _patchCount / ownElapsed.inMicroseconds * 1000000;
    final foreignRate = _patchCount / foreignElapsed.inMicroseconds * 1000000;
    // ignore: avoid_print
    print(
      'benchmark: $_entityCount entities seeded in ${seedElapsed.inMilliseconds}'
      ' ms; $_patchCount foreign-key patches at ${foreignRate.toStringAsFixed(0)}'
      ' patches/s (recomputes: 0); $_patchCount own-key patches at '
      '${ownRate.toStringAsFixed(0)} patches/s (recomputes: 1 per patch)',
    );
    expect(
      ownElapsed,
      lessThan(const Duration(seconds: 5)),
      reason: 'the target rate is 10³ patches/s; the asserted floor is 200/s',
    );
    expect(
      store.read<Product>(ProductDescriptor.instance, _watchedKey)?.price,
      _patchCount + 1,
    );
  });
}
