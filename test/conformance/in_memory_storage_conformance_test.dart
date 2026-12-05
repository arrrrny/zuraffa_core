import 'package:test/test.dart';
import 'package:zuraffa_core/durable.dart';
import 'package:zuraffa_core/testing.dart';
import 'package:zorphy_annotation/zorphy_annotation.dart';

/// A test-only entity the outbox suite queues patches for: it stands in for a
/// generated `@ZorphyEntity` so the generic seam is exercised for real.
final class Doc implements ZorphyEntityBase<String> {
  const Doc({required this.id, required this.title});

  final String id;
  final String title;

  @override
  bool operator ==(Object other) =>
      other is Doc && other.id == id && other.title == title;

  @override
  int get hashCode => Object.hash(id, title);

  @override
  String toString() => 'Doc($id, $title)';
}

void main() {
  final harness = ZfaConformanceHarness(
    group: group,
    test: test,
    expectEqual: expect,
    fail: fail,
  );

  group('InMemoryZfaIdempotencyStorage', () {
    runIdempotencyStorageConformanceSuite<void>(
      harness: harness,
      openHandle: InMemoryZfaIdempotencyStorage.new,
    );
  });

  group('InMemoryZfaJournalStorage', () {
    runJournalStorageConformanceSuite<void>(
      harness: harness,
      openHandle: InMemoryZfaJournalStorage.new,
    );
  });

  group('InMemoryZfaOutboxStorage', () {
    runOutboxStorageConformanceSuite<void, Doc, String>(
      harness: harness,
      openHandle: InMemoryZfaOutboxStorage<Doc, String>.new,
      key: (index) => 'doc-$index',
    );
  });
}
