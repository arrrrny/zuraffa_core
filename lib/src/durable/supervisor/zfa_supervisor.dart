import 'package:zorphy_annotation/zorphy_annotation.dart';
import 'package:zuraffa_core/runtime.dart';

import '../reaction/zfa_wal_reaction_dead_letter.dart';
import '../wal/zfa_wal_journal.dart';

/// Journals intents in a WAL, runs them through registered use cases, and
/// replays the survivors after a crash (ZFC-014, #79 ruling Q9 / Q25).
///
/// The supervisor owns no handler: every intent it can run or replay is
/// registered by name through [registerUseCase], which binds a wire decoder
/// (recovery rehydrates from the journal) and the [ZfaUseCase] that executes
/// it. [dispatch] writes the pending record first, runs the registered use
/// case, and commits on `Ok` — a failure leaves the record pending for
/// `recover`.
final class ZfaSupervisor {
  /// Creates a supervisor over [storage] (or the given [journal]); [registry]
  /// is the decoder set recovery rehydrates with.
  ///
  /// When [journal] is given it is used as-is and [registry] defaults to the
  /// journal's own registry, so dispatch and recovery always share decoders;
  /// otherwise a journal is built over [storage] and [registry].
  ZfaSupervisor({
    ZfaJournalStorage? storage,
    ZfaIntentRegistry? registry,
    ZfaWalJournal? journal,
    ZfaReactionDeadLetter? reactionDeadLetter,
    int recoveryBound = 64,
  }) : this._(
         _Wiring.resolve(
           storage: storage,
           registry: registry,
           journal: journal,
         ),
         reactionDeadLetter,
         recoveryBound,
       );

  ZfaSupervisor._(_Wiring wiring, this.reactionDeadLetter, int recoveryBound)
    : journal = wiring.journal,
      registry = wiring.registry,
      _recoveryBound = recoveryBound;

  final ZfaWalJournal journal;
  final ZfaIntentRegistry registry;

  /// The dead letter [recover] drains after the journal, or `null` when this
  /// supervisor replays no reaction hops (zuraffa_core#241).
  final ZfaReactionDeadLetter? reactionDeadLetter;

  final int _recoveryBound;

  /// The most pending records one [recover] attempts.
  int get recoveryBound => _recoveryBound;

  final Map<String, _RegisteredUseCase> _useCases =
      <String, _RegisteredUseCase>{};

  final Map<String, ZfaReactionRunner> _reactionReplays =
      <String, ZfaReactionRunner>{};

  /// The dispatches this supervisor accepted and has not settled, so
  /// [drainAndClose] can wait for them (issue #345).
  final Set<Future<void>> _inFlight = <Future<void>>{};

  /// Whether [drainAndClose] has stopped this supervisor from accepting work.
  bool _closed = false;

  /// Binds [useCase] to [intentName]: [decodeIntent] rehydrates the journaled
  /// payload.
  ///
  /// Whether a pending record may be replayed after a crash is not a parameter
  /// here: it is the intent archetype's own decision, read through
  /// [ZfaReplayDeclaringIntent.replaySafeOf] at dispatch time
  /// (zuraffa_core#154). No call-site flag can overrule it.
  void registerUseCase<I extends ZorphyIntentBase, O>({
    required String intentName,
    required I Function(Map<String, Object?> wire) decodeIntent,
    required ZfaUseCase<I, O> useCase,
  }) {
    registry.register<I>(intentName: intentName, decode: decodeIntent);
    _useCases[intentName] = _RegisteredUseCase(
      run: (intent, context) => useCase.call(intent as I, context),
    );
  }

  /// Binds [runner] to [intentName]: [recover] re-dispatches a dead-lettered
  /// reaction hop of that intent through it (zuraffa_core#241).
  void registerReactionReplay({
    required String intentName,
    required ZfaReactionRunner runner,
  }) {
    _reactionReplays[intentName] = runner;
  }

