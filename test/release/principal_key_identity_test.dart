import 'dart:io';
import 'dart:isolate';

import 'package:test/test.dart';
import 'package:zuraffa_core/zuraffa_core.dart';

import '../unit/store/composite_key_fixtures.dart';

/// The hand-written sources that own a PERSISTED identity (#150, acceptance
/// criterion 4).
///
/// A store bucket row, an outbox entry, a WAL record and a task checkpoint all
/// outlive the process that wrote them, so the identity they key by must be
/// reproducible on the next start. `String.hashCode` (and `Object.hashCode` on a
/// value type that leaves it defaulted) is randomized per isolate in Dart, which
/// is exactly what a persisted identity cannot be — the digest would differ on
/// every restart and every replica would miss every row.
///
/// This list is the scan's scope, so a new source that persists identity must be
/// added here in the same change (each entry is asserted to exist, so a rename
/// fails closed instead of quietly shrinking the scan).
const _identitySources = <String>[
  'lib/src/durable/store/zfa_principal_key.dart',
  'lib/src/durable/store/zfa_store.dart',
  'lib/src/durable/store/in_memory_zfa_store.dart',
  'lib/src/durable/sync/zfa_sync_outbox.dart',
  'lib/src/durable/wal/zfa_wal_journal.dart',
  'lib/src/durable/task/zfa_task_storage.dart',
  'lib/src/durable/task/zfa_task_checkpoint.dart',
  'lib/src/infrastructure/durable/jsonl_durable_storage.dart',
  'lib/src/infrastructure/durable/jsonl_durable_storage/sync_outbox.dart',
  'lib/src/infrastructure/durable/jsonl_durable_storage/task_records.dart',
  'lib/src/infrastructure/durable/jsonl_durable_storage/wal_and_idempotency.dart',
  'lib/src/infrastructure/durable/sqlite_durable_storage.dart',
  'lib/src/infrastructure/durable/sqlite_durable_storage/sync_outbox.dart',
  'lib/src/infrastructure/durable/sqlite_durable_storage/task_records.dart',
  'lib/src/infrastructure/durable/sqlite_durable_storage/wal_and_idempotency.dart',
  'lib/src/persistence/file_wal_store_datasource.dart',
  'lib/src/persistence/persistent_rows.dart',
  'lib/src/persistence/persistent_store_adapter.dart',
  'lib/src/persistence/persistent_store_adapter/store_internals.dart',
];

/// The lines of [source] that reach for `.hashCode` outside a comment.
///
/// Comment lines are dropped on purpose: [identityHashCodeOffenders]' own
/// subject is documented in prose — `zfa_wal_journal.dart` explains *why* it
/// never uses `String.hashCode` — and flagging the file that documents the rule
/// would make the scan scan itself instead of the code.
List<String> identityHashCodeOffenders(String path, String source) {
  final offenders = <String>[];
  var lineNumber = 0;
  for (final line in source.split('\n')) {
    lineNumber++;
    final code = line.trimLeft();
    if (code.startsWith('//')) continue;
    if (code.contains('.hashCode')) offenders.add('$path:$lineNumber');
  }
  return offenders;
}

void main() {
  group('principal-key identity is canonical, never a hashCode', () {
    test('the digest is a golden text, so it cannot be a hash', () {
      // A golden is the strongest available statement: a digest built on
      // `hashCode` prints a different number on every isolate, so it could never
      // match a literal written here once.
      expect(
        zfaPrincipalKeyDigest(SellerProductDescriptor.instance, {
          'sellerId': 'acme',
          'sku': 'A1',
        }),
        'm{"@key":m{"sellerId":s"acme","sku":s"A1"}}',
      );
      expect(zfaPrincipalKeyDigest(KeyedDescriptor.instance, 7), 'm{"key":i7}');
      expect(
        zfaPrincipalKeyDigest(KeyedDescriptor.instance, '7'),
        'm{"key":s"7"}',
      );
    });

    test('the canonical text is identical inside a fresh isolate', () async {
      // The property the whole criterion turns on: an isolate boundary is where
      // `String.hashCode` stops agreeing with itself.
      final remote = await Isolate.run(() => zfaCanonicalKeyText(<String>['a']))
          .timeout(const Duration(seconds: 30));
      expect(remote, zfaCanonicalKeyText(<String>['a']));
      expect(remote, 'l[s"a"]');
    });

    test('no persisted identity source calls .hashCode', () {
      final scanned = <String>[];
      final offenders = <String>[];
      for (final path in _identitySources) {
        final file = File(path);
        expect(
          file.existsSync(),
          isTrue,
          reason: '$path: the identity scan names a source that is gone',
        );
        scanned.add(path);
        offenders.addAll(
          identityHashCodeOffenders(path, file.readAsStringSync()),
        );
      }
      expect(scanned, hasLength(_identitySources.length));
      expect(
        offenders,
        isEmpty,
        reason:
            'a persisted identity path may not use .hashCode — it is '
            'randomized per isolate, so the digest would change across the '
            'restart a WAL/outbox/store exists to survive',
      );
    });

    test('the scan would catch a .hashCode identity (it is not vacuous)', () {
      const offending = '''
String digest(Object key) {
  // a comment naming String.hashCode is prose, not a call
  return key.hashCode.toString();
}
''';
      expect(identityHashCodeOffenders('synthetic.dart', offending), <String>[
        'synthetic.dart:3',
      ], reason: 'the comment line is skipped, the code line is flagged');
      expect(
        identityHashCodeOffenders(
          'clean.dart',
          'String digest(Object k) => "i\$k";',
        ),
        isEmpty,
      );
    });
  });
}
