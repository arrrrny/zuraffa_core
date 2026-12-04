import 'dart:convert';

import 'package:zorphy_annotation/zorphy_annotation.dart';
import 'package:zuraffa_core/runtime.dart';

enum ZfaWalStatus { pending, committed }

@immutable
final class ZfaWalRecord {
  final int sequence;
  final String intentName;
  final String intentDigest;
  final Map<String, Object?> wirePayload;
  final bool replaySafe;
  final ZfaWalStatus status;

  const ZfaWalRecord({
    required this.sequence,
    required this.intentName,
    required this.intentDigest,
    this.wirePayload = const <String, Object?>{},
    this.replaySafe = false,
    required this.status,
  });

  String get recordId => 'wal-$sequence-$intentDigest';

  ZfaWalRecord copyWith({ZfaWalStatus? status}) => ZfaWalRecord(
    sequence: sequence,
    intentName: intentName,
    intentDigest: intentDigest,
    wirePayload: wirePayload,
    replaySafe: replaySafe,
    status: status ?? this.status,
  );

  Map<String, Object?> toWire() => <String, Object?>{
    'recordId': recordId,
    'sequence': sequence,
    'intentName': intentName,
    'intentDigest': intentDigest,
    'wirePayload': wirePayload,
    'replaySafe': replaySafe,
    'status': status.name,
  };

  static ZfaWalRecord? fromWire(Map<String, Object?> raw) {
    final sequence = raw['sequence'];
    final intentName = raw['intentName'];
    final intentDigest = raw['intentDigest'];
    final wirePayload = raw['wirePayload'];
    final replaySafe = raw['replaySafe'];
    final statusRaw = raw['status'];
    if (sequence is! int ||
        intentName is! String ||
        intentDigest is! String ||
        wirePayload is! Map<String, Object?> ||
        replaySafe is! bool ||
        statusRaw is! String) {
      return null;
    }
    ZfaWalStatus? parsed;
    for (final candidate in ZfaWalStatus.values) {
      if (candidate.name == statusRaw) {
        parsed = candidate;
      }
    }
    if (parsed == null) {
      return null;
    }
    return ZfaWalRecord(
      sequence: sequence,
      intentName: intentName,
      intentDigest: intentDigest,
      wirePayload: Map<String, Object?>.unmodifiable(wirePayload),
      replaySafe: replaySafe,
      status: parsed,
    );
  }

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      (other is ZfaWalRecord &&
          other.sequence == sequence &&
          other.intentName == intentName &&
          other.intentDigest == intentDigest &&
          other.replaySafe == replaySafe &&
          other.status == status);

  @override
  int get hashCode =>
      Object.hash(sequence, intentName, intentDigest, replaySafe, status);

  @override
  String toString() =>
      'ZfaWalRecord(sequence: $sequence, intentName: $intentName, status: $status)';
}

abstract interface class ZfaJournalStorage {
  Future<void> append(ZfaWalRecord record);
  Future<void> markCommitted(
    String recordId, {
    Map<String, Object?>? commitMetadata,
  });
  Future<List<ZfaWalRecord>> readUncommitted();
  Future<List<ZfaWalRecord>> readAll();
  Future<void> compactThrough(int sequenceNumber);
  Future<int> maxSequence();
}

final class InMemoryJournalStorage implements ZfaJournalStorage {
  final List<ZfaWalRecord> _records = <ZfaWalRecord>[];
  int _highestSequence = 0;

  @override
  Future<void> append(ZfaWalRecord record) async {
    if (record.sequence > _highestSequence) {
      _highestSequence = record.sequence;
    }
    final index = _records.indexWhere(
      (candidate) => candidate.recordId == record.recordId,
    );
    if (index >= 0) {
      _records[index] = record;
    } else {
      _records.add(record);
    }
  }

  @override
  Future<void> markCommitted(
    String recordId, {
    Map<String, Object?>? commitMetadata,
  }) async {
    final index = _records.indexWhere(
      (candidate) => candidate.recordId == recordId,
    );
    if (index >= 0) {
      _records[index] = _records[index].copyWith(
        status: ZfaWalStatus.committed,
      );
    }
  }

  @override
  Future<List<ZfaWalRecord>> readUncommitted() async => _records
      .where((record) => record.status == ZfaWalStatus.pending)
      .toList(growable: false);

  @override
  Future<List<ZfaWalRecord>> readAll() async =>
      List<ZfaWalRecord>.unmodifiable(_records);

  @override
  Future<void> compactThrough(int sequenceNumber) async {
    _records.removeWhere((record) => record.sequence <= sequenceNumber);
  }