  /// Journals [wirePayload] for [intentName], runs its registered use case,
  /// and commits the record on `Ok`.
  ///
  /// The intent is decoded with the registered decoder — the same path
  /// recovery takes — so what runs is exactly what the journal can replay.
  /// Decoding happens BEFORE the append because the decoded intent is what
  /// stamps the record's replay decision: nothing has executed at that point,
  /// so a payload that cannot be rehydrated is reported instead of journaled —
  /// a record recovery could never replay is not worth writing.
  Future<Result<Object?, AppFailure>> dispatch(
    String intentName,
    Map<String, Object?> wirePayload,
    ZfaContext context,
  ) {
    if (_closed) {
      return Future<Result<Object?, AppFailure>>.value(
        Result<Object?, AppFailure>.err(
          PolicyDeniedFailure.fromTrusted(
            code: 'supervisor.closed',
            isRetryable: false,
            message:
                'ZfaSupervisor is closed by drainAndClose and accepts no '
                'dispatch',
          ),
        ),
      );
    }
    // A journal or use-case that throws is a boundary, not an escape: the
    // dispatch is a Result channel, so a throw normalizes to an AppFailure
    // (issue #691).
    final started = _dispatchNow(intentName, wirePayload, context).catchError(
      (Object error, StackTrace stackTrace) =>
          Result<Object?, AppFailure>.err(AppFailure.from(error, stackTrace)),
    );
    _inFlight.add(started);
    return started.whenComplete(() => _inFlight.remove(started));
  }

  Future<Result<Object?, AppFailure>> _dispatchNow(
    String intentName,
    Map<String, Object?> wirePayload,
    ZfaContext context,
  ) async {
    final registered = _useCases[intentName];
    if (registered == null) {
      return Result<Object?, AppFailure>.err(
        NotFoundFailure.fromTrusted(
          code: 'unregistered_wal_intent',
          isRetryable: false,
          message:
              'No use case registered for "$intentName" --> fix: call '
              'supervisor.registerUseCase(intentName: "$intentName", ...) '
              'during bootstrap.',
        ),
      );
    }
    final intentResult = registry.rehydrate(intentName, wirePayload);
    if (intentResult.isErr) {
      return Result<Object?, AppFailure>.err(intentResult.errorOrNull!);
    }
    final intent = intentResult.valueOrNull!;
    final record = await journal.appendWire(
      intentName: intentName,
      wirePayload: wirePayload,
      replaySafe: ZfaReplayDeclaringIntent.replaySafeOf(intent),
    );
    final outcome = await registered.run(intent, context);
    if (outcome.isOk) {
      await journal.markCommitted(record.recordId);
    }
    return outcome;
  }

  /// Replays the pending journal records, then the reaction dead letter;
  /// returns the number of records and reaction hops replayed.
  ///
  /// A closed supervisor refuses with a typed [PolicyDeniedFailure] instead of
  /// replaying after shutdown, and a throw while replaying normalizes onto
  /// the Result channel. The replay is tracked in [_inFlight], so
  /// [drainAndClose] waits for it (issue #691).
  Future<Result<int, AppFailure>> recover(ZfaContext context) {
    if (_closed) {
      return Future<Result<int, AppFailure>>.value(
        Result<int, AppFailure>.err(
          PolicyDeniedFailure.fromTrusted(
            code: 'supervisor.closed',
            isRetryable: false,
            message:
                'ZfaSupervisor is closed by drainAndClose and accepts no '
                'recover',
          ),
        ),
      );
    }
    final started = _recoverNow(context).catchError(
      (Object error, StackTrace stackTrace) =>
          Result<int, AppFailure>.err(AppFailure.from(error, stackTrace)),
    );
    _inFlight.add(started);
    return started.whenComplete(() => _inFlight.remove(started));
  }

  Future<Result<int, AppFailure>> _recoverNow(ZfaContext context) async {
    final swept = await _recoverJournal(context);
    if (swept.isErr) return swept;
    return _recoverReactions(context, swept.valueOrNull!);
  }

