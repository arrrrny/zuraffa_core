/// The Layer 3 self-host service vocabulary (ZFC-020).
///
/// These are the `Service -> Provider` interfaces the Layer 2 self-host
/// factories (`zuraffa_codegen` #104/#105/#106/#107/#110) consume: a factory
/// codes against the contract and a host supplies the concrete provider. The
/// contracts are pure interfaces — they carry no behavior, so a provider is free
/// to back them with the platform primitive that fits (a monotonic clock, a
/// UUID generator, a SHA-256 implementation, a locale table, a session store).
library;

/// A monotonic time source and a cancellable sleep (ZFC-020).
///
/// [now] is the current instant; [sleep] pauses for [duration] and completes
/// when the pause elapses. A provider backed by a virtual clock (tests,
/// replays) advances only when told to, so time-dependent flows stay
/// deterministic.
abstract class ClockService {
  /// The current instant.
  DateTime now();

  /// Completes after [duration] has elapsed.
  Future<void> sleep(Duration duration);
}

/// A generator of unique identifiers (ZFC-020).
abstract class RandomIdService {
  /// Returns a fresh identifier, unique among all ids this provider issues.
  String nextId();
}

/// A content-hashing provider (ZFC-020).
abstract class CryptoHashService {
  /// Returns the lowercase hex SHA-256 digest of [bytes].
  String sha256(List<int> bytes);
}

/// A localization provider (ZFC-020).
abstract class I18nService {
  /// The active locale tag (e.g. `en`, `tr-TR`).
  String get activeLocale;

  /// Translates [key], interpolating [params] into the localized template.
  String t(String key, [Map<String, Object?>? params]);
}

/// A key/value session store (ZFC-020).
///
/// The contract is a synchronous snapshot: [read] observes the value most
/// recently [write]n, and [clear] drops every entry. A provider may persist to
/// an async backend behind this synchronous surface.
abstract class SessionService {
  /// The value stored under [key], or `null` when absent.
  Object? read(String key);

  /// Stores [value] under [key].
  void write(String key, Object? value);

  /// Removes every stored entry.
  void clear();
}
