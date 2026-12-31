/// Typed feature-flag evaluation for the runtime kernel (zuraffa_core#350).
///
/// The service is the kernel's single evaluator for remote config: a host
/// hands it the flag snapshot it fetched (and a cache to keep the last good
/// one), and every app reads flags through the typed getters instead of
/// re-deriving targeting and rollout rules itself. It performs no I/O of its
/// own: [refresh] goes through the host-backed [FeatureFlagSource], and the
/// offline fallback goes through the host-backed [FeatureFlagCache].
library;

import '../context/zfa_market_context.dart';
import '../failure/app_failure.dart';
import '../failure/result.dart';
import '../service/zfa_services.dart';
import '../signals/zfa_signals.dart';
import 'zfa_app_version.dart';
import 'zfa_feature_flag.dart';

/// The remote-config transport a host backs for feature flags
/// (zuraffa_core#350).
abstract class FeatureFlagSource {
  /// Fetches the current flag snapshot.
  ///
  /// A transport failure is an `Err` carrying its typed [AppFailure]; the
  /// service then keeps evaluating the last known snapshot, so an offline
  /// device never loses its flags to a failed fetch.
  Future<Result<List<ZfaFeatureFlag>, AppFailure>> fetch();
}

/// The offline snapshot cache a host backs for feature flags
/// (zuraffa_core#350).
///
/// The service reads it once at construction (the last known snapshot of an
/// earlier run) and writes it after every successful fetch, so a cold start
/// without a network still evaluates the flags the device last saw.
abstract class FeatureFlagCache {
  /// The last stored snapshot, or `null` when nothing is cached.
  List<ZfaFeatureFlag>? read();

  /// Stores [flags] as the last known snapshot.
  void write(List<ZfaFeatureFlag> flags);
}

/// Evaluates typed feature flags for one market and rollout cohort
/// (zuraffa_core#350).
///
/// The service resolves one flag for a key through a fixed pipeline:
///
/// 1. the active snapshot, then the compiled-in [defaults];
/// 2. the [ZfaFeatureFlag.killed] kill-switch;
/// 3. market targeting ([ZfaFeatureFlag.countries],
///    [ZfaFeatureFlag.languages], [ZfaFeatureFlag.minAppVersion],
///    [ZfaFeatureFlag.maxAppVersion]);
/// 4. the staged rollout ([ZfaFeatureFlag.rolloutPercentage]), bucketed
///    deterministically from the account or device id.
///
/// A flag that fails any step answers the caller's own default, so a killed or
/// un-targeted flag degrades to the app's safe value instead of disappearing.
/// [watchFlag] exposes the same evaluation as a [ZfaSignal], re-evaluated
/// whenever a snapshot, the market, the app version or the cohort id changes.
final class FeatureFlagService {
  /// Creates a service for [market], bucketing by [accountId] (preferred) or
  /// [deviceId].
  ///
  /// [defaults] are the compiled-in safe values, [source] the remote transport
  /// [refresh] reads, and [cache] the offline snapshot read once now and
  /// written after every successful fetch.
  FeatureFlagService({
    required this._market,
    this._appVersion = '',
    String? accountId,
    String? deviceId,
    Iterable<ZfaFeatureFlag> defaults = const <ZfaFeatureFlag>[],
    this._source,
    this._cache,
  }) : _accountId = accountId ?? '',
       _deviceId = deviceId ?? '',
       _defaults = _byKey(defaults),
       _cached = _byKey(_cache?.read() ?? const <ZfaFeatureFlag>[]);

  ZfaMarketContext _market;
  String _appVersion;
  String _accountId;
  String _deviceId;
  final Map<String, ZfaFeatureFlag> _defaults;
  final FeatureFlagSource? _source;
  final FeatureFlagCache? _cache;

  /// The last known snapshot: the cached one at construction, then every
  /// snapshot applied through [applySnapshot] or a successful [refresh].
  Map<String, ZfaFeatureFlag> _cached;

  /// The live remote snapshot; `null` while offline, so [_cached] is active.
  Map<String, ZfaFeatureFlag>? _remote;

  final Map<String, ZfaSignal<Object?>> _watchers =
      <String, ZfaSignal<Object?>>{};
  final Map<String, Object?> _watcherDefaults = <String, Object?>{};

  /// Incremented per [refresh]; a result whose generation is older than the
  /// current one is superseded and must not apply over the newer snapshot
  /// (zuraffa_core#693).
  int _refreshGeneration = 0;

  /// The market the targeting rules are matched against.
  ZfaMarketContext get market => _market;

  /// Re-targets every evaluation, and re-evaluates the active watches.
  set market(ZfaMarketContext value) {
    _market = value;
    _refreshWatchers();
  }

  /// The running app version, matched against the flag version bounds.
  ///
  /// Empty means unknown: a flag with a version bound does not apply, because
  /// the service cannot prove the device is inside it.
  String get appVersion => _appVersion;