  /// Stops accepting dispatches and waits up to [timeout] for the ones this
  /// supervisor already accepted to finish, then flushes the journal
  /// (issue #345).
  ///
  /// Closing first is what makes the drain bounded: a dispatch accepted after
  /// the sweep is refused. A dispatch already running is never torn down
  /// mid-intent; on expiry the supervisor answers [ZfaDrainOutcome.timedOut]
  /// and that dispatch keeps running, its record committed by its own path.
  /// [timeout] bounds the whole shutdown: the dispatch wait and the journal
  /// flush share one budget. The flush is started even when the dispatch wait
  /// spent the budget, so a queued append still reaches the storage; it is
  /// just not awaited past it.
  Future<ZfaDrainOutcome> drainAndClose(Duration timeout) async {
    _closed = true;
    final stopwatch = Stopwatch()..start();
    final pending = _inFlight.toList(growable: false);
    final dispatchOutcome = await zfaAwaitDrain(
      pending.isEmpty ? null : Future.wait<void>(pending).then<void>((_) {}),
      timeout,
    );
    final remaining = timeout - stopwatch.elapsed;
    final flushOutcome = await zfaAwaitDrain(
      journal.flush(),
      remaining.isNegative ? Duration.zero : remaining,
    );
    return dispatchOutcome == ZfaDrainOutcome.timedOut ||
            flushOutcome == ZfaDrainOutcome.timedOut
        ? ZfaDrainOutcome.timedOut
        : ZfaDrainOutcome.drained;
  }

  /// Replays the pending journal records, oldest first, through their
  /// registered use cases; returns the number committed.
  ///
  /// A `replaySafe=false` record stops the sweep with an [InterruptedFailure]
  /// (the crash-fence) before anything after it runs; a failing replay leaves
  /// its record pending and returns the failure. At most [recoveryBound]
  /// records are attempted per call.
  ///
  /// Records of [ZfaWalReactionDeadLetter.recordIntentName] are skipped: a
  /// WAL-backed dead letter shares this journal, and its records are replayed
  /// by [_recoverReactions], never by a use case (zuraffa_core#241).
  Future<Result<int, AppFailure>> _recoverJournal(ZfaContext context) async {
    final records = await journal.readUncommitted();
    final pending = <ZfaWalRecord>[
      for (final record in records)
        if (record.intentName != ZfaWalReactionDeadLetter.recordIntentName)
          record,
    ]..sort((a, b) => a.sequence.compareTo(b.sequence));
    var replayed = 0;
    for (final record in pending.take(recoveryBound)) {
      if (!record.replaySafe) {
        return Result<int, AppFailure>.err(
          InterruptedFailure.fromTrusted(
            code: 'wal_unsafe_intent_interrupted',
            isRetryable: false,
            requestId: record.recordId,
            partialOutput: record.wirePayload,
            message: 'WAL record "${record.recordId}" is replaySafe=false',
          ),
        );
      }
      final registered = _useCases[record.intentName];
      if (registered == null) {
        return Result<int, AppFailure>.err(
          NotFoundFailure.fromTrusted(
            code: 'unregistered_wal_intent',
            isRetryable: false,
            message:
                'No use case registered for "${record.intentName}" --> fix: '
                'call supervisor.registerUseCase(intentName: '
                '"${record.intentName}", ...) during bootstrap.',
          ),
        );
      }
      final intentResult = journal.resolveIntent(record, registry: registry);
      if (intentResult.isErr) {
        return Result<int, AppFailure>.err(intentResult.errorOrNull!);
      }
      final outcome = await registered.run(intentResult.valueOrNull!, context);
      if (outcome.isErr) {
        return Result<int, AppFailure>.err(outcome.errorOrNull!);
      }
      await journal.markCommitted(record.recordId);
      replayed++;
    }
    return Result<int, AppFailure>.ok(replayed);
  }

