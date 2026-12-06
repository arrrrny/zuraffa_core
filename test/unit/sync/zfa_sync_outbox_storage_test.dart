import 'package:test/test.dart';
import 'package:zuraffa_core/zuraffa_core.dart';
import 'package:zorphy_annotation/zorphy_annotation.dart';

/// A test-only entity standing in for a generated `@ZorphyEntity`.
final class Doc implements ZorphyEntityBase<String> {
  const Doc({required this.id, required this.title, required this.body});

  final String id;
  final String title;
  final String body;

  @override
  bool operator ==(Object other) =>
      other is Doc &&
      other.id == id &&
      other.title == title &&
      other.body == body;

  @override
  int get hashCode => Object.hash(id, title, body);

  @override
  String toString() => 'Doc($id, $title, $body)';
}

/// A patch over [Doc] whose `compose` merges the change maps.
final class DocPatch implements ZorphyPatch<Doc> {
  const DocPatch(this.changes);

  final Map<String, Object?> changes;

  @override
  bool get isEmpty => changes.isEmpty;

  @override
  bool get isNotEmpty => !isEmpty;

  @override
  Doc apply(Doc target) => Doc(
    id: changes['id'] as String? ?? target.id,
    title: changes['title'] as String? ?? target.title,
    body: changes['body'] as String? ?? target.body,
  );

  @override
  ZorphyPatch<Doc> compose(covariant ZorphyPatch<Doc> next) {
    final other = next as DocPatch;
    return DocPatch(<String, Object?>{...changes, ...other.changes});
  }

  @override
  ZorphyPatch<Doc> invert(Doc before) => const DocPatch(<String, Object?>{});

  @override
  Map<String, Object?> toWire() => changes;
}

/// A codec that round-trips a [DocPatch] through its wire map (ZFC-023).
final class DocCodec implements ZfaOutboxCodec<Doc, String> {
  const DocCodec();

  @override
  Map<String, Object?> encodePatch(ZorphyPatch<Doc> patch) =>
      Map<String, Object?>.from(patch.toWire());

  @override
  ZorphyPatch<Doc> decodePatch(Map<String, Object?> raw) =>
      DocPatch(Map<String, Object?>.from(raw));
}

void main() {
  group('ZfaOutboxCodec round-trips composition (ZFC-023)', () {
    test('encode then decode reproduces the composed wire', () {
      const codec = DocCodec();
      final composed = const DocPatch(<String, Object?>{
        'title': 'A',
      }).compose(const DocPatch(<String, Object?>{'body': 'B'}));

      final decoded = codec.decodePatch(codec.encodePatch(composed));

      expect(decoded.toWire(), <String, Object?>{'title': 'A', 'body': 'B'});
    });
  });

  group('ZfaSyncOutbox tombstoning (ZFC-023)', () {
    test('a delivered key is tombstoned, not erased', () {
      final storage = InMemoryZfaOutboxStorage<Doc, String>();
      final outbox = ZfaSyncOutbox<Doc, String>(storage: storage);
      outbox.enqueue('d1', const DocPatch(<String, Object?>{'title': 'A'}));

      outbox.flush(const <String, ZorphyPatch<Doc>>{});

      expect(outbox.isEmpty, isTrue);
      expect(outbox.tombstones, <String>{'d1'});
    });

    test(
      'a reopen over the same storage cannot resurrect a delivered edit',
      () {
        final storage = InMemoryZfaOutboxStorage<Doc, String>();
        final first = ZfaSyncOutbox<Doc, String>(storage: storage);
        first.enqueue('d1', const DocPatch(<String, Object?>{'title': 'A'}));
        first.flush(const <String, ZorphyPatch<Doc>>{});

        final reopened = ZfaSyncOutbox<Doc, String>(storage: storage);

        expect(reopened.pendingCount, 0);
        expect(reopened.tombstones, <String>{'d1'});
      },
    );

    test('compactDelivered clears the tombstones and returns them', () {
      final storage = InMemoryZfaOutboxStorage<Doc, String>();
      final outbox = ZfaSyncOutbox<Doc, String>(storage: storage);
      outbox.enqueue('d1', const DocPatch(<String, Object?>{'title': 'A'}));
      outbox.flush(const <String, ZorphyPatch<Doc>>{});

      final cleared = outbox.compactDelivered();

      expect(cleared, <String>{'d1'});
      expect(outbox.tombstones, isEmpty);
    });

    test('a conflicting flush keeps the queue and writes no tombstone', () {
      final storage = InMemoryZfaOutboxStorage<Doc, String>();
      final outbox = ZfaSyncOutbox<Doc, String>(storage: storage);
      outbox.enqueue('d1', const DocPatch(<String, Object?>{'title': 'L'}));

      final flushed = outbox.flush(<String, ZorphyPatch<Doc>>{
        'd1': const DocPatch(<String, Object?>{'title': 'R'}),
      });

      expect(flushed, isA<Err<Map<String, ZorphyPatch<Doc>>, AppFailure>>());
      expect(outbox.pendingCount, 1);
      expect(outbox.tombstones, isEmpty);
    });

    test('an unsynced edit survives a reopen over the same storage', () {
      final storage = InMemoryZfaOutboxStorage<Doc, String>();
      final first = ZfaSyncOutbox<Doc, String>(storage: storage);
      first.enqueue('d1', const DocPatch(<String, Object?>{'title': 'A'}));

      final reopened = ZfaSyncOutbox<Doc, String>(storage: storage);

      expect(reopened.pendingKeys, <String>['d1']);
      final merged = reopened
          .flush(const <String, ZorphyPatch<Doc>>{})
          .fold((m) => m, (_) => <String, ZorphyPatch<Doc>>{});
      expect(merged['d1']!.toWire(), <String, Object?>{'title': 'A'});
    });
  });

  group('InMemoryZfaOutboxStorage snapshots', () {
    test('readPending and readTombstones are unmodifiable', () {
      final storage = InMemoryZfaOutboxStorage<Doc, String>();
      storage.writePending(<String, ZorphyPatch<Doc>>{
        'd1': const DocPatch(<String, Object?>{'title': 'A'}),
      });
      storage.writeTombstones(<String>{'d1'});

      expect(() => storage.readPending().clear(), throwsUnsupportedError);
      expect(() => storage.readTombstones().add('d2'), throwsUnsupportedError);
    });
  });
}