  set appVersion(String value) {
    _appVersion = value;
    _refreshWatchers();
  }

  /// The signed-in account id, the preferred rollout cohort.
  String get accountId => _accountId;

  set accountId(String value) {
    _accountId = value;
    _refreshWatchers();
  }

  /// The device id, the rollout cohort when no account id is known.
  String get deviceId => _deviceId;

  set deviceId(String value) {
    _deviceId = value;
    _refreshWatchers();
  }

  /// The stable cohort identity the rollout bucket is derived from: the
  /// account id when it is known, else the device id, else empty.
  String get cohortId => _accountId.isNotEmpty ? _accountId : _deviceId;

  /// Whether a remote snapshot is active (a successful fetch since the last
  /// [goOffline]).
  bool get isOnline => _remote != null;

  /// The deterministic `0..99` rollout bucket of [flagKey] for this cohort.
  ///
  /// The bucket is FNV-1a 32-bit over `'<flagKey>:<cohortId>'` modulo 100, so
  /// it is stable across runs, devices and platforms (the multiply is done in
  /// 32-bit chunks, so the VM's 64-bit ints and the web's doubles agree).
  /// Without a cohort id there is nothing stable to bucket by, and the answer
  /// is `100` — outside every partial rollout, so a device that has not signed
  /// in yet is only included in a full one.
  int bucketFor(String flagKey) {
    if (cohortId.isEmpty) return 100;
    return _fnv1a32('$flagKey:$cohortId') % 100;
  }

  /// Applies a fetched snapshot: it becomes the active one, replaces the
  /// cached one, is written to the cache, and re-evaluates the watches.
  void applySnapshot(Iterable<ZfaFeatureFlag> flags) {
    final snapshot = flags.toList(growable: false);
    final byKey = _byKey(snapshot);
    _remote = byKey;
    _cached = byKey;
    _cache?.write(snapshot);
    _refreshWatchers();
  }

  /// Drops the remote snapshot: evaluations fall back to the last known
  /// snapshot (the cache), never to nothing.
  void goOffline() {
    _remote = null;
    _refreshWatchers();
  }

  /// Fetches through [source] and applies the snapshot.
  ///
  /// A failed fetch leaves the active snapshot untouched and returns the
  /// transport's typed failure, so an offline device keeps its last flags.
  /// Answers a typed failure when no [FeatureFlagSource] was configured.
  Future<Result<void, AppFailure>> refresh() async {
    final source = _source;
    if (source == null) {
      return Result<void, AppFailure>.err(
        AppFailure.unexpected(
          message: 'FeatureFlagService.refresh needs a FeatureFlagSource',
        ),
      );
    }
    final generation = ++_refreshGeneration;
    final Result<List<ZfaFeatureFlag>, AppFailure> fetched;
    try {
      fetched = await source.fetch();
    } on Object catch (error, stackTrace) {
      // A transport that throws a raw error instead of answering `Err` must
      // not escape `refresh()` as a throw: the service answers a typed
      // failure and keeps the snapshot it had (zuraffa_core#693).
      return Result<void, AppFailure>.err(AppFailure.from(error, stackTrace));
    }
    if (generation != _refreshGeneration) {
      // A newer refresh started after this one: this result is stale and
      // must not apply the older snapshot over the newer one.
      return Result<void, AppFailure>.err(
        AppFailure.interrupted(
          message: 'feature flag refresh superseded by a newer refresh',
          code: 'feature_flag.refresh.superseded',
        ),
      );
    }
    return fetched.fold<Result<void, AppFailure>>((flags) {
      applySnapshot(flags);
      return Result<void, AppFailure>.ok(null);
    }, (failure) => Result<void, AppFailure>.err(failure));
  }

  /// The boolean value of [key], or `null` when no boolean flag applies.
  ///
  /// The absence-preserving form of [boolFlag]: a caller that needs a
  /// fallback folds it in with `??`, which keeps a present-but-false flag
  /// false: `boolFlagOrNull(key) ?? fallback`.
  bool? boolFlagOrNull(String key) {
    final flag = _applicableFlag(key);
    if (flag == null || flag.type != ZfaFeatureFlagType.boolean) return null;
    return flag.boolValue;
  }

  /// The boolean value of [key], or `false` when no boolean flag applies.
  ///
  /// No caller-supplied default (ZFA007): a `bool` parameter would be a
  /// second lifecycle flag beside the flag being read, and the typed getters
  /// answer a fixed zero value for an absent flag ([stringFlag] answers `''`,
  /// [intFlag] `0`). A caller that needs a fallback uses [boolFlagOrNull] and
  /// folds it in with `??` — never with `||`, which would also override a
  /// present-but-false flag.
  bool boolFlag(String key) => boolFlagOrNull(key) ?? false;

  /// The string value of [key], or [orElse].
  String stringFlag(String key, {String orElse = ''}) {
    final flag = _applicableFlag(key);
    if (flag == null || flag.type != ZfaFeatureFlagType.string) return orElse;
    return flag.stringValue;
  }