  @override
  Future<int> maxSequence() async => _highestSequence;
}

final class ZfaIntentRegistry {
  final Map<String, ZorphyIntentBase Function(Map<String, Object?>)> _decoders =
      <String, ZorphyIntentBase Function(Map<String, Object?>)>{};

  void register<I extends ZorphyIntentBase>({
    required String intentName,
    required I Function(Map<String, Object?> wire) decode,
  }) {
    _decoders[intentName] = decode;
  }

  bool isRegistered(String intentName) => _decoders.containsKey(intentName);

  Result<ZorphyIntentBase, AppFailure> rehydrate(
    String intentName,
    Map<String, Object?> wirePayload,
  ) {
    final decoder = _decoders[intentName];
    if (decoder == null) {
      return Result<ZorphyIntentBase, AppFailure>.err(
        NotFoundFailure.fromTrusted(
          code: 'unregistered_wal_intent',
          isRetryable: false,
          message: 'No WAL intent decoder registered for "$intentName"',
        ),
      );
    }
    try {
      return Result<ZorphyIntentBase, AppFailure>.ok(decoder(wirePayload));
    } catch (error) {
      return Result<ZorphyIntentBase, AppFailure>.err(
        StorageFailure.fromTrusted(
          code: 'corrupt_wal_intent_payload',
          isRetryable: false,
          message: 'Failed to rehydrate WAL intent "$intentName": $error',
        ),
      );
    }
  }
}

final class ZfaWalJournal {
  ZfaWalJournal({
    ZfaJournalStorage? storage,
    this.registry,
    String Function(Object? intent)? digest,
  }) : _storage = storage ?? InMemoryJournalStorage(),
       _digest = digest ?? _defaultDigest,
       _nextSequence = null;

  final ZfaJournalStorage _storage;
  final ZfaIntentRegistry? registry;
  final String Function(Object? intent) _digest;
  final Map<int, Object?> _liveIntents = <int, Object?>{};
  int? _nextSequence;
  final List<ZfaWalRecord> _legacyRecords = <ZfaWalRecord>[];
  final Map<int, ZfaWalRecord> _legacyBySequence = <int, ZfaWalRecord>{};

  static String _defaultDigest(Object? intent) {
    if (intent == null) return 'null';
    if (intent is ZorphyIntentBase) {
      return intent.runtimeType.toString();
    }
    return intent.runtimeType.toString();
  }

  bool get isEmpty => _legacyRecords.isEmpty;
  int get length => _legacyRecords.length;
  List<ZfaWalRecord> get records =>
      List<ZfaWalRecord>.unmodifiable(_legacyRecords);
  List<ZfaWalRecord> get pending => List<ZfaWalRecord>.unmodifiable(
    _legacyRecords.where((record) => record.status == ZfaWalStatus.pending),
  );

  ZfaWalRecord append(Object? intent) {
    final sequence = _nextSequence ?? _legacyRecords.length;
    _nextSequence = sequence + 1;
    final record = ZfaWalRecord(
      sequence: sequence,
      intentName: intent?.runtimeType.toString() ?? 'null',
      intentDigest: _digest(intent),
      status: ZfaWalStatus.pending,
    );
    _legacyRecords.add(record);
    _legacyBySequence[sequence] = record;
    _liveIntents[sequence] = intent;
    return record;
  }

  Object? intentAt(int sequence) => _liveIntents[sequence];

  Result<ZfaWalRecord, AppFailure> commit(int sequence) {
    final existing = _legacyBySequence[sequence];
    if (existing == null) {
      return Result<ZfaWalRecord, AppFailure>.err(
        NotFoundFailure.fromTrusted(
          message: 'no WAL record at sequence $sequence',
          code: 'wal.notFound',
          isRetryable: false,
        ),
      );
    }
    final committed = existing.copyWith(status: ZfaWalStatus.committed);
    final index = _legacyRecords.indexWhere(
      (record) => record.sequence == sequence,
    );
    _legacyRecords[index] = committed;
    _legacyBySequence[sequence] = committed;
    _liveIntents.remove(sequence);
    return Result<ZfaWalRecord, AppFailure>.ok(committed);
  }

  void replay(void Function(ZfaWalRecord record) visit) {
    for (final record in _legacyRecords) {
      visit(record);
    }
  }

  List<ZfaWalRecord> recover({int maxRecords = 0}) {
    final pendingRecords = pending;
    if (maxRecords <= 0 || maxRecords >= pendingRecords.length) {
      return pendingRecords;
    }
    return pendingRecords.sublist(0, maxRecords);
  }

