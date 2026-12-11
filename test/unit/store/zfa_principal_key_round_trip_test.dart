import 'dart:async';
import 'dart:convert';

import 'package:test/test.dart';
import 'package:zuraffa_core/zuraffa_core.dart';
import 'package:zorphy_annotation/zorphy_annotation.dart';

import 'composite_key_fixtures.dart';

/// Decodes a [SellerProduct] patch from its wire map — the test double for a
/// generated `<Entity>Patch.fromWire` the link boundary requires.
ZorphyPatch<SellerProduct> _decodeSellerProduct(Map<String, Object?> wire) =>
    SellerProductPatch(Map<String, Object?>.from(wire));

void main() {
  final descriptor = SellerProductDescriptor.instance;

  /// The composite key, built fresh per call so every step of the round-trip
  /// addresses the row through a DIFFERENT object instance — the only thing
  /// shared is identity, which is what this test is about.
  Map<String, Object?> compositeKey() => <String, Object?>{
    'sellerId': 'acme',
    'sku': 'A1',
  };

  SellerProduct product() => SellerProduct(key: compositeKey(), title: 'Lamp');

  ZfaStore newStore() =>
      ZfaStore(registry: ZfaTypeRegistry(<ZorphyEntityDescriptor>[descriptor]));

  test('a composite (sellerId, sku) key round-trips store → adapter → outbox → '
      'link → replica store on one digest (#150)', () async {
    final origin = newStore();
    final adapter = InMemoryZfaStore<SellerProduct>(
      store: origin,
      descriptor: descriptor,
    );

    // ── store + adapter ────────────────────────────────────────────────
    final written = await adapter.upsert(product());
    expect(written.isOk, isTrue);
    final storeDigest = zfaPrincipalKeyDigest(descriptor, compositeKey());
    expect(
      origin.read<SellerProduct>(descriptor, compositeKey()),
      isNotNull,
      reason: 'the store resolves the row through a fresh equal key map',
    );

    // ── outbox ────────────────────────────────────────────────────────
    final storage = InMemoryOutboxStorage();
    final codec = zfaDescriptorOutboxCodec<SellerProduct, SellerProductKey>(
      descriptor,
      patchFromWire: (wire) => BoundaryOk(SellerProductPatch(wire)),
    );
    final outbox = ZfaSyncOutbox<SellerProduct, SellerProductKey>(
      storage: storage,
      codec: codec,
      createdAtMillis: () => 1,
    );
    await outbox.enqueue(
      const SellerProductKey(sellerId: 'acme', sku: 'A1'),
      const SellerProductPatch(<String, Object?>{'title': 'Shade'}),
      requestId: 'req-1',
    );

    // The queued entry persisted under a JSON hop, which is what a backend
    // does: the digest must survive it or the replica addresses another row.
    final persisted = (jsonDecode(
      jsonEncode((await storage.readPending()).single.toWire()),
    ) as Map).cast<String, Object?>();
    final entry = zfaDecodeOutboxEntry(persisted).valueOrNull!;
    expect(
      zfaPrincipalKeyWireDigest(entry.entityKeyWire),
      storeDigest,
      reason: 'the outbox key wire is the same identity as the store row',
    );

    // ── link ──────────────────────────────────────────────────────────
    final received = <ZorphyPatch<SellerProduct>>[];
    final arrived = Completer<void>();
    final link = InMemoryZfaLink<SellerProduct>(_decodeSellerProduct);
    link.patches.listen((patch) {
      received.add(patch);
      if (!arrived.isCompleted) arrived.complete();
    });
    await link.send(
      SellerProductPatch(<String, Object?>{
        'key': compositeKey(),
        'title': 'Shade',
      }),
    );
    await arrived.future.timeout(const Duration(seconds: 5));
    await link.close();

    // ── replica store ─────────────────────────────────────────────────
    final replica = newStore();
    final replicaAdapter = InMemoryZfaStore<SellerProduct>(
      store: replica,
      descriptor: descriptor,
    );
    final applied = received.single.apply(product());
    await replicaAdapter.upsert(applied);

    // The replica addresses the applied row by the SAME digest the origin
    // wrote, computed from the key the frame carried — no re-derivation
    // through the origin.
    final replicaDigest = zfaPrincipalKeyDigest(
      descriptor,
      descriptor.zfaPrincipalKeyOf(applied),
    );
    expect(replicaDigest, storeDigest);
    expect(
      replica.read<SellerProduct>(descriptor, compositeKey())?.title,
      'Shade',
    );

    // And the key the outbox would hand a consumer decodes back to a key
    // that digests to the same identity — the whole pipeline is one digest.
    final decoded = codec.decodeKey(entry.entityKeyWire);
    final decodedKey = (decoded as BoundaryOk<SellerProductKey>).value;
    expect(zfaPrincipalKeyDigest(descriptor, decodedKey), storeDigest);
  });

  test('the outbox keeps two keys that print alike in two entryIds', () async {
    final storage = InMemoryOutboxStorage();
    final outbox = ZfaSyncOutbox<Keyed, Object>(
      storage: storage,
      codec: zfaDescriptorOutboxCodec<Keyed, Object>(
        KeyedDescriptor.instance,
        patchFromWire: (wire) => BoundaryOk(KeyedPatch(wire)),
      ),
      createdAtMillis: () => 1,
    );
    await outbox.enqueue(
      1,
      const KeyedPatch(<String, Object?>{'label': 'int'}),
      requestId: 'req',
    );
    await outbox.enqueue(
      '1',
      const KeyedPatch(<String, Object?>{'label': 'string'}),
      requestId: 'req',
    );
    final pending = await storage.readPending();
    expect(pending, hasLength(2));
    expect(
      pending.map((entry) => entry.entryId).toSet(),
      hasLength(2),
      reason: 'an int key and the same-looking String key are two rows',
    );
  });
}
