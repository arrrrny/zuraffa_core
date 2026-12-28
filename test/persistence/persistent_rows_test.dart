import 'dart:io';

import 'package:test/test.dart';
import 'package:zuraffa_core/zuraffa_core.dart';

/// Paired test for `lib/src/persistence/persistent_rows.dart`: the
/// facade-free `PersistentStoreRows` seam and its `FileWalRows` WAL driver.
void main() {
  group('FileWalRows — facade-free WAL driver (persistent_rows.dart)', () {
    test('put/rows roundtrips a wire map and erase removes it', () async {
      final dir = Directory.systemTemp.createTempSync('rows_roundtrip_');
      addTearDown(() => dir.deleteSync(recursive: true));
      final rows = FileWalRows(directoryPath: dir.path);

      await rows.put('products', 'p-1', {'id': 'p-1', 'name': 'a'});
      final read = await rows.rows('products');
      expect(read, hasLength(1));
      expect(read.single['id'], 'p-1');

      expect(await rows.erase('products', 'p-1'), isTrue);
      expect(await rows.rows('products'), isEmpty);
    });

    test(
      'replays appended rows across a fresh driver over the same directory',
      () async {
        final dir = Directory.systemTemp.createTempSync('rows_replay_');
        addTearDown(() => dir.deleteSync(recursive: true));
        await FileWalRows(directoryPath: dir.path)
            .put('products', 'p-1', {'id': 'p-1'});

        final replayed = await FileWalRows(directoryPath: dir.path)
            .rows('products');
        expect(replayed, hasLength(1));
        expect(replayed.single['id'], 'p-1');
      },
    );

    test('a non-decodable segment line raises WalCorruption', () async {
      final dir = Directory.systemTemp.createTempSync('rows_corrupt_');
      addTearDown(() => dir.deleteSync(recursive: true));
      final rows = FileWalRows(directoryPath: dir.path);

      await rows.put('products', 'p-1', {'id': 'p-1'});
      // Append garbage mid-segment: not a torn tail (the last line is), so
      // the fold must raise WalCorruption carrying the line number.
      final segment = File('${dir.path}/products.wal');
      await segment.writeAsString('NOT A RECORD\n', mode: FileMode.append);

      await expectLater(rows.rows('products'), throwsA(isA<WalCorruption>()));
    });

    test('satisfies the PersistentStoreRows seam', () {
      final rows = FileWalRows(directoryPath: Directory.systemTemp.path);
      expect(rows, isA<PersistentStoreRows>());
    });
  });
}