  static String computeIntentDigest(Map<String, Object?> wire) =>
      ZfaWalJournal._canonicalJson(wire).hashCode.toString();

  static String _canonicalJson(Object? value) {
    if (value is Map) {
      final entries =
          value.entries
              .map(
                (entry) => MapEntry<String, String>(
                  jsonEncode(entry.key.toString()),
                  _canonicalJson(entry.value),
                ),
              )
              .toList()
            ..sort((a, b) => a.key.compareTo(b.key));
      return '{${entries.map((entry) => '${entry.key}:${entry.value}').join(',')}}';
    }
    if (value is List) return '[${value.map(_canonicalJson).join(',')}]';
    return jsonEncode(value);
  }

  Future<int> _allocateSequence() async {
    final current = _nextSequence ?? ((await _storage.maxSequence()) + 1);
    _nextSequence = current + 1;
    return current;
  }

  Future<ZfaWalRecord> appendWire({
    required String intentName,
    required Map<String, Object?> wirePayload,
    bool replaySafe = false,
    String? intentDigest,
  }) async {
    final sequence = await _allocateSequence();
    final frozen = Map<String, Object?>.unmodifiable(wirePayload);
    final record = ZfaWalRecord(
      sequence: sequence,
      intentName: intentName,
      intentDigest: intentDigest ?? computeIntentDigest(frozen),
      wirePayload: frozen,
      replaySafe: replaySafe,
      status: ZfaWalStatus.pending,
    );
    await _storage.append(record);
    return record;
  }

  Future<ZfaWalRecord> appendIntent(
    ZorphyIntentBase intent, {
    String? intentName,
    bool replaySafe = false,
    String? intentDigest,
    Map<String, Object?> Function(ZorphyIntentBase intent)? encodeWire,
  }) async {
    final wire = encodeWire?.call(intent) ?? const <String, Object?>{};
    final record = await appendWire(
      intentName: intentName ?? intent.runtimeType.toString(),
      wirePayload: wire,
      replaySafe: replaySafe,
      intentDigest: intentDigest,
    );
    _liveIntents[record.sequence] = intent;
    return record;
  }

  Result<ZorphyIntentBase, AppFailure> resolveIntent(ZfaWalRecord record) {
    final live = _liveIntents[record.sequence];
    if (live is ZorphyIntentBase) {
      return Result<ZorphyIntentBase, AppFailure>.ok(live);
    }
    final activeRegistry = registry;
    if (activeRegistry == null) {
      return Result<ZorphyIntentBase, AppFailure>.err(
        NotFoundFailure.fromTrusted(
          code: 'missing_wal_intent_registry',
          isRetryable: false,
          message:
              'Cannot rehydrate "${record.intentName}" because ZfaWalJournal has no ZfaIntentRegistry configured',
        ),
      );
    }
    return activeRegistry.rehydrate(record.intentName, record.wirePayload);
  }

  Future<void> markCommitted(
    String recordId, {
    Map<String, Object?>? commitMetadata,
  }) async => _storage.markCommitted(recordId, commitMetadata: commitMetadata);
  Future<List<ZfaWalRecord>> readUncommitted() => _storage.readUncommitted();
  Future<List<ZfaWalRecord>> readAll() => _storage.readAll();
  Future<void> compactThrough(int sequenceNumber) =>
      _storage.compactThrough(sequenceNumber);

  Future<Result<int, AppFailure>> replayUncommitted(
    Future<Result<void, AppFailure>> Function(
      ZfaWalRecord record,
      ZorphyIntentBase intent,
    )
    handler,
  ) async {
    final pending = List<ZfaWalRecord>.of(await _storage.readUncommitted())
      ..sort((a, b) => a.sequence.compareTo(b.sequence));
    var replayed = 0;
    for (final record in pending) {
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
      final intentResult = resolveIntent(record);
      if (intentResult.isErr) {
        return Result<int, AppFailure>.err(intentResult.errorOrNull!);
      }
      Result<void, AppFailure> outcome;
      try {
        outcome = await handler(record, intentResult.valueOrNull!);
      } catch (error) {
        outcome = Result<void, AppFailure>.err(
          UnexpectedFailure.fromTrusted(
            code: 'wal_replay_threw',
            isRetryable: false,
            message: 'WAL replay failed: $error',
          ),
        );
      }
      if (outcome.isErr) {
        return Result<int, AppFailure>.err(outcome.errorOrNull!);
      }
      await markCommitted(record.recordId);
      replayed++;
    }
    return Result<int, AppFailure>.ok(replayed);
  }
}
