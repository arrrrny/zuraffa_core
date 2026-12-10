import 'package:test/test.dart';

// The durable/runtime value declarations are `@ZorphyValue` codegen INPUTS:
// their `$`-prefixed classes are hidden from the public barrel (the `show`
// clauses in `durable.dart` / `runtime.dart` expose only the generated types),
// so the coverage gate — which measures every hand-written lib line — can only
// reach their const/factory constructors through a direct source import. This
// test pins those declaration constructors so the 100% coverage contract
// (ZFC-017) holds without widening the public surface.
import 'package:zuraffa_core/src/durable/sync/zfa_sync_outbox.dart';
import 'package:zuraffa_core/src/durable/task/zfa_task_checkpoint.dart';
import 'package:zuraffa_core/src/durable/wal/zfa_wal_journal.dart';
import 'package:zuraffa_core/src/runtime/failure/app_failure.dart';
import 'package:zuraffa_core/src/runtime/spec/zfa_layer_spec.dart';

void main() {
  group('declaration constructor coverage (ZFC-017)', () {
    test('\$ZfaOutboxEntry constructs', () {
      const entry = $ZfaOutboxEntry(
        entryId: 'e1',
        entityType: 'doc',
        entityKeyWire: <String, Object?>{'id': '1'},
        requestId: 'r1',
        patchWire: <String, Object?>{},
        createdAtMillis: 0,
      );
      expect(entry.entryId, 'e1');
    });

    test('\$ZfaTaskRecord and \$ZfaTaskCheckpoint construct', () {
      const record = $ZfaTaskRecord(
        taskId: 'order@v1#{}',
        taskName: 'order',
        taskVersion: 1,
        status: ZfaTaskStatus.running,
        initialWireInput: <String, Object?>{},
        ownerId: 'owner-1',
        leaseExpiresAtMillis: 0,
        parentId: 'Parent@v1#{}',
        childKey: 'seller-1',
      );
      expect(record.taskName, 'order');
      expect(record.parentId, 'Parent@v1#{}');
      expect(record.childKey, 'seller-1');
      const checkpoint = $ZfaTaskCheckpoint(
        taskId: 'order@v1#{}',
        taskName: 'order',
        taskVersion: 1,
        phaseName: 'charge',
        phaseIndex: 0,
        status: ZfaCheckpointStatus.pending,
        wireInput: <String, Object?>{},
      );
      expect(checkpoint.phaseName, 'charge');
    });

    test('\$ZfaWalRecord constructs', () {
      const record = $ZfaWalRecord(
        sequence: 1,
        intentName: 'charge',
        intentDigest: 'abc',
        status: ZfaWalStatus.pending,
      );
      expect(record.sequence, 1);
    });

    test('\$CompositeAbortFailure constructs', () {
      const failure = $CompositeAbortFailure(
        message: 'aborted',
        failures: <AppFailure>[],
        attemptedCompensations: 2,
      );
      expect(failure.message, 'aborted');
      expect(failure.attemptedCompensations, 2);
    });

    test('\$ZfaPersistenceDescriptor factories and leaves construct', () {
      final sqlite = $ZfaPersistenceDescriptor.sqlite();
      expect(sqlite, isA<$SqlitePersistenceDescriptor>());
      final fileWal = $ZfaPersistenceDescriptor.fileWal(directoryPath: '/tmp');
      expect(fileWal, isA<$FileWalPersistenceDescriptor>());
      const inMemory = $InMemoryPersistenceDescriptor();
      expect(inMemory, isA<$InMemoryPersistenceDescriptor>());
      const hiveCe = $HiveCePersistenceDescriptor(boxName: 'zfa_box');
      expect(hiveCe.boxName, 'zfa_box');
      const sqliteLeaf = $SqlitePersistenceDescriptor();
      expect(sqliteLeaf.tasksTable, 'zfa_tasks');
      const fileWalLeaf = $FileWalPersistenceDescriptor(directoryPath: '/tmp');
      expect(fileWalLeaf.schemaVersion, 1);
    });
  });
}
