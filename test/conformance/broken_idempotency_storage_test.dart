import 'package:test/test.dart';
import 'package:zuraffa_core/durable.dart';
import 'package:zuraffa_core/testing.dart';

import 'support.dart';

void main() {
  group('the idempotency suite rejects broken backends', () {
    test('a backend that drops every write is rejected', () async {
      final recorder = RecordingHarness();
      await recorder.run(
        () => runIdempotencyStorageConformanceSuite<void>(
          harness: recorder.harness,
          openHandle: _DroppingWrites.new,
        ),
      );
      expect(recorder.failed, isNotEmpty);
      // Every test that depends on a stored entry must fail; only the
      // unknown-key floor (nothing stored is nothing read) may pass.
      expect(
        recorder.failed,
        containsAll(<String>[
          'a written entry reads back with every field intact',
          'write replaces an entry in place under the same key',
          'remove deletes a present key and is a no-op for an absent one',
          'keys lists every key actually held',
        ]),
      );
      expect(recorder.passed, <String>[
        'reads null for an unknown key and lists no keys',
      ]);
    });

    test('a backend that loses the envelope on read is rejected', () async {
      final recorder = RecordingHarness();
      await recorder.run(
        () => runIdempotencyStorageConformanceSuite<void>(
          harness: recorder.harness,
          openHandle: _LosingEnvelope.new,
        ),
      );
      expect(recorder.failed, isNotEmpty);
    });

    test('a backend that ignores remove is rejected', () async {
      final recorder = RecordingHarness();
      await recorder.run(
        () => runIdempotencyStorageConformanceSuite<void>(
          harness: recorder.harness,
          openHandle: _IgnoringRemove.new,
        ),
      );
      expect(recorder.failed, isNotEmpty);
    });

    test('a backend that invents keys is rejected', () async {
      final recorder = RecordingHarness();
      await recorder.run(
        () => runIdempotencyStorageConformanceSuite<void>(
          harness: recorder.harness,
          openHandle: _InventingKeys.new,
        ),
      );
      expect(recorder.failed, isNotEmpty);
    });
  });
}

final class _DroppingWrites implements ZfaIdempotencyStorage {
  @override
  ZfaIdempotencyEntry? read(String key) => null;

  @override
  void write(ZfaIdempotencyEntry entry) {}

  @override
  void remove(String key) {}

  @override
  List<String> keys() => const <String>[];
}

final class _LosingEnvelope implements ZfaIdempotencyStorage {
  final _real = InMemoryZfaIdempotencyStorage();

  @override
  ZfaIdempotencyEntry? read(String key) {
    final entry = _real.read(key);
    if (entry == null) return null;
    return ZfaIdempotencyEntry(
      key: entry.key,
      state: entry.state,
      replaySafe: entry.replaySafe,
      owner: entry.owner,
      leaseExpiresAt: entry.leaseExpiresAt,
    );
  }

  @override
  void write(ZfaIdempotencyEntry entry) => _real.write(entry);

  @override
  void remove(String key) => _real.remove(key);

  @override
  List<String> keys() => _real.keys();
}

final class _IgnoringRemove implements ZfaIdempotencyStorage {
  final _real = InMemoryZfaIdempotencyStorage();

  @override
  ZfaIdempotencyEntry? read(String key) => _real.read(key);

  @override
  void write(ZfaIdempotencyEntry entry) => _real.write(entry);

  @override
  void remove(String key) {}

  @override
  List<String> keys() => _real.keys();
}

final class _InventingKeys implements ZfaIdempotencyStorage {
  final _real = InMemoryZfaIdempotencyStorage();

  @override
  ZfaIdempotencyEntry? read(String key) => _real.read(key);

  @override
  void write(ZfaIdempotencyEntry entry) => _real.write(entry);

  @override
  void remove(String key) => _real.remove(key);

  @override
  List<String> keys() => <String>[..._real.keys(), 'ghost'];
}
