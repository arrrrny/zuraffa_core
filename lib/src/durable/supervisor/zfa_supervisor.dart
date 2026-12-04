import 'package:zorphy_annotation/zorphy_annotation.dart';
import 'package:zuraffa_core/runtime.dart';
import '../wal/zfa_wal_journal.dart';

typedef ZfaWalHandler =
    Future<Result<Object?, AppFailure>> Function(
      Object? intent,
      ZfaContext context,
    );

final class ZfaSupervisor {
  ZfaSupervisor({
    ZfaWalHandler? handler,
    ZfaWalJournal? journal,
    ZfaIntentRegistry? registry,
    ZfaJournalStorage? storage,
    this.recoveryBound = 64,
  }) : _handler = handler,
       registry = registry ?? ZfaIntentRegistry(),
       _journal =
           journal ?? ZfaWalJournal(storage: storage, registry: registry);

  final ZfaWalHandler? _handler;
  final ZfaWalJournal _journal;
  final ZfaIntentRegistry registry;
  final int recoveryBound;

  ZfaWalJournal get journal => _journal;

  Future<Result<Object?, AppFailure>> run(
    Object? intent,
    ZfaContext context,
  ) async {
    final handler = _handler;
    if (handler == null) {
      return Result<Object?, AppFailure>.err(
        UnexpectedFailure.fromTrusted(
          code: 'wal_supervisor_no_handler',
          isRetryable: false,
          message: 'ZfaSupervisor requires a handler',
        ),
      );
    }
    final record = _journal.append(intent);
    final outcome = await handler(intent, context);
    if (outcome.isOk) {
      _journal.commit(record.sequence);
    }
    return outcome;
  }

  void registerUseCase<I extends ZorphyIntentBase, O>({
    required String intentName,
    required I Function(Map<String, Object?> wire) decodeIntent,
    required ZfaUseCase<I, O> useCase,
    bool replaySafe = false,
  }) {
    registry.register<I>(intentName: intentName, decode: decodeIntent);
  }

  Future<Result<List<ZfaWalRecord>, AppFailure>> recover(
    ZfaContext context,
  ) async {
    final batch = _journal.recover(maxRecords: recoveryBound);
    final replayed = <ZfaWalRecord>[];
    final handler = _handler;
    if (handler == null) {
      return Result<List<ZfaWalRecord>, AppFailure>.err(
        UnexpectedFailure.fromTrusted(
          code: 'wal_supervisor_no_handler',
          isRetryable: false,
          message: 'ZfaSupervisor requires a handler',
        ),
      );
    }
    for (final record in batch) {
      final outcome = await handler(
        _journal.intentAt(record.sequence),
        context,
      );
      if (outcome.isOk) {
        _journal.commit(record.sequence);
        replayed.add(record);
      }
    }
    return Result<List<ZfaWalRecord>, AppFailure>.ok(replayed);
  }
}
