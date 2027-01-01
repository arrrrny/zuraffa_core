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
part 'zfa_services_plural.dart';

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

/// A localization provider (ZFC-020, extended by zuraffa_core#347).
///
/// Beyond a flat key/value lookup, a provider resolves a key through a
/// deterministic BCP-47 fallback chain, expands ICU plural/select messages,
/// and applies OTA translation overlays at runtime so a correction ships
/// without an app-store resubmission.
abstract class I18nService {
  /// The active locale tag (e.g. `en`, `tr-TR`).
  String get activeLocale;

  /// The locale every resolution chain ends at.
  String get defaultLocale;

  /// Translates [key], interpolating [params] into the localized template.
  String t(String key, [Map<String, Object?>? params]);

  /// The deterministic chain [resolve] walks, most specific first.
  ///
  /// `lang-Script-Region -> lang-Script -> lang-Region -> lang ->
  /// defaultLocale`, with absent subtags skipped and duplicates collapsed;
  /// [fallbackChainFor] is the canonical derivation from [activeLocale] and
  /// [defaultLocale].
  List<String> get fallbackChain;

  /// Resolves [key] through [fallbackChain].
  ///
  /// Returns the value of the first chain step that knows [key], or `null`
  /// when no step does.
  String? resolve(String key);

  /// Translates [key] as an ICU plural/select message.
  ///
  /// [count] selects the CLDR plural category of [activeLocale] (`zero`,
  /// `one`, `two`, `few`, `many`, `other`); [params] fill `{name}`
  /// placeholders and `select` arguments. A missing category falls back to
  /// `other`.
  String plural(String key, num count, [Map<String, Object?>? params]);

  /// Applies an OTA translation overlay: [messages] replaces catalog entries
  /// at runtime.
  ///
  /// Completes once subsequent [t], [resolve] and [plural] reads observe the
  /// overlay.
  Future<void> applyOverlay(Map<String, String> messages);

  /// Publishes every applied overlay, so a listener can react when an OTA
  /// patch lands.
  Stream<Map<String, String>> get overlayUpdates;

  /// The deterministic BCP-47 fallback chain for [locale].
  ///
  /// `lang-Script-Region -> lang-Script -> lang-Region -> lang ->
  /// [defaultLocale]`, built from the tag's language, script (four letters) and
  /// region (two letters or three digits) subtags:
  /// - script and region: `zh-Hant-TW`, `zh-Hant`, `zh-TW`, `zh`, default;
  /// - script only: `sr-Latn`, `sr`, default;
  /// - region only: `tr-TR`, `tr`, default;
  /// - neither: `en`, default.
  ///
  /// Absent steps are skipped, the chain never repeats a tag (a locale equal
  /// to the default appears once), and an empty [locale] yields only the
  /// default. Both tags are canonicalized with [normalizeLocaleTag] first, so
  /// a platform spelling with underscores or non-canonical casing
  /// (`en_TR`, `zh_Hant_TW`) resolves exactly like its BCP-47 spelling;
  /// extensions and variants after the script/region prefix are dropped.
  static List<String> fallbackChainFor(String locale, {String? defaultLocale}) {
    final List<String> chain = <String>[];
    void add(String tag) {
      if (tag.isNotEmpty && !chain.contains(tag)) {
        chain.add(tag);
      }
    }

    final List<String> subtags = normalizeLocaleTag(locale).split('-');
    final String language = subtags.first;
    String? script;
    String? region;
    if (language.isNotEmpty) {
      for (final String subtag in subtags.skip(1)) {
        if (script == null && _isScriptSubtag(subtag)) {
          script = subtag;
        } else if (region == null && _isRegionSubtag(subtag)) {
          region = subtag;
        } else {
          break;
        }
      }
    }
    if (script != null && region != null) {
      add('$language-$script-$region');
      // CLDR drops the region before the script: `zh-Hant` is the parent of
      // `zh-Hant-TW`, so a Traditional Chinese region never falls straight
      // from `zh-TW` to Simplified `zh`.
      add('$language-$script');
      add('$language-$region');
    } else if (script != null) {
      add('$language-$script');
    } else if (region != null) {
      add('$language-$region');
    }
    add(language);
    if (defaultLocale != null) {
      add(normalizeLocaleTag(defaultLocale));
    }
    return chain;
  }

