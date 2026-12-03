/// against (ZFC-020 / arrrrny/zuraffa_core#66).
///
/// These are the hand-written Layer 1 seams the self-host emitters in
/// `zuraffa_codegen` (ZCG-011 axis factories) consume: a Layer 3 provider is a
/// `final class` that `implements` one of these interfaces. They carry no
/// implementation — a provider (production or deterministic test double) lives
/// in Layer 3 — so each is an `abstract interface class` with zero runtime
/// behavior and zero tool-time dependencies (AGENTS.md rules 1 and 3).
library;

/// A wall-clock / monotonic time source (the `clock` capability).
///
/// The production provider reads the system clock; a deterministic
/// [VirtualClock]-style provider (Layer 3) returns a fixed, advanceable time so
/// a test never depends on real elapsed time.
abstract interface class ClockService {
  /// The current time.
  DateTime now();

  /// Completes after [duration] has elapsed (or immediately on a virtual clock
  /// that is advanced explicitly).
  Future<void> sleep(Duration duration);
}

/// A unique id generator (the `randomId` capability).
///
/// The production provider mints a UUID; a seeded provider (Layer 3) yields a
/// deterministic sequence so a test's ids are reproducible.
abstract interface class RandomIdService {
  /// A fresh, unique id.
  String nextId();
}

/// A content-hashing capability (the `cryptoHash` capability).
///
/// The production provider hashes [bytes] with SHA-256 and returns the lowercase
/// hex digest. The interface names no crypto package so the Layer 1 floor stays
/// free of tool-time / driver dependencies (AGENTS.md rule 1).
abstract interface class CryptoHashService {
  /// The lowercase hex SHA-256 digest of [bytes].
  String sha256(List<int> bytes);
}

/// A localization lookup (the `i18n` capability).
///
/// The production provider loads locale tables; a map-backed provider (Layer 3)
/// resolves keys from an in-memory table so a test pins its own strings.
abstract interface class I18nService {
  /// The active locale tag, e.g. `en`.
  String get activeLocale;

  /// The localized string for [key], interpolated with [params] when given.
  String t(String key, [Map<String, Object?>? params]);
}

/// A session token store (the `session` capability).
///
/// The production provider persists tokens; an in-memory provider (Layer 3)
/// holds them for the process lifetime so a test never touches disk.
abstract interface class SessionService {
  /// The value stored under [key], or `null` when absent.
  String? read(String key);

  /// Stores [value] under [key].
  Future<void> write(String key, String value);

  /// Removes every stored token.
  Future<void> clear();
}
