import 'package:test/test.dart';
import 'package:zuraffa_core/durable.dart';
import 'package:zuraffa_core/testing.dart';
import 'package:zorphy_annotation/zorphy_annotation.dart';

import 'support.dart';

void main() {
  group('the outbox suite rejects broken backends', () {
    test('a backend that drops the queue is rejected', () async {
      final recorder = RecordingHarness();
      await recorder.run(
        () => runOutboxStorageConformanceSuite<void, Doc, String>(
          harness: recorder.harness,
          openHandle: _DroppingQueue.new,
          key: (index) => 'doc-$index',
        ),
      );
      expect(
        recorder.failed,
        contains('writePending stores the queue and readPending returns it'),
      );
    });

    test('a backend that merges instead of replacing is rejected', () async {
      final recorder = RecordingHarness();
      await recorder.run(
        () => runOutboxStorageConformanceSuite<void, Doc, String>(
          harness: recorder.harness,
          openHandle: _MergingQueue.new,
          key: (index) => 'doc-$index',
        ),
      );
      expect(
        recorder.failed,
        contains('writePending replaces the whole queue rather than merging'),
      );
    });

    test('a backend that drops tombstones is rejected', () async {
      final recorder = RecordingHarness();
      await recorder.run(
        () => runOutboxStorageConformanceSuite<void, Doc, String>(
          harness: recorder.harness,
          openHandle: _DroppingTombstones.new,
          key: (index) => 'doc-$index',
        ),
      );
      expect(
        recorder.failed,
        contains(
          'writeTombstones stores the set and readTombstones returns it',
        ),
      );
    });

    test(
      'a backend that leaks the queue into the tombstones is rejected',
      () async {
        final recorder = RecordingHarness();
        await recorder.run(
          () => runOutboxStorageConformanceSuite<void, Doc, String>(
            harness: recorder.harness,
            openHandle: _LeakingQueueIntoTombstones.new,
            key: (index) => 'doc-$index',
          ),
        );
        expect(
          recorder.failed,
          contains('writing the queue leaves the tombstones untouched'),
        );
      },
    );

    test('a backend that corrupts a stored patch is rejected', () async {
      final recorder = RecordingHarness();
      await recorder.run(
        () => runOutboxStorageConformanceSuite<void, Doc, String>(
          harness: recorder.harness,
          openHandle: _CorruptingPatches.new,
          key: (index) => 'doc-$index',
        ),
      );
      expect(
        recorder.failed,
        contains('writePending stores the queue and readPending returns it'),
      );
    });
  });
}

final class _DroppingQueue implements ZfaOutboxStorage<Doc, String> {
  @override
  Map<String, ZorphyPatch<Doc>> readPending() =>
      const <String, ZorphyPatch<Doc>>{};

  @override
  void writePending(Map<String, ZorphyPatch<Doc>> pending) {}

  @override
  Set<String> readTombstones() => const <String>{};

  @override
  void writeTombstones(Set<String> tombstones) {}
}

final class _MergingQueue implements ZfaOutboxStorage<Doc, String> {
  final _real = InMemoryZfaOutboxStorage<Doc, String>();

  @override
  Map<String, ZorphyPatch<Doc>> readPending() => _real.readPending();

  @override
  void writePending(Map<String, ZorphyPatch<Doc>> pending) {
    _real.writePending(<String, ZorphyPatch<Doc>>{
      ..._real.readPending(),
      ...pending,
    });
  }

  @override
  Set<String> readTombstones() => _real.readTombstones();

  @override
  void writeTombstones(Set<String> tombstones) =>
      _real.writeTombstones(tombstones);
}

final class _DroppingTombstones implements ZfaOutboxStorage<Doc, String> {
  final _real = InMemoryZfaOutboxStorage<Doc, String>();

  @override
  Map<String, ZorphyPatch<Doc>> readPending() => _real.readPending();

  @override
  void writePending(Map<String, ZorphyPatch<Doc>> pending) =>
      _real.writePending(pending);

  @override
  Set<String> readTombstones() => const <String>{};

  @override
  void writeTombstones(Set<String> tombstones) {}
}

final class _LeakingQueueIntoTombstones
    implements ZfaOutboxStorage<Doc, String> {
  final _real = InMemoryZfaOutboxStorage<Doc, String>();

  @override
  Map<String, ZorphyPatch<Doc>> readPending() => _real.readPending();

  @override
  void writePending(Map<String, ZorphyPatch<Doc>> pending) {
    _real.writePending(pending);
    _real.writeTombstones(<String>{..._real.readTombstones(), ...pending.keys});
  }

  @override
  Set<String> readTombstones() => _real.readTombstones();

  @override
  void writeTombstones(Set<String> tombstones) =>
      _real.writeTombstones(tombstones);
}

final class _CorruptingPatches implements ZfaOutboxStorage<Doc, String> {
  final _real = InMemoryZfaOutboxStorage<Doc, String>();

  @override
  Map<String, ZorphyPatch<Doc>> readPending() => <String, ZorphyPatch<Doc>>{
    for (final entry in _real.readPending().entries)
      entry.key: _ScrambledPatch(),
  };

  @override
  void writePending(Map<String, ZorphyPatch<Doc>> pending) =>
      _real.writePending(pending);

  @override
  Set<String> readTombstones() => _real.readTombstones();

  @override
  void writeTombstones(Set<String> tombstones) =>
      _real.writeTombstones(tombstones);
}

final class _ScrambledPatch implements ZorphyPatch<Doc> {
  @override
  bool get isEmpty => false;

  @override
  bool get isNotEmpty => true;

  @override
  Doc apply(Doc target) => target;

  @override
  ZorphyPatch<Doc> compose(covariant ZorphyPatch<Doc> next) => next;

  @override
  ZorphyPatch<Doc> invert(Doc before) => this;

  @override
  Map<String, Object?> toWire() => <String, Object?>{'scrambled': true};
}
