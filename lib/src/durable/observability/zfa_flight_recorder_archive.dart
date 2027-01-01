part of 'zfa_flight_recorder.dart';

/// A persistence seam for a flight recorder's ring buffer (issue #351).
///
/// The recorder owns the bounding policy (entry and byte caps); the archive
/// only stores what it is handed, so a disk-backed implementation is a plain
/// adapter and the kernel stays free of `dart:io` (AGENTS.md effect-domain
/// layout). [read] returns the last persisted ring, oldest first.
abstract interface class ZfaFlightRecorderArchive {
  /// The persisted ring, oldest first.
  List<ZfaFlightRecord> read();

  /// Replaces the persisted ring with [records].
  void write(List<ZfaFlightRecord> records);

  /// Drops everything persisted.
  void clear();
}

/// The in-memory [ZfaFlightRecorderArchive] used by proofs and tests.
///
/// It keeps its own copy of every written list, so a caller mutating the list
/// it passed cannot rewrite the archive behind the recorder's back.
final class InMemoryFlightRecorderArchive implements ZfaFlightRecorderArchive {
  List<ZfaFlightRecord> _records = const <ZfaFlightRecord>[];

  @override
  List<ZfaFlightRecord> read() => List<ZfaFlightRecord>.unmodifiable(_records);

  @override
  void write(List<ZfaFlightRecord> records) {
    _records = List<ZfaFlightRecord>.of(records);
  }

  @override
  void clear() {
    _records = const <ZfaFlightRecord>[];
  }
}
