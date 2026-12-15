/// The Layer 3 self-host service vocabulary (ZFC-020).
///
/// These are the `Service -> Provider` interfaces the Layer 2 self-host
/// factories (`zuraffa_codegen` #104/#105/#106/#107/#110) consume: a factory
/// codes against the contract and a host supplies the concrete provider. The
/// contracts are pure interfaces — they carry no behavior, so a provider is free
/// to back them with the platform primitive that fits (a monotonic clock, a
/// UUID generator, a SHA-256 implementation, a locale table, a session store).
library;

import '../context/cancellation_token.dart';
import '../context/zfa_context.dart';
import '../failure/app_failure.dart';
import '../failure/result.dart';
import '../signals/zfa_signals.dart';
import 'telemetry_instrumentation.dart';
import 'telemetry_record.dart';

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

/// An asynchronous secure credential store (zuraffa_core#346).
///
/// The seam a host backs with the platform's protected storage (macOS / iOS
/// Keychain, Android Keystore). Unlike the synchronous [SessionService]
/// snapshot, every call crosses that protected boundary, so each answers a
/// typed [Result] instead of throwing across it (AGENTS.md rule 4): a missing
/// entry is `Ok(null)`, a refused platform call is an `Err` carrying its
/// [AppFailure].
///
/// [write] stores [secret] under [key], replacing any previous value; [delete]
/// removes it, and is a no-op success when it is already absent, so a logout
/// path never has to read first.
abstract class SecureCredentialService {
  /// The secret stored under [key], or `null` when absent.
  Future<Result<String?, AppFailure>> read(String key);

  /// Stores [secret] under [key].
  Future<Result<void, AppFailure>> write(String key, String secret);

  /// Removes the secret stored under [key].
  Future<Result<void, AppFailure>> delete(String key);
}

/// The cancellation handle a scheduled callback returns.
///
/// The Layer 3 contract (`zuraffa#2372`) names this `ZfaCancellation`; the
/// kernel's hierarchical cancellation primitive is [CancellationToken], so
/// the contract name is bound to it rather than minting a parallel hierarchy.
typedef ZfaCancellation = CancellationToken;

/// The identity of the process that owns idempotent work (ZFC3-C6).
///
/// A durable idempotency record carries an owner id beside its lease; a worker
/// proving "the lease is still mine" reads [ownerId] from here instead of
/// inventing a per-call identity.
abstract class IdempotencyOwnerService {
  /// A stable identifier for this process, distinct across processes.
  String get ownerId;
}

/// Scheduling backed by a [ClockService] (ZFC3-C6).
///
/// A provider reads time from the host's clock, so a virtual clock in a test
/// makes both members deterministic.
abstract class SchedulerService {
  /// Runs [fire] once after [delay] elapses.
  ///
  /// The returned handle cancels the callback: once cancelled, [fire] never
  /// runs.
  ZfaCancellation schedule(Duration delay, void Function() fire);

  /// Emits the current instant every [period].
  Stream<DateTime> tick(Duration period);
}

/// An observable key/value store (ZFC3-C6).
///
/// Unlike the synchronous [SessionService] snapshot, this port is async and
/// observable: [read] and [write] cross a persistence boundary and [watch]
/// publishes changes to subscribers.
abstract class KeyValueStore {
  /// The value stored under [key], or `null` when absent.
  Future<Result<Object?, AppFailure>> read(String key);

  /// Stores [value] under [key].
  Future<Result<void, AppFailure>> write(String key, Object? value);

  /// Observes the value stored under [key].
  ZfaSignal<Object?> watch(String key);
}

/// A typed telemetry event sink (ZFC-020).
///
/// Distinct from `TelemetryMiddleware`, which taps one pipeline pass with bare
/// string events: this is the service port a host backs with its telemetry
/// backend. [record] accepts one structured [TelemetryRecord]; [flush] hands
/// off whatever the provider buffers and answers a typed outcome.
///
/// [flush] observes [context]: a cancelled token, an elapsed deadline or an
/// exhausted budget answers `Err` with the context's typed [AppFailure] (the
/// same ordered probe as [ZfaContext.abortFailure]) instead of throwing, so a
/// caller never sees a raw exception across this boundary (AGENTS.md rule 4).
abstract class TelemetrySinkService implements TelemetryInstrumentation {
  /// Flushes buffered events, observing [context]'s cancellation, deadline
  /// and budget.
  ///
  /// Draining is provider-specific: a sink with no buffer has nothing to
  /// drain, and a recording provider may keep its evidence for assertions.
  /// What every provider owes the caller is the context's typed failure
  /// rather than a thrown exception.
  Future<Result<void, AppFailure>> flush({required ZfaContext context});
}