  /// The canonical BCP-47 spelling of [tag].
  ///
  /// `_` separators become `-` and each subtag gets its canonical case: the
  /// language is lower-cased, a four-letter script is Titlecased, a two-letter
  /// region is upper-cased (a three-digit region is digits already) and every
  /// other subtag is lower-cased. An empty tag stays empty, and a leading
  /// separator still means "no language".
  static String normalizeLocaleTag(String tag) {
    final List<String> subtags = tag.split(RegExp(r'[-_]'));
    final List<String> normalized = <String>[];
    // A one-letter subtag after the language is a singleton extension key
    // (`-u-`, `-t-`) or the private-use marker (`-x-`). Once one is seen every
    // following subtag is extension/private-use content and is lower-cased, so
    // a two-letter key like `ca` is not read as a region and a four-letter
    // type like `test` is not read as a script.
    var inSingleton = false;
    for (var index = 0; index < subtags.length; index++) {
      final String subtag = subtags[index];
      if (subtag.isEmpty) {
        // A leading separator keeps the empty language position, so parsing
        // still sees "no language"; later empty segments are dropped.
        if (index == 0) normalized.add('');
        continue;
      }
      if (index == 0) {
        normalized.add(subtag.toLowerCase());
        continue;
      }
      if (subtag.length == 1) inSingleton = true;
      if (inSingleton) {
        normalized.add(subtag.toLowerCase());
      } else if (_isScriptSubtag(subtag)) {
        normalized.add(
          subtag[0].toUpperCase() + subtag.substring(1).toLowerCase(),
        );
      } else if (_isRegionSubtag(subtag)) {
        normalized.add(subtag.toUpperCase());
      } else {
        normalized.add(subtag.toLowerCase());
      }
    }
    return normalized.join('-');
  }

  /// The CLDR cardinal plural category of [count] in [locale]: exactly one of
  /// `zero`, `one`, `two`, `few`, `many` and `other`.
  ///
  /// An ICU message selects on this category, so a provider resolves
  /// `plural(...)` through this one shared engine instead of hand-writing a
  /// partial parser per app. The rules are the CLDR cardinal rules for the
  /// major global language families: Arabic and Hebrew, the Slavic languages,
  /// French/Romanian/Spanish/Portuguese, the Baltic and Celtic languages,
  /// Hindi-Urdu, the CJK languages, and the English-shaped `one`/`other` rule
  /// as the fallback for any language without a specific rule (which also
  /// covers the Turkic languages). A count with a fractional part is
  /// classified with the CLDR operands (visible fraction digits and the
  /// fraction itself), so `1.5` is `other` in Russian and `many` in Czech.
  /// A non-finite count (NaN or an infinity) has no CLDR category: `other`.
  static String pluralCategoryFor(String locale, num count) {
    if (!count.isFinite) return 'other';
    final _PluralOperands operands = _PluralOperands.of(count);
    final List<String> subtags = normalizeLocaleTag(locale).split('-');
    final String language = subtags.first;
    return switch (language) {
      'ar' => _pluralArabic(operands),
      'he' => _pluralHebrew(operands),
      'ru' || 'uk' || 'be' => _pluralEastSlavic(operands),
      'sr' || 'hr' || 'bs' => _pluralSerbianCroatian(operands),
      'pl' => _pluralPolish(operands),
      'cs' || 'sk' => _pluralCzechSlovak(operands),
      'sl' => _pluralSlovenian(operands),
      'lt' => _pluralLithuanian(operands),
      'lv' => _pluralLatvian(operands),
      'ga' => _pluralIrish(operands),
      'cy' => _pluralWelsh(operands),
      'fr' => _pluralFrench(operands),
      'ro' => _pluralRomanian(operands),
      'es' => _pluralSpanish(operands),
      'pt' => _pluralPortuguese(
        operands,
        european: subtags.skip(1).contains('PT'),
      ),
      'hi' => _pluralHindi(operands),
      'zh' || 'ja' || 'ko' || 'th' || 'vi' || 'id' || 'ms' => 'other',
      _ => _pluralOneOther(operands),
    };
  }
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

/// Optional extension of [KeyValueStore] for backends that support key
/// deletion and key enumeration without tombstone emulation.
abstract interface class RemovableKeyValueStore implements KeyValueStore {
  /// Removes [key] from the store; deleting an absent key is a no-op `Ok`.
  Future<Result<void, AppFailure>> delete(String key);

  /// Returns every currently stored key (unmodifiable snapshot).
  Future<Result<List<String>, AppFailure>> keys();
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