  /// Replays the dead-lettered reaction hops through their registered runners
  /// and removes each entry that replays, so a later sweep never runs it again
  /// (zuraffa_core#241).
  ///
  /// The bound is [recoveryBound] per call, but [ZfaReactionDeadLetter.readAll]
  /// materializes and decodes the whole queue: on a large dead-letter queue
  /// every call pays for every entry, not only the bound. A bounded read would
  /// have to be added to the port.
  ///
  /// Replay is **at-least-once**: an entry is removed only after its runner
  /// succeeded, so a crash in between replays the hop again on the next call
  /// and a runner must be idempotent on the entry it replays.
  ///
  /// The sweep is head-of-line: an unregistered intent or a failing replay
  /// leaves its entry in place and returns the failure, so later entries wait
  /// until the head entry replays or is removed.
  Future<Result<int, AppFailure>> _recoverReactions(
    ZfaContext context,
    int replayed,
  ) async {
    final deadLetter = reactionDeadLetter;
    if (deadLetter == null) return Result<int, AppFailure>.ok(replayed);
    final entries = await deadLetter.readAll();
    var reactions = 0;
    for (final entry in entries.take(_recoveryBound)) {
      // A dead-letter entry with no intent is corrupt or its payload no longer
      // matches its digest; never hand a null intent to a runner (#678).
      if (entry.intent == null) {
        return Result<int, AppFailure>.err(
          StorageFailure.fromTrusted(
            code: 'corrupt_reaction_dead_letter',
            isRetryable: false,
            message:
                'Dead-letter entry "${entry.entryId}" (${entry.intentName}) '
                'has a null intent and was not replayed --> the payload is '
                'corrupt or its digest no longer matches (recorded failure: '
                '${entry.failure.message})',
          ),
        );
      }
      final intent = entry.intent!;
      final runner = _reactionReplays[entry.intentName];
      if (runner == null) {
        return Result<int, AppFailure>.err(
          NotFoundFailure.fromTrusted(
            code: 'unregistered_reaction_replay',
            isRetryable: false,
            message:
                'No reaction replay registered for "${entry.intentName}" --> '
                'fix: call supervisor.registerReactionReplay(intentName: '
                '"${entry.intentName}", ...) during bootstrap.',
          ),
        );
      }
      Result<Object?, AppFailure> outcome;
      try {
        outcome = await runner(intent, context);
      } on Object catch (error) {
        return Result<int, AppFailure>.err(
          StorageFailure.fromTrusted(
            code: 'reaction_replay_crashed',
            isRetryable: false,
            message:
                'Reaction replay runner for "${entry.intentName}" crashed: '
                '$error',
          ),
        );
      }
      if (outcome.isErr) {
        return Result<int, AppFailure>.err(outcome.errorOrNull!);
      }
      await deadLetter.remove(entry.entryId);
      reactions++;
    }
    return Result<int, AppFailure>.ok(replayed + reactions);
  }
}

/// One registered binding: the closure that runs its intent.
///
/// It carries no replay decision: that belongs to the intent archetype and is
/// read from the decoded intent at dispatch time (zuraffa_core#154).
final class _RegisteredUseCase {
  const _RegisteredUseCase({required this.run});

  final Future<Result<Object?, AppFailure>> Function(
    ZorphyIntentBase intent,
    ZfaContext context,
  )
  run;
}

/// The one place the supervisor's journal and registry are bound together, so
/// `dispatch` (which decodes through the registry) and `recover` (which
/// rehydrates through the journal) can never see two different registries.
final class _Wiring {
  const _Wiring({required this.journal, required this.registry});

  final ZfaWalJournal journal;
  final ZfaIntentRegistry registry;

  static _Wiring resolve({
    ZfaJournalStorage? storage,
    ZfaIntentRegistry? registry,
    ZfaWalJournal? journal,
  }) {
    if (journal != null) {
      return _Wiring(
        journal: journal,
        registry: journal.registry ?? registry ?? ZfaIntentRegistry(),
      );
    }
    // One registry instance backs both the journal (recovery rehydrates
    // through it) and the supervisor (registerUseCase fills it).
    final resolvedRegistry = registry ?? ZfaIntentRegistry();
    return _Wiring(
      journal: ZfaWalJournal(storage, resolvedRegistry),
      registry: resolvedRegistry,
    );
  }
}
