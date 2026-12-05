import 'dart:async';

import 'package:test/test.dart';
import 'package:zuraffa_core/testing.dart';
import 'package:zorphy_annotation/zorphy_annotation.dart';

/// A harness that RUNS every registered test body and records the outcome,
/// instead of handing the body to `package:test` to schedule.
///
/// `harness.test` only registers a body; a real runner executes it later. To
/// prove "this suite rejects a broken backend" the body has to actually run,
/// so this harness runs each one inline and reports how many failed. The
/// assertion callbacks are `package:test`'s own, so the suites are judged by
/// the same deep-equality a real run uses.
final class RecordingHarness {
  final passed = <String>[];
  final failed = <String>[];

  late final ZfaConformanceHarness harness = ZfaConformanceHarness(
    group: (_, body) => body(),
    test: (description, body) => _bodies.add((description, body)),
    expectEqual: expect,
    fail: fail,
  );

  final _bodies = <(String, FutureOr<void> Function())>[];

  /// Runs [suite], then executes every body it registered, recording outcomes.
  Future<void> run(void Function() suite) async {
    suite();
    for (final (description, body) in _bodies) {
      try {
        await body();
        passed.add(description);
      } on Object {
        failed.add(description);
      }
    }
  }
}

/// A test-only entity the outbox suite queues patches for.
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