  /// The integer value of [key], or [orElse].
  int intFlag(String key, {int orElse = 0}) {
    final flag = _applicableFlag(key);
    if (flag == null || flag.type != ZfaFeatureFlagType.integer) return orElse;
    return flag.intValue;
  }

  /// The evaluation of [key] as a reactive signal, or [orElse] when no flag
  /// applies.
  ///
  /// The signal is owned by this service and keyed by [key]: repeated calls
  /// return the same signal, and the first call's [orElse] is the one it falls
  /// back to. It updates on every snapshot, market, version and cohort change.
  ZfaSignal<Object?> watchFlag(String key, {Object? orElse}) {
    final existing = _watchers[key];
    if (existing != null) return existing;
    _watcherDefaults[key] = orElse;
    final signal = ZfaSignal<Object?>(this, _evaluate(key, orElse));
    _watchers[key] = signal;
    return signal;
  }

  Map<String, ZfaFeatureFlag> get _active => _remote ?? _cached;

  ZfaFeatureFlag? _applicableFlag(String key) {
    final flag = _active[key] ?? _defaults[key];
    if (flag == null) return null;
    if (flag.killed) return null;
    if (!_targetsMarket(flag)) return null;
    if (!_inRollout(flag)) return null;
    return flag;
  }

  Object? _evaluate(String key, Object? orElse) {
    final flag = _applicableFlag(key);
    if (flag == null) return orElse;
    return switch (flag.type) {
      ZfaFeatureFlagType.boolean => flag.boolValue,
      ZfaFeatureFlagType.string => flag.stringValue,
      ZfaFeatureFlagType.integer => flag.intValue,
    };
  }

  void _refreshWatchers() {
    // A watch created from a signal listener while this dispatch runs mutates
    // the map; iterate a copy so that stays legal.
    for (final entry in _watchers.entries.toList(growable: false)) {
      entry.value.value = _evaluate(entry.key, _watcherDefaults[entry.key]);
    }
  }

  bool _targetsMarket(ZfaFeatureFlag flag) {
    if (flag.countries.isNotEmpty &&
        !flag.countries.any(
          (country) =>
              country.toUpperCase() == _market.countryCode.toUpperCase(),
        )) {
      return false;
    }
    if (flag.languages.isNotEmpty &&
        !flag.languages.any(
          (language) => _matchesLanguage(language, _market.languageTag),
        )) {
      return false;
    }
    if (flag.minAppVersion.isNotEmpty &&
        (_appVersion.trim().isEmpty ||
            compareAppVersions(_appVersion, flag.minAppVersion) < 0)) {
      return false;
    }
    if (flag.maxAppVersion.isNotEmpty &&
        (_appVersion.trim().isEmpty ||
            compareAppVersions(_appVersion, flag.maxAppVersion) > 0)) {
      return false;
    }
    return true;
  }

  bool _inRollout(ZfaFeatureFlag flag) {
    if (flag.rolloutPercentage >= 100) return true;
    if (flag.rolloutPercentage <= 0) return false;
    return bucketFor(flag.key) < flag.rolloutPercentage;
  }

  static bool _matchesLanguage(String prefix, String tag) {
    // Both sides are canonicalized first: a platform hands language tags with
    // `_` separators and non-canonical casing (`zh_Hant_TW`), and a raw
    // `startsWith` on the lowercase form misses the script prefix. The
    // canonical forms already agree on case, so no further folding is needed.
    final String normalizedPrefix = I18nService.normalizeLocaleTag(prefix);
    final String normalizedTag = I18nService.normalizeLocaleTag(tag);
    return normalizedTag == normalizedPrefix ||
        normalizedTag.startsWith('$normalizedPrefix-');
  }

  static Map<String, ZfaFeatureFlag> _byKey(Iterable<ZfaFeatureFlag> flags) {
    final byKey = <String, ZfaFeatureFlag>{};
    for (final flag in flags) {
      byKey[flag.key] = flag;
    }
    return byKey;
  }
}

/// The 32-bit FNV-1a hash of [input].
///
/// The 32-bit multiply is split into 16-bit halves so no intermediate product
/// exceeds 2^53: the result is identical on the VM (64-bit ints) and on the
/// web (IEEE-754 doubles), which is what makes a rollout bucket the same on
/// every platform a user signs in from.
int _fnv1a32(String input) {
  var hash = 0x811c9dc5;
  for (final unit in input.codeUnits) {
    hash ^= unit;
    hash = _multiply32(hash, 0x01000193);
  }
  return hash;
}

/// `(a * b) mod 2^32`, computed without a product above 2^53.
int _multiply32(int a, int b) {
  final low = a & 0xFFFF;
  final high = a >> 16;
  return ((high * b % 0x10000) * 0x10000 + low * b) % 0x100000000;
}
