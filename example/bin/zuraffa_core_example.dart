import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:isolate';
import 'dart:typed_data';

import 'package:zuraffa_core/testing.dart';
import 'package:zuraffa_core/zuraffa_core.dart';

// Relative imports (not `package:`) so the editor's Dart language server
// resolves the generated part-file classes without depending on the nested
// example package being registered as an analysis root.
// ignore: avoid_relative_lib_imports
import '../lib/product.dart';
// ignore: avoid_relative_lib_imports
import '../lib/load_price_intent.dart';

// ---------------------------------------------------------------------------
// Use cases (ZFC-006): one async, one sync, one stream, one background.
// ---------------------------------------------------------------------------

/// Async request/response: the intent in, the price out. `execute` is the only
/// method a use case implements — `call` owns the cancellation checkpoint.
final class LoadPriceUseCase extends ZfaUseCase<LoadPriceIntent, double> {
  const LoadPriceUseCase();

  @override
  Future<double> execute(LoadPriceIntent intent, ZfaContext ctx) async =>
      switch (intent.sku) {
        'SKU-1' => 12.5,
        'SKU-2' => 99.0,
        _ => throw AppFailure.notFound(message: 'unknown sku ${intent.sku}'),
      };
}

/// A use case that produces a [Product] from an intent — used to drive the
/// [ZfaController] (whose bound is `ZfaUseCase<ZorphyIntentBase, D>`).
final class _ProductUseCase extends ZfaUseCase<ZorphyIntentBase, Product> {
  const _ProductUseCase();

  @override
  Future<Product> execute(ZorphyIntentBase intent, ZfaContext ctx) async =>
      Product.fromTrusted(id: 'p1', name: 'Lamp', price: 40);
}

/// Sync request/response: same contract, no `Future`.
final class LookupSkuUseCase extends ZfaSyncUseCase<LoadPriceIntent, String> {
  const LookupSkuUseCase();

  @override
  String execute(LoadPriceIntent intent, ZfaContext ctx) => 'sku:${intent.sku}';
}

/// Streaming: emits one value per character of the sku, re-checking the
/// context before each emission.
final class StreamSkuUseCase extends ZfaStreamUseCase<LoadPriceIntent, String> {
  const StreamSkuUseCase();

  @override
  Stream<String> execute(LoadPriceIntent intent, ZfaContext ctx) async* {
    for (final ch in intent.sku.split('')) {
      await Future<void>.delayed(Duration.zero);
      yield ch;
    }
  }
}

/// Background: awaited to completion, value discarded.
final class RecordAccessUseCase
    extends ZfaBackgroundUseCase<LoadPriceIntent, int> {
  const RecordAccessUseCase();

  @override
  Future<int> execute(LoadPriceIntent intent, ZfaContext ctx) async {
    await Future<void>.delayed(Duration.zero);
    return intent.sku.length;
  }
}

/// A pipeline handler: the use case's outcome as a typed [Result], which is
/// the shape every [ZfaHandler] returns. `call` already returns a `Result`
/// (zuraffa_core#73), so it is returned directly — no re-wrapping.
Future<Result<double, AppFailure>> loadPrice(
  LoadPriceIntent intent,
  ZfaContext ctx,
) => const LoadPriceUseCase().call(intent, ctx);

/// A pipeline layer that records the pass it intercepted.
final class RecordingMiddleware
    implements ZfaMiddleware<LoadPriceIntent, double> {
  const RecordingMiddleware(this.trace);

  final List<String> trace;

  @override
  Future<Result<double, AppFailure>> intercept(
    LoadPriceIntent input,
    ZfaContext context,
    ZfaNext<LoadPriceIntent, double> next,
  ) {
    trace.add('recording');
    return next(input, context);
  }
}

// ---------------------------------------------------------------------------
// Proof-layer fixtures (ZFC-016).
// ---------------------------------------------------------------------------

/// A seeded mutant for the proof harness: the "mutant" returns a different
/// payload so the harness can kill it.
final class _OffByOneMutant implements ZfaSeededMutant {
  const _OffByOneMutant();

  @override
  String get id => 'EX-001';

  @override
  String get description => 'price off by one';

  @override
  Map<String, Object?> observe(ZfaMutantVariant variant) {
    final price = variant == ZfaMutantVariant.mutant ? 13.5 : 12.5;
    return <String, Object?>{'price': price};
  }
}

/// A service provider used to exercise [ClockService] / [RandomIdService] /
/// [CryptoHashService] / [I18nService] / [SessionService] together.
final class _FakeServices {
  final ZfaVirtualClock _clock = ZfaVirtualClock(0);
  var _seq = 0;
  final Map<String, Object?> _session = <String, Object?>{};

  ClockService get clock => _ClockProvider(_clock);
  RandomIdService get ids => _IdProvider(this);
  CryptoHashService get hash => const _HashProvider();
  I18nService get i18n => const _I18nProvider();
  SessionService get session => _SessionProvider(_session);

  String nextId() => 'id-${_seq++}';
}

final class _ClockProvider implements ClockService {
  const _ClockProvider(this._clock);
  final ZfaVirtualClock _clock;
  @override
  DateTime now() => _clock.now;
  @override
  Future<void> sleep(Duration duration) async {
    _clock.advance(duration);
  }
}

final class _IdProvider implements RandomIdService {
  const _IdProvider(this._parent);
  final _FakeServices _parent;
  @override
  String nextId() => _parent.nextId();
}

final class _HashProvider implements CryptoHashService {
  const _HashProvider();
  @override
  String sha256(List<int> bytes) {
    // A tiny stand-in: real impl would use dart:convert + crypto.
    final view = Uint8List.fromList(bytes);
    return base64Encode(view).replaceAll('=', '').toLowerCase();
  }
}

final class _I18nProvider implements I18nService {
  const _I18nProvider();
  @override
  String get activeLocale => 'en';
  @override
  String get defaultLocale => 'en';
  @override
  List<String> get fallbackChain =>
      I18nService.fallbackChainFor(activeLocale, defaultLocale: defaultLocale);
  @override
  String t(String key, [Map<String, Object?>? params]) {
    final p = params ?? const <String, Object?>{};
    return '$key:${p['sku'] ?? ''}';
  }

  @override
  String? resolve(String key) => null;

  @override
  String plural(String key, num count, [Map<String, Object?>? params]) {
    final p = params ?? const <String, Object?>{};
    return '$key:$count:${p['sku'] ?? ''}';
  }

  @override
  Future<void> applyOverlay(Map<String, String> messages) =>
      Future<void>.value();

  @override
  Stream<Map<String, String>> get overlayUpdates =>
      const Stream<Map<String, String>>.empty();
}

final class _SessionProvider implements SessionService {
  const _SessionProvider(this._map);
  final Map<String, Object?> _map;
  @override
  Object? read(String key) => _map[key];
  @override
  void write(String key, Object? value) => _map[key] = value;
  @override
  void clear() => _map.clear();
}

// ---------------------------------------------------------------------------
// Additional host fakes: services, navigation, sync transport, codecs, module.
// ---------------------------------------------------------------------------

/// An observable [KeyValueStore] over an in-memory map.
final class _MemoryKeyValueStore implements KeyValueStore {
  final Map<String, Object?> _values = <String, Object?>{};
  final Map<String, ZfaSignal<Object?>> _signals =
      <String, ZfaSignal<Object?>>{};
  final Object _owner = Object();

  @override
  Future<Result<Object?, AppFailure>> read(String key) async =>
      Result<Object?, AppFailure>.ok(_values[key]);

  @override
  Future<Result<void, AppFailure>> write(String key, Object? value) async {
    _values[key] = value;
    _signals.putIfAbsent(key, () => ZfaSignal<Object?>(_owner, null)).value =
        value;
    return const Result<void, AppFailure>.ok(null);
  }

  @override
  ZfaSignal<Object?> watch(String key) =>
      _signals.putIfAbsent(key, () => ZfaSignal<Object?>(_owner, _values[key]));
}

/// A [SchedulerService] driven by a virtual clock.
final class _VirtualScheduler implements SchedulerService {
  _VirtualScheduler(this._clock);

  final ZfaVirtualClock _clock;

  @override
  ZfaCancellation schedule(Duration delay, void Function() fire) {
    final token = CancellationToken();
    _clock.advance(delay);
    if (!token.isCancelled) fire();
    return token;
  }

  @override
  Stream<DateTime> tick(Duration period) async* {
    for (var i = 0; i < 2; i++) {
      _clock.advance(period);
      yield _clock.now;
    }
  }
}

/// The process identity a durable idempotency record carries.
final class _OwnerService implements IdempotencyOwnerService {
  const _OwnerService();

  @override
  String get ownerId => 'example-owner';
}

/// A pure projection of feature state into a view model.
final class _ProductPresenter
    implements ZfaPresenter<ZfaFeatureState<Product>, String> {
  const _ProductPresenter();

  @override
  String present(ZfaFeatureState<Product> state) => 'products:${state.length}';
}

/// A route guard that requires a path parameter.
final class _ProductGuard extends ZfaRouteGuard {
  const _ProductGuard();

  @override
  FutureOr<bool> canActivate(ZfaRouteState state, ZfaContext context) =>
      state.pathParameters['id'] != null;

  @override
  FutureOr<String?> onRejected(ZfaRouteState state, ZfaContext context) =>
      '/not-found';
}

/// A generated-style typed parameter object.
final class _ProductRouteParams extends ZfaRouteParams {
  const _ProductRouteParams(this.id);

  final String id;
}

/// A [ZfaNavigationPort] over an in-memory stack.
final class _MemoryNavigationPort implements ZfaNavigationPort {
  final List<String> _stack = <String>['/'];
  final StreamController<ZfaRouteState> _states =
      StreamController<ZfaRouteState>.broadcast();
  bool _disposed = false;

  ZfaRouteState _stateFor(
    String name,
    Map<String, String> pathParameters,
    Map<String, String> queryParameters,
  ) => ZfaRouteState.fromTrusted(
    location: name,
    path: name,
    matchedLocation: name,
    pathParameters: pathParameters,
    queryParameters: queryParameters,
  );

  @override
  ZfaRouteState get currentState => _stateFor(
    _stack.last,
    const <String, String>{},
    const <String, String>{},
  );

  @override
  List<ZfaRouteState> get windowStates => <ZfaRouteState>[currentState];

  @override
  Stream<ZfaRouteState> get stateStream => _states.stream;

  Future<Result<void, AppFailure>> _move(
    String name,
    Map<String, String> pathParameters,
    Map<String, String> queryParameters, {
    required bool replace,
  }) {
    if (_disposed) {
      return Future<Result<void, AppFailure>>.value(
        Result<void, AppFailure>.err(
          AppFailure.policyDenied(message: 'navigation port disposed'),
        ),
      );
    }
    if (replace) {
      _stack[_stack.length - 1] = name;
    } else {
      _stack.add(name);
    }
    _states.add(_stateFor(name, pathParameters, queryParameters));
    return Future<Result<void, AppFailure>>.value(
      const Result<void, AppFailure>.ok(null),
    );
  }

  @override
  Future<Result<void, AppFailure>> goNamed(
    String name, {
    Map<String, String> pathParameters = const <String, String>{},
    Map<String, String> queryParameters = const <String, String>{},
    required ZfaContext context,
  }) {
    _stack
      ..clear()
      ..add(name);
    return _move(name, pathParameters, queryParameters, replace: true);
  }

  @override
  Future<Result<void, AppFailure>> pushNamed(
    String name, {
    Map<String, String> pathParameters = const <String, String>{},
    Map<String, String> queryParameters = const <String, String>{},
    required ZfaContext context,
  }) => _move(name, pathParameters, queryParameters, replace: false);

  @override
  Future<Result<void, AppFailure>> replaceNamed(
    String name, {
    Map<String, String> pathParameters = const <String, String>{},
    Map<String, String> queryParameters = const <String, String>{},
    required ZfaContext context,
  }) => _move(name, pathParameters, queryParameters, replace: true);

  @override
  Future<Result<void, AppFailure>> goNamedScoped(
    String name, {
    String windowId = 'main',
    String? tabId,
    String? profileId,
    Map<String, String> pathParameters = const <String, String>{},
    Map<String, String> queryParameters = const <String, String>{},
    required ZfaContext context,
  }) {
    _stack
      ..clear()
      ..add(name);
    return _move(name, pathParameters, queryParameters, replace: true);
  }

  @override
  Future<Result<void, AppFailure>> openDeepLink(
    Uri uri, {
    required ZfaContext context,
  }) {
    if (_disposed) {
      return Future<Result<void, AppFailure>>.value(
        Result<void, AppFailure>.err(
          AppFailure.policyDenied(message: 'navigation port disposed'),
        ),
      );
    }
    final path = uri.path.isEmpty ? uri.toString() : uri.path;
    _stack
      ..clear()
      ..add(path);
    _states.add(
      ZfaRouteState.fromTrusted(
        location: uri.toString(),
        path: path,
        matchedLocation: path,
        ingress: ZfaRouteIngress.deepLink,
        sourceUri: uri.toString(),
      ),
    );
    return Future<Result<void, AppFailure>>.value(
      const Result<void, AppFailure>.ok(null),
    );
  }

  @override
  Future<Result<void, AppFailure>> pop(ZfaContext context) {
    if (_stack.length > 1) _stack.removeLast();
    return Future<Result<void, AppFailure>>.value(
      const Result<void, AppFailure>.ok(null),
    );
  }

  @override
  Future<void> dispose() async {
    _disposed = true;
    await _states.close();
  }
}

/// The caller-owned codec a reaction dead letter persists intents through.
final class _LoadPriceIntentCodec implements ZfaReactionIntentCodec {
  const _LoadPriceIntentCodec();

  @override
  String intentName(Object? intent) => 'LoadPriceIntent';

  @override
  Map<String, Object?> encode(Object? intent) => intent is LoadPriceIntent
      ? <String, Object?>{'sku': intent.sku}
      : const <String, Object?>{};

  @override
  Object? decode(String intentName, Map<String, Object?> wire) =>
      LoadPriceIntent(sku: (wire['sku'] as String?) ?? '');
}

/// The remote side of a sync loop, kept in memory.
final class _MemorySyncTransport implements ZfaSyncTransport<Product, String> {
  final List<Map<String, ZorphyPatch<Product>>> pushes =
      <Map<String, ZorphyPatch<Product>>>[];

  @override
  Future<Result<ZfaSyncPull<Product, String>, AppFailure>> remotePatches({
    String? cursor,
  }) async => Result<ZfaSyncPull<Product, String>, AppFailure>.ok(
    ZfaSyncPull<Product, String>(
      patches: const <String, ZorphyPatch<Product>>{},
      cursor: cursor ?? 'cursor-1',
    ),
  );

  @override
  Future<Result<void, AppFailure>> push(
    Map<String, ZorphyPatch<Product>> patches, {
    required String idempotencyKey,
  }) async {
    pushes.add(patches);
    return const Result<void, AppFailure>.ok(null);
  }
}

/// A module exercising the three bootstrap phases and reverse teardown.
final class _ExampleModule extends ZfaModule {
  _ExampleModule(this.log);

  final List<String> log;

  @override
  String get id => 'example';

  @override
  void registerDescriptors(ZfaTypeRegistry registry) {
    registry.register(Product.descriptor);
    log.add('register');
  }

  @override
  void configure(ZfaBootstrapBuilder builder) {
    builder.registerFailureClassifier(
      (error, stackTrace) => error is FormatException
          ? AppFailure.boundaryViolation(
              message: 'bad format',
              violations: const <FieldViolation>[],
            )
          : null,
    );
    builder.registerReaction((bus) {
      bus.onSuccess<LoadPriceIntent, String>(
        (intent, output) => LoadPriceIntent(sku: 'next'),
        reactionId: 'module',
      );
    });
    builder.registerTaskRegistrar((registry, runner) {
      registry.register<int, int>(
        taskName: 'moduleTask',
        decodeInitialInput: (wire) => wire['v']! as int,
        buildTask: _doubleTask,
      );
    });
    builder.registerBackgroundSchedule(
      const ZfaBackgroundSchedule(
        id: 'example-wakeup',
        taskName: 'moduleTask',
        interval: Duration(minutes: 15),
      ),
    );
    log.add('configure');
  }

  @override
  Future<Result<void, AppFailure>> start(ZfaContext context) async {
    log.add('start');
    return const Result<void, AppFailure>.ok(null);
  }

  @override
  Future<void> stop() async {
    log.add('stop');
  }
}

/// A deterministic backoff for the reaction retry policy.
Duration _retryBackoff(int attempt) => Duration.zero;

/// One two-field durable task: a single doubling phase.
ZfaTask<int, int> _doubleTask(int input) => ZfaTask<int, int>(
  name: 'doubleTask',
  version: 1,
  input: input,
  extractIdentity: (value) => <String, Object?>{'value': value},
  encodeInitialInput: (value) => <String, Object?>{'v': value},
  decodeFinalOutput: (wire) => wire['v']! as int,
  phases: <ZfaTaskPhase<Object?, Object?>>[
    ZfaTaskPhase<int, int>(
      name: 'double',
      decodeInput: (wire) => wire['v']! as int,
      encodeInput: (value) => <String, Object?>{'v': value},
      decodeOutput: (wire) => wire['v']! as int,
      encodeOutput: (value) => <String, Object?>{'v': value},
      execute: (value, ZfaPhaseRuntime runtime) async {
        await runtime.renewLease();
        final doubled = await runtime.memoize<int>(
          key: 'double',
          toWire: (v) => <String, Object?>{'v': v},
          fromWire: (wire) => wire['v']! as int,
          compute: () async => value * 2,
        );
        return Result<int, AppFailure>.ok(doubled);
      },
    ).erased,
  ],
);

/// A declarative durable use case over the same runner.
final class _DurableLoadPrice
    extends ZfaDurableUseCase<LoadPriceIntent, double> {
  const _DurableLoadPrice(super.runner);

  @override
  ZfaTask<LoadPriceIntent, double> buildTask(LoadPriceIntent input) =>
      ZfaTask<LoadPriceIntent, double>(
        name: 'durableLoadPrice',
        version: 1,
        input: input,
        extractIdentity: (intent) => <String, Object?>{'sku': intent.sku},
        encodeInitialInput: (intent) => <String, Object?>{'sku': intent.sku},
        decodeFinalOutput: (wire) => (wire['price']! as num).toDouble(),
        phases: <ZfaTaskPhase<Object?, Object?>>[
          ZfaTaskPhase<LoadPriceIntent, double>(
            name: 'price',
            decodeInput: (wire) =>
                LoadPriceIntent(sku: (wire['sku'] as String?) ?? ''),
            encodeInput: (intent) => <String, Object?>{'sku': intent.sku},
            decodeOutput: (wire) => (wire['price']! as num).toDouble(),
            encodeOutput: (price) => <String, Object?>{'price': price},
            execute: (intent, runtime) async {
              await runtime.renewLease();
              return Result<double, AppFailure>.ok(12.5);
            },
          ).erased,
        ],
      );
}

// ---------------------------------------------------------------------------
// Additional fakes for REQ-09, REQ-10, REQ-14, REQ-20.
// ---------------------------------------------------------------------------

final class MissingPluginException implements Exception {
  const MissingPluginException(this.message);
  final String message;
  @override
  String toString() => 'MissingPluginException($message)';
}

final class PlatformException implements Exception {
  const PlatformException(this.message);
  final String message;
  @override
  String toString() => 'PlatformException($message)';
}

final class _FakePlatformPort implements ZfaPlatformPort {
  int disposeCount = 0;

  @override
  Future<void> dispose() async {
    disposeCount++;
  }
}

final class _FakeSecureCredentialService implements SecureCredentialService {
  final Map<String, String> _secrets = <String, String>{};

  @override
  Future<Result<String?, AppFailure>> read(String key) async =>
      Ok<String?, AppFailure>(_secrets[key]);

  @override
  Future<Result<void, AppFailure>> write(String key, String secret) async {
    _secrets[key] = secret;
    return const Ok<void, AppFailure>(null);
  }

  @override
  Future<Result<void, AppFailure>> delete(String key) async {
    _secrets.remove(key);
    return const Ok<void, AppFailure>(null);
  }
}

final class _MemoryMediaCacheService implements ZfaMediaCacheService {
  _MemoryMediaCacheService({
    required this.maxBytes,
    required this.maxEntries,
    this.ttl,
    required this.clock,
  });

  @override
  final int maxBytes;

  @override
  final int maxEntries;

  @override
  final Duration? ttl;

  final ZfaClock clock;
  final Map<Uri, CachedAsset> _entries = <Uri, CachedAsset>{};

  @override
  int get usedBytes =>
      _entries.values.fold<int>(0, (sum, item) => sum + item.byteLength);

  @override
  int get entryCount => _entries.length;

  @override
  Future<Result<CachedAsset, AppFailure>> getOrFetch(
    Uri uri, {
    required Future<Result<List<int>, AppFailure>> Function() fetch,
    String? contentType,
    ZfaContext? context,
  }) async {
    final abort = context?.abortFailure;
    if (abort != null) return Err<CachedAsset, AppFailure>(abort);
    final existing = _entries.remove(uri);
    final now = clock.now;
    if (existing != null &&
        (existing.expiresAt == null || !now.isAfter(existing.expiresAt!))) {
      final hit = CachedAsset(
        uri: existing.uri,
        bytes: existing.bytes,
        fetchedAt: existing.fetchedAt,
        contentType: existing.contentType,
        expiresAt: existing.expiresAt,
        fromCache: true,
      );
      _entries[uri] = hit;
      return Ok<CachedAsset, AppFailure>(hit);
    }
    final fetched = await fetch();
    final postAbort = context?.abortFailure;
    if (postAbort != null) return Err<CachedAsset, AppFailure>(postAbort);
    return fetched.fold((bytes) {
      while (_entries.isNotEmpty &&
          (_entries.length >= maxEntries ||
              usedBytes + bytes.length > maxBytes)) {
        _entries.remove(_entries.keys.first);
      }
      final asset = CachedAsset(
        uri: uri,
        bytes: bytes,
        fetchedAt: now,
        contentType: contentType,
        expiresAt: ttl == null ? null : now.add(ttl!),
        fromCache: false,
      );
      _entries[uri] = asset;
      return Ok<CachedAsset, AppFailure>(asset);
    }, Err<CachedAsset, AppFailure>.new);
  }

  @override
  Future<Result<int, AppFailure>> prefetch(
    Iterable<Uri> uris, {
    required Future<Result<List<int>, AppFailure>> Function(Uri uri) fetch,
    ZfaContext? context,
  }) async {
    var stored = 0;
    for (final uri in uris) {
      final abort = context?.abortFailure;
      if (abort != null) return Err<int, AppFailure>(abort);
      final existed = _entries.containsKey(uri);
      final res = await getOrFetch(
        uri,
        fetch: () => fetch(uri),
        context: context,
      );
      if (res.isErr) return Err<int, AppFailure>(res.errorOrNull!);
      if (!existed && !res.valueOrNull!.fromCache) stored++;
    }
    return Ok<int, AppFailure>(stored);
  }

  @override
  Future<Result<int, AppFailure>> evictExpired({ZfaContext? context}) async {
    final abort = context?.abortFailure;
    if (abort != null) return Err<int, AppFailure>(abort);
    final now = clock.now;
    final expired = _entries.entries
        .where(
          (e) => e.value.expiresAt != null && now.isAfter(e.value.expiresAt!),
        )
        .map((e) => e.key)
        .toList(growable: false);
    for (final uri in expired) {
      _entries.remove(uri);
    }
    return Ok<int, AppFailure>(expired.length);
  }

  @override
  Future<Result<void, AppFailure>> clear({ZfaContext? context}) async {
    final abort = context?.abortFailure;
    if (abort != null) return Err<void, AppFailure>(abort);
    _entries.clear();
    return const Ok<void, AppFailure>(null);
  }
}

final class _NoopPlatformModule extends ZfaModule {
  _NoopPlatformModule(this.onStop);
  final void Function() onStop;

  @override
  String get id => 'platform-conformance';

  @override
  void registerDescriptors(ZfaTypeRegistry registry) {}

  @override
  void configure(ZfaBootstrapBuilder builder) {}

  @override
  Future<Result<void, AppFailure>> start(ZfaContext context) async =>
      const Ok<void, AppFailure>(null);

  @override
  Future<void> stop() async {
    onStop();
  }
}

final class _FakePlatformConformanceSubject
    implements ZfaPlatformConformanceSubject {
  int _liveResources = 0;

  late final ZfaModule _module = _NoopPlatformModule(() {
    _liveResources = 0;
  });

  @override
  String get name => 'fake-platform';

  @override
  ZfaModule get module => _module;

  @override
  ZfaContext liveContext() => ZfaContext.root();

  @override
  ZfaContext cancelledContext() {
    final ctx = ZfaContext.root();
    ctx.cancellation.cancel('conformance cancel');
    return ctx;
  }

  @override
  Future<Result<Object?, AppFailure>> invoke(ZfaContext context) =>
      const ZfaPlatformCallGuard().run<Object?>(() async {
        _liveResources++;
        return 'ok';
      }, context: context);

  @override
  Map<Object, String> get platformErrors => <Object, String>{
    const MissingPluginException('missing'): zfaPlatformMissingPluginCode,
    const PlatformException('boom'): zfaPlatformChannelErrorCode,
    StateError('native'): zfaPlatformNativeErrorCode,
  };

  @override
  ZfaPlatformPort? registerWith() => _FakePlatformPort();

  @override
  int get liveResourceCount => _liveResources;
}

final class _ConformanceCase {
  const _ConformanceCase(this.name, this.body);
  final String name;
  final FutureOr<void> Function() body;
}

final class _StandaloneConformanceRunner {
  final List<_ConformanceCase> _cases = <_ConformanceCase>[];
  final List<String> _groupStack = <String>[];
  final List<FutureOr<void> Function()> _tearDowns =
      <FutureOr<void> Function()>[];
  int passed = 0;
  final List<String> failures = <String>[];

  void _groupFn(String description, void Function() body) {
    _groupStack.add(description);
    try {
      body();
    } finally {
      _groupStack.removeLast();
    }
  }

  void _testFn(String description, FutureOr<void> Function() body) {
    final fullName = <String>[..._groupStack, description].join(' > ');
    _cases.add(_ConformanceCase(fullName, body));
  }

  void _tearDownFn(FutureOr<void> Function() callback) {
    _tearDowns.add(callback);
  }

  void _expectEqualFn(Object? actual, Object? expected, {String? reason}) {
    if (!_deepEquals(actual, expected)) {
      _failFn(
        '${reason == null ? '' : '$reason: '}'
        'expected $expected, got $actual',
      );
    }
  }

  Never _failFn(String message) => throw StateError(message);

  ZfaConformanceHarness get harness {
    final ZfaConformanceGroupFn groupFn = _groupFn;
    final ZfaConformanceTestFn testFn = _testFn;
    final ZfaConformanceTearDownFn tearDownFn = _tearDownFn;
    final ZfaConformanceExpectEqualFn expectEqualFn = _expectEqualFn;
    final ZfaConformanceFailFn failFn = _failFn;
    return ZfaConformanceHarness(
      group: groupFn,
      test: testFn,
      expectEqual: expectEqualFn,
      fail: failFn,
      addTearDown: tearDownFn,
    );
  }

  Future<void> runAll() async {
    for (final testCase in _cases) {
      _tearDowns.clear();
      try {
        await testCase.body();
        passed++;
      } on Object catch (error) {
        failures.add('${testCase.name}: $error');
      } finally {
        for (final callback in _tearDowns.reversed.toList(growable: false)) {
          try {
            await callback();
          } on Object catch (error) {
            failures.add('${testCase.name} (tearDown): $error');
          }
        }
        _tearDowns.clear();
      }
    }
    _cases.clear();
  }
}

bool _deepEquals(Object? a, Object? b) {
  if (identical(a, b) || a == b) return true;
  if (a is List && b is List) {
    if (a.length != b.length) return false;
    for (var i = 0; i < a.length; i++) {
      if (!_deepEquals(a[i], b[i])) return false;
    }
    return true;
  }
  if (a is Map && b is Map) {
    if (a.length != b.length) return false;
    for (final entry in a.entries) {
      if (!b.containsKey(entry.key) ||
          !_deepEquals(entry.value, b[entry.key])) {
        return false;
      }
    }
    return true;
  }
  if (a is Set && b is Set) {
    if (a.length != b.length) return false;
    for (final element in a) {
      if (!b.any((candidate) => _deepEquals(element, candidate))) return false;
    }
    return true;
  }
  return false;
}

/// A minimal direct subclass verifying the abstract base [ZfaController] seam.
final class _CounterController
    extends ZfaController<int, LoadPriceIntent, int> {
  _CounterController(Object owner) : _state = ZfaSignal<int>(owner, 0);
  final ZfaSignal<int> _state;

  @override
  ZfaSignal<int> get state => _state;

  @override
  Future<Result<int?, AppFailure>> dispatch(
    LoadPriceIntent intent,
    ZfaContext ctx,
  ) async {
    _state.value++;
    return Ok<int?, AppFailure>(_state.value);
  }

  @override
  void dispose() {
    _state.dispose();
  }
}

void _passReq(String id, String title) {
  print('[PASS] $id: $title');
}

// ---------------------------------------------------------------------------
// Entry point.
// ---------------------------------------------------------------------------

Future<void> main() async {
  // REQ-01: Result, AppFailure & Morphing
  _resultAndFailure();
  _failureClassification();
  _passReq('REQ-01', 'Result, AppFailure & Morphing');

  // REQ-02: Context, Cancellation, Drain, Budget & Pool
  await _contextCancellationBudget();
  await _advancedRuntime();
  _passReq('REQ-02', 'Context, Cancellation, Drain, Budget & Pool');

  // REQ-03: Reactive Signals & Ownership Graph
  await _signals();
  _passReq('REQ-03', 'Reactive Signals & Ownership Graph');

  // REQ-04: Use Cases, Backpressure & Compute Pool
  await _useCases();
  _passReq('REQ-04', 'Use Cases, Backpressure & Compute Pool');

  // REQ-05: Pipeline, Resilience & Token Refresh
  await _pipeline();
  await _servicesAndMiddleware();
  _passReq('REQ-05', 'Pipeline, Resilience & Token Refresh');

  // REQ-06: Controller, AsyncSlice Morphing & Routes
  await _controller();
  _featureStateAndAsyncSlice();
  await _presentationAndRoutes();
  _passReq('REQ-06', 'Controller, AsyncSlice Morphing & Routes');

  // REQ-07: Money, FX Rates & ISO 4217
  _moneyAndFx();
  _passReq('REQ-07', 'Money, FX Rates & ISO 4217');

  // REQ-08: Version Gate, Flags, Connectivity & Principal
  await _versionFlagsConnectivityPrincipal();
  _passReq('REQ-08', 'Version Gate, Flags, Connectivity & Principal');

  // REQ-09: Platform Call Guard & Port Registry
  await _platformCallGuardAndPorts();
  _passReq('REQ-09', 'Platform Call Guard & Port Registry');

  // REQ-10: Telemetry Records & Service Registry
  await _telemetryAndServiceRegistry();
  _passReq('REQ-10', 'Telemetry Records & Service Registry');

  // REQ-11: Links, Plugin Contract & Policy Descriptors
  await _links();
  _pluginContract();
  _services();
  _layerSpec();
  _passReq('REQ-11', 'Links, Plugin Contract & Policy Descriptors');

  // REQ-12: DI Container & Bootstrap Lifecycle
  await _diContainerAndBootstrap();
  _passReq('REQ-12', 'DI Container & Bootstrap Lifecycle');

  // REQ-13: Store, Principal Keys, Canonical JSON & Migrations
  _store();
  await _adapters();
  await _advancedStore();
  _storeExtrasReq13();
  _passReq('REQ-13', 'Store, Principal Keys, Canonical JSON & Migrations');

  // REQ-14: Cache Policy Morphing & Media Cache
  await _cacheMiddleware();
  await _cachePolicyMorphingAndMediaCache();
  _passReq('REQ-14', 'Cache Policy Morphing & Media Cache');

  // REQ-15: Idempotency, Profiles & Module Lifecycle
  await _idempotency();
  await _moduleLifecycle();
  _passReq('REQ-15', 'Idempotency, Profiles & Module Lifecycle');

  // REQ-16: Durable Tasks, Sync Outbox & WAL
  _syncOutbox();
  await _wal();
  await _taskRunnerSection();
  await _syncSection();
  await _walStorageSection();
  _passReq('REQ-16', 'Durable Tasks, Sync Outbox & WAL');

  // REQ-17: Background Scheduler & Reaction Bus
  await _backgroundScheduler();
  await _reactionBus();
  await _reactionExtras();
  _passReq('REQ-17', 'Background Scheduler & Reaction Bus');

  // REQ-18: Flight Recorder, Incident Bundles & PII Redaction
  final incidentBundle = _flightRecorderAndIncidentBundles();
  _passReq('REQ-18', 'Flight Recorder, Incident Bundles & PII Redaction');

  // REQ-19: Proof Harness, Fuzz, Diff Gate & Reports
  _proof();
  _testingPolicies();
  _passReq('REQ-19', 'Proof Harness, Fuzz, Diff Gate & Reports');

  // REQ-20: Conformance Suites, Fakes, Sinks & Replay
  await _conformanceAndReplay(incidentBundle);
  _passReq('REQ-20', 'Conformance Suites, Fakes, Sinks & Replay');

  print('ALL CHECKS PASSED');
}

/// Decodes untrusted wire data into a [LoadPriceIntent] — the shape a generated
/// union's `fromWire` has, so it can be passed directly as a cache decoder.
ZorphyBoundaryResult<LoadPriceIntent> _decodeLoadPriceIntentWire(
  Map<String, Object?> raw,
  ZorphyWireMode mode,
) => LoadPriceIntent.fromWire(raw, mode: mode);

/// Decodes a [ProductPatch] from its wire map, falling back to an empty patch on
/// a malformed frame so a link never throws across the boundary.
ZorphyPatch<Product> _decodeProductPatchWire(Map<String, Object?> wire) =>
    ProductPatch.fromWire(wire).fold((patch) => patch, (_) => ProductPatch());

// ---------------------------------------------------------------------------
// 1. Result + AppFailure variants + AppFailure.from.
// ---------------------------------------------------------------------------

void _resultAndFailure() {
  print('== Result / AppFailure ==');

  // All 14 variants, exhaustive switch, fixed retryability, wire codecs.
  final failures = <AppFailure>[
    AppFailure.network(
      message: 'n',
      traceId: 't-1',
      code: 'net.err',
      statusCode: 503,
      retryAfter: const Duration(seconds: 2),
      requestUri: Uri.parse('https://example.invalid/item'),
      reason: NetworkFailureReason.offline,
      vendorCode: 'econn',
    ),
    AppFailure.rateLimit(
      message: 'rl',
      traceId: 't-2',
      code: 'http.429',
      retryAfter: const Duration(seconds: 5),
      scope: 'catalog',
    ),
    AppFailure.timeout(message: 't', traceId: 't-3', code: 'to'),
    AppFailure.boundaryViolation(
      message: 'b',
      violations: const [
        FieldViolation(path: '/x', expected: 'int', actual: 'string'),
      ],
    ),
    AppFailure.cancelled(message: 'c'),
    AppFailure.compositeAbort(
      message: 'ca',
      traceId: 't-ca',
      code: 'abort.multi',
      failures: <AppFailure>[
        AppFailure.interrupted(
          message: 'nested',
          partialOutput: const <String, Object?>{'step': 1},
        ),
      ],
      attemptedCompensations: 2,
    ),
    AppFailure.interrupted(
      message: 'i',
      requestId: 'req-1',
      partialOutput: const <String, Object?>{'done': true},
    ),
    AppFailure.conflict(message: 'cf'),
    AppFailure.notFound(message: 'nf'),
    AppFailure.policyDenied(message: 'pd'),
    AppFailure.unauthenticated(
      message: 'ua',
      provider: 'oauth',
      renewalHint: 're-login',
    ),
    AppFailure.storage(message: 's'),
    AppFailure.syncCursorRejected(
      message: 'sc',
      traceId: 't-sc',
      code: 'sync.cursor_rejected',
    ),
    AppFailure.unexpected(message: 'u'),
  ];
  final retryable = <bool>[];
  for (final f in failures) {
    retryable.add(switch (f) {
      NetworkFailure() ||
      RateLimitFailure() ||
      TimeoutFailure() ||
      InterruptedFailure() ||
      ConflictFailure() ||
      StorageFailure() => true,
      BoundaryViolationFailure() ||
      CancelledFailure() ||
      NotFoundFailure() ||
      PolicyDeniedFailure() ||
      UnauthenticatedFailure() ||
      SyncCursorRejectedFailure() ||
      UnexpectedFailure() ||
      CompositeAbortFailure() => false,
    });
  }
  _check(retryable.where((r) => r).length == 6, 'six retryable variants');
  _check(
    failures.every((f) => f.isRetryable == retryable[failures.indexOf(f)]),
    'isRetryable matches the variant',
  );

  // Wire round-trip via AppFailureWireCodecs.table and AppFailureWhenE.
  for (final f in failures) {
    final typeName = AppFailureWireCodecs.table.typeNameOf(f)!;
    final wire = AppFailureWireCodecs.table.encodeWire(f)!;
    final decoded = AppFailureWireCodecs.table.decodeWire(typeName, wire);
    _check(decoded != null, 'wire codec decodes ${f.kind}');
    _check(decoded!.kind == f.kind, 'wire round-trip preserves kind ${f.kind}');
    _check(
      decoded.isRetryable == f.isRetryable,
      'wire round-trip preserves isRetryable ${f.kind}',
    );
    final checked = appFailureFromWireChecked(wire);
    _check(
      checked is BoundaryOk<AppFailure>,
      'checked wire decode accepts ${f.kind}',
    );
    final tag = AppFailureWhenE(f).when<String>(
      networkFailure: (_) => 'network',
      rateLimitFailure: (_) => 'rate_limit',
      timeoutFailure: (_) => 'timeout',
      boundaryViolationFailure: (_) => 'boundary_violation',
      cancelledFailure: (_) => 'cancelled',
      compositeAbortFailure: (_) => 'composite_abort',
      conflictFailure: (_) => 'conflict',
      notFoundFailure: (_) => 'not_found',
      policyDeniedFailure: (_) => 'policy_denied',
      unauthenticatedFailure: (_) => 'unauthenticated',
      storageFailure: (_) => 'storage',
      unexpectedFailure: (_) => 'unexpected',
      syncCursorRejectedFailure: (_) => 'sync_cursor_rejected',
      interruptedFailure: (_) => 'interrupted',
    );
    _check(tag == f.kind, 'AppFailureWhenE.when matches ${f.kind}');
    _check(
      AppFailureWhenE(f).maybeWhen<String>(
            networkFailure: (_) => 'net',
            orElse: () => 'other',
          ) ==
          (f is NetworkFailure ? 'net' : 'other'),
      'AppFailureWhenE.maybeWhen matches ${f.kind}',
    );
  }

  // Battle-test probe: CompositeAbortFailure & SyncCursorRejectedFailure fields.
  final composite = failures.whereType<CompositeAbortFailure>().single;
  final compositeRoundTrip =
      appFailureFromWireChecked(composite.toWire()).valueOrNull!
          as CompositeAbortFailure;
  _check(
    compositeRoundTrip.attemptedCompensations == 2 &&
        compositeRoundTrip.failures.length == 1 &&
        compositeRoundTrip.code == 'abort.multi' &&
        compositeRoundTrip.traceId == 't-ca',
    'CompositeAbortFailure preserves fields across wire round-trip',
  );
  final cursorRejected = failures.whereType<SyncCursorRejectedFailure>().single;
  final cursorRoundTrip =
      appFailureFromWireChecked(cursorRejected.toWire()).valueOrNull!
          as SyncCursorRejectedFailure;
  _check(
    cursorRoundTrip.code == 'sync.cursor_rejected' &&
        cursorRoundTrip.traceId == 't-sc',
    'SyncCursorRejectedFailure preserves fields across wire round-trip',
  );

  // Nested non-JSON inside CompositeAbortFailure rejected by checked decode.
  final badCompositeWire = Map<String, Object?>.of(composite.toWire())
    ..['failures'] = <Object?>[
      Map<String, Object?>.of(composite.failures.single.toWire())
        ..['partialOutput'] = <String, Object?>{'when': DateTime(2026)},
    ];
  _check(
    appFailureFromWireChecked(badCompositeWire) is BoundaryErr<AppFailure>,
    'checked decode rejects nested non-JSON partialOutput',
  );

  // Explicit exercise of all 14 *FailureMorphing extensions.
  final netF = failures[0] as NetworkFailure;
  final rlF = failures[1] as RateLimitFailure;
  final toF = failures[2] as TimeoutFailure;
  final bvF = failures[3] as BoundaryViolationFailure;
  final caF = failures[4] as CancelledFailure;
  final compF = failures[5] as CompositeAbortFailure;
  final intF = failures[6] as InterruptedFailure;
  final cfF = failures[7] as ConflictFailure;
  final nfF = failures[8] as NotFoundFailure;
  final pdF = failures[9] as PolicyDeniedFailure;
  final uaF = failures[10] as UnauthenticatedFailure;
  final stF = failures[11] as StorageFailure;
  final scF = failures[12] as SyncCursorRejectedFailure;
  final unF = failures[13] as UnexpectedFailure;

  _check(
    NetworkFailureMorphing(netF).changeToTimeoutFailure().message == 'n',
    'NetworkFailureMorphing preserves message',
  );
  _check(
    RateLimitFailureMorphing(rlF).changeToUnexpectedFailure().message == 'rl',
    'RateLimitFailureMorphing preserves message',
  );
  _check(
    TimeoutFailureMorphing(toF).changeToUnexpectedFailure().message == 't',
    'TimeoutFailureMorphing preserves message',
  );
  _check(
    BoundaryViolationFailureMorphing(bvF).changeToUnexpectedFailure().message ==
        'b',
    'BoundaryViolationFailureMorphing preserves message',
  );
  _check(
    CancelledFailureMorphing(caF).changeToUnexpectedFailure().message == 'c',
    'CancelledFailureMorphing preserves message',
  );
  _check(
    CompositeAbortFailureMorphing(compF).changeToUnexpectedFailure().message ==
        'ca',
    'CompositeAbortFailureMorphing preserves message',
  );
  _check(
    ConflictFailureMorphing(cfF).changeToUnexpectedFailure().message == 'cf',
    'ConflictFailureMorphing preserves message',
  );
  _check(
    NotFoundFailureMorphing(nfF).changeToUnexpectedFailure().message == 'nf',
    'NotFoundFailureMorphing preserves message',
  );
  _check(
    PolicyDeniedFailureMorphing(pdF).changeToUnexpectedFailure().message ==
        'pd',
    'PolicyDeniedFailureMorphing preserves message',
  );
  _check(
    UnauthenticatedFailureMorphing(uaF).changeToUnexpectedFailure().message ==
        'ua',
    'UnauthenticatedFailureMorphing preserves message',
  );
  _check(
    StorageFailureMorphing(stF).changeToUnexpectedFailure().message == 's',
    'StorageFailureMorphing preserves message',
  );
  _check(
    UnexpectedFailureMorphing(unF).changeToNotFoundFailure().message == 'u',
    'UnexpectedFailureMorphing preserves message',
  );
  _check(
    SyncCursorRejectedFailureMorphing(scF)
            .changeToUnexpectedFailure()
            .message ==
        'sc',
    'SyncCursorRejectedFailureMorphing preserves message',
  );
  _check(
    InterruptedFailureMorphing(intF).changeToUnexpectedFailure().message == 'i',
    'InterruptedFailureMorphing preserves message',
  );

  // AppFailure.from normalizes raw throws into typed failures.
  final fromTimeout = AppFailure.from(TimeoutException('slow'));
  _check(fromTimeout.isRetryable, 'TimeoutException → retryable');
  final fromFormat = AppFailure.from(FormatException('bad'));
  _check(!fromFormat.isRetryable, 'FormatException → non-retryable');
  final fromState = AppFailure.from(StateError('nope'));
  _check(!fromState.isRetryable, 'StateError → non-retryable');
  final passthrough = AppFailure.from(AppFailure.network(message: 'n'));
  _check(passthrough.isRetryable, 'AppFailure passthrough');

  // Result combinators.
  final ok = Result<int, AppFailure>.ok(41);
  final mapped = ok.map((v) => v + 1);
  _check(mapped.fold((v) => v, (_) => 0) == 42, 'map');
  final flat = ok.flatMap((v) => Result<int, AppFailure>.ok(v * 2));
  _check(flat.fold((v) => v, (_) => 0) == 82, 'flatMap');
  _check(ok.getOrElse(() => 0) == 41, 'getOrElse on Ok');
  final err = Result<int, AppFailure>.err(AppFailure.notFound(message: 'x'));
  _check(err.getOrElse(() => -1) == -1, 'getOrElse on Err');
  _check(ok.toAsyncSlice() is AsyncSliceReady<int>, 'Ok → Ready');
  _check(err.toAsyncSlice() is AsyncSliceFailed<int>, 'Err → Failed');

  // parseAge: a trust-boundary normalizer.
  Result<int, AppFailure> parseAge(Object? raw) => switch (raw) {
    final int age when age >= 0 => Result.ok(age),
    final Object? value => Result.err(
      AppFailure.boundaryViolation(
        message: 'age must be a non-negative int, got $value',
        violations: const <FieldViolation>[],
      ),
    ),
  };
  _check(parseAge(41) is Ok<int, AppFailure>, 'valid age is Ok');
  _check(parseAge(-1) is Err<int, AppFailure>, 'negative age is Err');
}

// ---------------------------------------------------------------------------
// 2. ZfaContext + CancellationToken + CostBudget.
// ---------------------------------------------------------------------------

Future<void> _contextCancellationBudget() async {
  print('== Context / Cancellation / Budget ==');

  // CancellationToken hierarchy. `newChild()` registers the child so a
  // parent cancel propagates down; `childOf` does not register.
  final root = CancellationToken();
  final child = root.newChild();
  _check(!child.isCancelled, 'child starts live');
  root.cancel('root-reason');
  _check(child.isCancelled, 'cancellation propagates down');
  _check(child.reason == 'root-reason', 'child sees root reason');
  _check(root.isCancelled, 'cancel is idempotent');

  // onCancel fires once.
  var fired = 0;
  final token = CancellationToken();
  token.onCancel.then((_) => fired++);
  token.cancel();
  token.cancel();
  await Future<void>.delayed(Duration.zero);
  _check(fired == 1, 'onCancel fires once');

  // throwIfCancelled throws typed failure.
  Object? caught;
  try {
    root.throwIfCancelled();
  } on AppFailure catch (f) {
    caught = f;
  }
  _check(caught is CancelledFailure, 'throwIfCancelled → CancelledFailure');

  // CostBudget monotonic + exhaustion.
  final budget = const CostBudget(
    maxTokens: 100,
    maxUsd: 1.0,
    maxRequests: 3,
  ).add(tokens: 10, usd: 0.1, requests: 1);
  _check(budget.spentTokens == 10, 'tokens spent');
  _check(!budget.isExhausted, 'not exhausted yet');
  final exhausted = budget.add(requests: 5);
  _check(exhausted.isExhausted, 'exhausted when requests exceed ceiling');
  Object? budgetErr;
  try {
    exhausted.throwIfExhausted();
  } on AppFailure catch (f) {
    budgetErr = f;
  }
  _check(budgetErr is PolicyDeniedFailure, 'throwIfExhausted → PolicyDenied');

  // Unlimited budget never exhausts.
  final unlimited = CostBudget.unlimited().add(tokens: 1000000);
  _check(!unlimited.isExhausted, 'unlimited never exhausts');

  // Concurrent parent + child cancel fires child onCancel once.
  final parentToken = CancellationToken();
  final childToken = parentToken.newChild();
  var childFired = 0;
  childToken.onCancel.then((_) => childFired++);
  parentToken.cancel('parent');
  childToken.cancel('child');
  await Future<void>.delayed(Duration.zero);
  _check(childFired == 1, 'concurrent parent/child cancel fires once');

  // Drain helper: null, settled, failing, and timed-out outcomes.
  _check(
    await zfaAwaitDrain(null, const Duration(milliseconds: 20)) ==
        ZfaDrainOutcome.drained,
    'null work drains immediately',
  );
  _check(
    await zfaAwaitDrain(
          Future<void>.value(),
          const Duration(milliseconds: 20),
        ) ==
        ZfaDrainOutcome.drained,
    'completed work drains cleanly',
  );
  _check(
    await zfaAwaitDrain(
          Future<void>.error(StateError('ignored')),
          const Duration(milliseconds: 20),
        ) ==
        ZfaDrainOutcome.drained,
    'failing work settles as drained without rethrow',
  );
  final stalled = Completer<void>();
  _check(
    await zfaAwaitDrain(stalled.future, const Duration(milliseconds: 5)) ==
        ZfaDrainOutcome.timedOut,
    'stalled work reports ZfaDrainOutcome.timedOut',
  );
  stalled.complete();

  // ZfaContext root + child + deadline + isDone.
  final ctx = ZfaContext.root();
  final childCtx = ctx.child(metadata: <String, Object>{'k': 'v'});
  _check(childCtx.traceId == ctx.traceId, 'child shares trace');
  _check(childCtx.spanId != ctx.spanId, 'child has fresh span');
  _check(childCtx.metadata['k'] == 'v', 'child metadata merged');

  final expired = ZfaContext.root(
    deadline: DateTime.now().subtract(const Duration(seconds: 1)),
  );
  _check(expired.isExpired(), 'past deadline reads expired');
  _check(expired.isDone, 'expired context is done');

  final cancelledCtx = ZfaContext.root();
  cancelledCtx.cancellation.cancel();
  _check(cancelledCtx.isDone, 'cancelled context is done');

  final brokeCtx = ZfaContext.root(
    budget: const CostBudget(
      maxTokens: 1,
      maxUsd: 0,
      maxRequests: 0,
    ).add(tokens: 10),
  );
  _check(brokeCtx.isDone, 'exhausted budget context is done');
}

// ---------------------------------------------------------------------------
// 3. Signals.
// ---------------------------------------------------------------------------

Future<void> _signals() async {
  print('== Signals ==');

  final owner = Object();
  final cart = ZfaSignal<int>(owner, 2);
  final total = ZfaComputed<double>(owner, () => cart.value * 12.5);

  // Explicit graph primitive references (ZfaOwned, ZfaDependency, ZfaNode).
  final ZfaOwned ownedNode = cart;
  _check(ownedNode.isOwnerAlive, 'ZfaOwned reports live owner');
  final ZfaDependency dependencyNode = cart;
  _check(dependencyNode is ZfaSignal<int>, 'ZfaSignal mixes ZfaDependency');
  final ZfaNode observerNode = total;
  _check(observerNode is ZfaComputed<double>, 'ZfaComputed mixes ZfaNode');

  final seen = <double>[];
  ZfaEffect(owner, () => seen.add(total.value));

  // Initial effect run.
  _check(seen.length == 1 && seen.single == 25.0, 'effect runs once on setup');

  zfaBatch(() {
    cart.value = 3;
    cart.value = 4;
  });
  _check(seen.length == 2, 'a batch produced one flush, not two');
  _check(seen.last == 50.0, 'the computed recomputed to 50.0');

  // Writing the same value does not notify.
  cart.value = 4;
  _check(seen.length == 2, 'same-value write does not notify');

  // zfaUntracked skips dependency registration and restores observer on throw.
  final tracked = ZfaSignal<int>(owner, 1);
  final untrackedSig = ZfaSignal<int>(owner, 10);
  var recomputes = 0;
  final derived = ZfaComputed<int>(owner, () {
    recomputes++;
    final base = zfaUntracked(() => untrackedSig.value);
    try {
      zfaUntracked(() => throw StateError('untracked boom'));
    } on StateError {
      // Expected: tracking frame must still be restored.
    }
    return base + tracked.value;
  });
  _check(derived.value == 11 && recomputes == 1, 'initial untracked compute');
  untrackedSig.value = 20;
  _check(derived.value == 11 && recomputes == 1, 'untracked write skipped');
  tracked.value = 2;
  _check(
    derived.value == 22 && recomputes == 2,
    'observer restored after throw inside zfaUntracked',
  );

  // Battle-test probe: conditional reads drop stale subscriptions.
  final flag = ZfaSignal<bool>(owner, true);
  final branchA = ZfaSignal<int>(owner, 1);
  final branchB = ZfaSignal<int>(owner, 100);
  var branchRuns = 0;
  final conditional = ZfaComputed<int>(owner, () {
    branchRuns++;
    return flag.value ? branchA.value : branchB.value;
  });
  _check(conditional.value == 1 && branchRuns == 1, 'initial branch A');
  flag.value = false;
  _check(conditional.value == 100 && branchRuns == 2, 'switched to branch B');
  branchA.value = 999;
  _check(
    conditional.value == 100 && branchRuns == 2,
    'stale branch A no longer triggers recompute',
  );

  // ZfaCollectionPressure + ZfaLeakReport + ZfaLeakReportDerived.
  final detector = ZfaSignalLeakDetector();
  final pressureNode = ZfaSignal<int>(owner, 7);
  Future<void> pressure() async {}
  final ZfaCollectionPressure asPressure = pressure;
  final emptyReport = await detector.verify(asPressure);
  _check(
    ZfaLeakReportDerived(emptyReport).passed &&
        !ZfaLeakReportDerived(emptyReport).certified,
    'empty leak report is vacuous pass (passed && !certified)',
  );
  detector.watch(pressureNode);
  final retainedReport = await detector.verify(asPressure);
  _check(
    ZfaLeakReportDerived(retainedReport).retainedCount == 1 &&
        !ZfaLeakReportDerived(retainedReport).passed,
    'live watched node is reported retained',
  );
  final leakWire = retainedReport.toWire();
  _check(
    ZfaLeakReport.fromWire(leakWire).valueOrNull == retainedReport,
    'ZfaLeakReport survives wire round-trip',
  );
  final cleanReport = ZfaLeakReport.fromTrusted(
    watchedCount: 1,
    retained: const <int>[],
  );
  _check(
    ZfaLeakReportDerived(cleanReport).certified,
    'non-empty zero-retained report is certified',
  );

  // The store is observable the same way.
  final registry = ZfaTypeRegistry()..register(Product.descriptor);
  final store = ZfaStore(registry: registry, owner: owner);
  final count = ZfaComputed<int>(
    owner,
    () => store.readAll(Product.descriptor).length,
  );
  _check(count.value == 0, 'an empty store reads zero');
  store.upsert(
    Product.descriptor,
    Product.fromTrusted(id: 'p1', name: 'Lamp', price: 40),
  );
  _check(count.value == 1, 'the computed saw the store mutation');
}

// ---------------------------------------------------------------------------
// 4. Store + Query + Document + TypeRegistry.
// ---------------------------------------------------------------------------

void _store() {
  print('== Store ==');

  final registry = ZfaTypeRegistry()..register(Product.descriptor);
  _check(registry.contains('Product'), 'registry contains Product');
  _check(registry.find('Product') != null, 'registry find');
  Object? missing;
  try {
    registry.require('Nope');
  } on AppFailure catch (f) {
    missing = f;
  }
  _check(missing is NotFoundFailure, 'registry.require → NotFound');

  final store = ZfaStore(registry: registry);
  final rev0 = store.revision;
  store.upsert(
    Product.descriptor,
    Product.fromTrusted(id: 'p1', name: 'Lamp', price: 40),
  );
  store.upsert(
    Product.descriptor,
    Product.fromTrusted(id: 'p2', name: 'Desk', price: 220),
  );
  _check(store.revision > rev0, 'revision bumps on mutation');

  final cheap = store
      .query(Product.descriptor)
      .where(ProductFields.price.lessThan(100))
      .orderBy(ProductFields.price.asc())
      .all();
  _check(cheap.length == 1 && cheap.single.name == 'Lamp', 'query filters');

  // Query branching is immutable: the original query is unchanged.
  final all = store.query(Product.descriptor);
  final filtered = all.where(ProductFields.price.greaterThan(100));
  _check(all.all().length == 2, 'original query unchanged');
  _check(filtered.all().length == 1, 'branched query filters');

  _check(store.read(Product.descriptor, 'p2')?.name == 'Desk', 'read by key');

  final document = store.document(Product.descriptor, 'p2');
  _check(document.exists, 'document exists');
  document.patch(ProductPatch().withPrice(199.0));
  _check(document.value?.price == 199.0, 'document patches through store');
  document.update(Product.fromTrusted(id: 'p2', name: 'Desk Pro', price: 250));
  _check(document.value?.name == 'Desk Pro', 'document update');
  document.delete();
  _check(!document.exists, 'document delete');

  // Wire round-trip.
  final wire = Product.descriptor.toWire(
    Product.fromTrusted(id: 'p3', name: 'Chair', price: 10),
  );
  final decoded = Product.descriptor.fromWire(wire);
  _check(decoded is BoundaryOk<Product>, 'well-formed decodes');
  final bad = Product.descriptor.fromWire(<String, Object?>{
    'id': 'p4',
    'name': 'Stool',
    'price': 'free',
  });
  _check(bad is BoundaryErr<Product>, 'mistyped is a boundary error');

  // Store-level decode with schema migration upcast.
  final decodedViaStore = store.decode(Product.descriptor, <String, Object?>{
    'id': 'p5',
    'name': 'Rug',
    'price': 5.0,
  });
  _check(decodedViaStore is Ok<Product, AppFailure>, 'store.decode ok');

  final deleted = store.delete(Product.descriptor, 'p1');
  _check(deleted, 'delete reports removal');
}

// ---------------------------------------------------------------------------
// 5. Store adapters: InMemoryZfaStore + FaultInjectingStoreAdapter.
// ---------------------------------------------------------------------------

Future<void> _adapters() async {
  print('== Store adapters ==');

  final registry = ZfaTypeRegistry()..register(Product.descriptor);
  final store = ZfaStore(registry: registry);
  final adapter = InMemoryZfaStore<Product>(
    store: store,
    descriptor: Product.descriptor,
  );

  final seeded = await adapter.seedMocks(ProductMockData.single, count: 3);
  _check(seeded is Ok<List<Product>, AppFailure>, 'seedMocks ok');
  final all = await adapter.readAll();
  _check(all.fold((list) => list.length, (_) => 0) == 3, 'readAll after seed');

  final one = await adapter.read('id-1');
  _check(one.fold((p) => p?.id, (_) => null) == 'id-1', 'read by key');

  final upserted = await adapter.upsert(
    Product.fromTrusted(id: 'x', name: 'X', price: 1.0),
  );
  _check(upserted is Ok<Product, AppFailure>, 'upsert ok');

  final patched = await adapter.patch(
    'x',
    ProductPatch().withName('X-patched'),
  );
  _check(patched.fold((p) => p.name, (_) => '') == 'X-patched', 'patch ok');

  final missingPatch = await adapter.patch(
    'missing',
    ProductPatch().withName('nope'),
  );
  _check(
    missingPatch.fold(
      (_) => false,
      (f) => f is NotFoundFailure && f.code == 'store.missing',
    ),
    'patch missing key → NotFound store.missing',
  );

  final removed = await adapter.delete('x');
  _check(removed.fold((ok) => ok, (_) => false), 'delete ok');

  // Negative count is refused atomically.
  final bad = await adapter.seedMocks(ProductMockData.single, count: -1);
  _check(
    bad.fold((_) => false, (f) => f.code == 'store.seed.invalid'),
    'negative seed count refused',
  );

  // Fault injection: FIFO per op, consumed by exactly one call.
  final faulting = FaultInjectingStoreAdapter<Product>(adapter);
  final injected = AppFailure.storage(message: 'boom', code: 'test.boom');
  faulting.inject(ZfaStoreOp.read, injected);
  _check(faulting.queuedFaults(ZfaStoreOp.read) == 1, 'fault queued');
  final failed = await faulting.read('id-0');
  _check(
    failed.fold((_) => false, (f) => identical(f, injected)),
    'injected fault surfaces by identity',
  );
  _check(faulting.queuedFaults(ZfaStoreOp.read) == 0, 'fault consumed');
  final after = await faulting.read('id-0');
  _check(
    after.fold((p) => p != null, (_) => false),
    'next call passes through to delegate',
  );
}

// ---------------------------------------------------------------------------
// 6. Use cases: async, sync, stream, background + backpressure.
// ---------------------------------------------------------------------------

Future<void> _useCases() async {
  print('== Use cases ==');

  final ctx = ZfaContext.root();
  final async = const LoadPriceUseCase();
  final price = (await async.call(LoadPriceIntent(sku: 'SKU-1'), ctx)).fold(
    (value) => value,
    (failure) => throw StateError('unexpected failure: ${failure.message}'),
  );
  _check(price == 12.5, 'async');

  final sync = const LookupSkuUseCase();
  _check(sync.call(LoadPriceIntent(sku: 'SKU-2'), ctx) == 'sku:SKU-2', 'sync');

  final stream = const StreamSkuUseCase();
  final chars = await stream.call(LoadPriceIntent(sku: 'abc'), ctx).toList();
  _check(chars.join() == 'abc', 'stream emits per char');

  final bg = const RecordAccessUseCase();
  await bg.call(LoadPriceIntent(sku: 'SKU-1'), ctx);
  _check(true, 'background awaited to completion');

  // Cancelled context returns a typed Err/error before execute runs on all 4.
  final cancelled = ZfaContext.root();
  cancelled.cancellation.cancel();
  final outcome = await async.call(LoadPriceIntent(sku: 'SKU-1'), cancelled);
  final caught = outcome.fold<Object?>((_) => null, (failure) => failure);
  _check(caught is CancelledFailure, 'cancelled → CancelledFailure');

  Object? syncAbort;
  try {
    sync.call(LoadPriceIntent(sku: 'SKU-1'), cancelled);
  } on ZfaContextAbortedException catch (aborted) {
    syncAbort = aborted.failure;
  }
  _check(syncAbort is CancelledFailure, 'sync cancelled → abort exception');

  Object? streamAbort;
  try {
    await stream.call(LoadPriceIntent(sku: 'abc'), cancelled).toList();
  } on AppFailure catch (failure) {
    streamAbort = failure;
  }
  _check(streamAbort is CancelledFailure, 'stream cancelled → AppFailure');

  final bgCancelled = await bg.call(LoadPriceIntent(sku: 'SKU-1'), cancelled);
  _check(
    bgCancelled.errorOrNull is CancelledFailure,
    'background cancelled → CancelledFailure',
  );

  // Backpressure: dropOldest keeps the newest `capacity` buffered emissions,
  // dropLatest keeps the oldest, and failOnOverflow errors instead of dropping.
  // Driven through a StreamController with an explicit pause so the buffering,
  // the eviction and the failure are deterministic — no timing guesses — and
  // the exact delivered sequences are asserted.
  Future<void> settle() async {
    for (var i = 0; i < 8; i++) {
      await Future<void>.delayed(Duration.zero);
    }
  }

  bool sameInts(List<int> a, List<int> b) {
    if (a.length != b.length) return false;
    for (var i = 0; i < a.length; i++) {
      if (a[i] != b[i]) return false;
    }
    return true;
  }

  // dropOldest(capacity: 2): while paused, 1,2 fill the buffer and 3,4 evict
  // the oldest, leaving the newest two [3, 4] to drain on resume.
  final dropOldest = StreamBackpressurePolicy.dropOldest(capacity: 2);
  final oldestSource = StreamController<int>();
  final oldestCollected = <int>[];
  final oldestSub = dropOldest
      .pipe(oldestSource.stream)
      .listen(oldestCollected.add);
  await settle();
  oldestSub.pause();
  oldestSource
    ..add(1)
    ..add(2)
    ..add(3)
    ..add(4);
  await settle(); // buffer = [3, 4] (oldest evicted)
  oldestSub.resume();
  await settle(); // drained [3, 4]
  oldestSource.close();
  await oldestSub.cancel();
  _check(
    sameInts(oldestCollected, <int>[3, 4]),
    'dropOldest keeps the newest 2',
  );

  // dropLatest(capacity: 1): while paused, 1 fills the buffer and 2,3 are
  // dropped, leaving the oldest [1] to drain on resume.
  final dropLatest = StreamBackpressurePolicy.dropLatest(capacity: 1);
  final latestSource = StreamController<int>();
  final latestCollected = <int>[];
  final latestSub = dropLatest
      .pipe(latestSource.stream)
      .listen(latestCollected.add);
  await settle();
  latestSub.pause();
  latestSource
    ..add(1)
    ..add(2)
    ..add(3);
  await settle(); // buffer = [1]; 2,3 dropped
  latestSub.resume();
  await settle(); // drained [1]
  latestSource.close();
  await latestSub.cancel();
  _check(sameInts(latestCollected, <int>[1]), 'dropLatest keeps the oldest 1');

  // failOnOverflow(capacity: 1): 1 fills the buffer; the 2nd value overflows
  // and surfaces a typed InterruptedFailure instead of dropping an emission.
  final failPolicy = StreamBackpressurePolicy.failOnOverflow(capacity: 1);
  final failSource = StreamController<int>();
  Object? overflowErr;
  final failSub = failPolicy
      .pipe(failSource.stream)
      .listen((_) {}, onError: (Object e) => overflowErr = e);
  await settle();
  failSub.pause();
  failSource.add(1); // fills the capacity-1 buffer
  await settle();
  failSource.add(2); // overflow -> typed interrupted failure
  await settle();
  failSub.resume(); // drain forwards the buffered value then the failure
  await settle();
  failSource.close();
  await failSub.cancel();
  _check(
    overflowErr is InterruptedFailure,
    'failOnOverflow → InterruptedFailure',
  );

  // ZfaComputePool / InlineComputePool: ok, cancelled, and throwing work.
  const ZfaComputePool computePool = InlineComputePool();
  final computed = await computePool.run<int, int>(
    21,
    (v) => v * 2,
    context: ctx,
  );
  _check(computed.valueOrNull == 42, 'InlineComputePool runs work');
  final abortedCompute = await computePool.run<int, int>(
    21,
    (v) => throw StateError('must not run'),
    context: cancelled,
  );
  _check(
    abortedCompute.errorOrNull is CancelledFailure,
    'InlineComputePool honors cancellation before work',
  );
  final failedCompute = await computePool.run<int, int>(
    21,
    (v) => throw StateError('compute boom'),
    context: ctx,
  );
  _check(
    failedCompute.errorOrNull is UnexpectedFailure,
    'InlineComputePool converts raw throw to AppFailure',
  );
}

// ---------------------------------------------------------------------------
// 7. Pipeline + middlewares.
// ---------------------------------------------------------------------------

Future<void> _pipeline() async {
  print('== Pipeline ==');

  final trace = <String>[];
  final pipeline = ZfaPipeline<LoadPriceIntent, double>(
    middlewares: <ZfaMiddleware<LoadPriceIntent, double>>[
      RecordingMiddleware(trace),
      TelemetryMiddleware<LoadPriceIntent, double>(
        onEvent: (event, _) => trace.add('telemetry:$event'),
      ),
      RetryMiddleware<LoadPriceIntent, double>(maxAttempts: 2),
    ],
  );

  final result = await pipeline.run(
    LoadPriceIntent(sku: 'SKU-1'),
    ZfaContext.root(),
    handler: loadPrice,
  );
  _check(result.fold((v) => v, (_) => 0) == 12.5, 'pipeline runs handler');
  _check(trace.first == 'recording', 'outermost middleware first');
  _check(
    trace.contains('telemetry:start') && trace.contains('telemetry:ok'),
    'telemetry emits start/ok',
  );

  // A handler failure comes back as an Err, not a throw.
  final failed = await pipeline.run(
    LoadPriceIntent(sku: 'MISSING'),
    ZfaContext.root(),
    handler: loadPrice,
  );
  _check(failed is Err<double, AppFailure>, 'handler failure is Err');

  // PolicyMiddleware short-circuits.
  final policyPipeline = ZfaPipeline<LoadPriceIntent, double>(
    middlewares: <ZfaMiddleware<LoadPriceIntent, double>>[
      PolicyMiddleware<LoadPriceIntent, double>(
        decide: (intent, _) => intent.sku.startsWith('X')
            ? AppFailure.policyDenied(message: 'no X')
            : null,
      ),
    ],
  );
  final denied = await policyPipeline.run(
    LoadPriceIntent(sku: 'X-1'),
    ZfaContext.root(),
    handler: loadPrice,
  );
  _check(
    denied.fold((_) => false, (f) => f is PolicyDeniedFailure),
    'policy denial short-circuits',
  );

  // intentDigest: the generated value-based digest is stable across instances.
  final d1 = LoadPriceIntent(sku: 'SKU-1').intentDigest();
  final d2 = LoadPriceIntent(sku: 'SKU-1').intentDigest();
  _check(d1 == d2, 'value-equal intents share digest');

  // Explicit ZfaHandler binding.
  final ZfaHandler<LoadPriceIntent, double> typedHandler = loadPrice;
  _check(
    (await typedHandler(
          LoadPriceIntent(sku: 'SKU-1'),
          ZfaContext.root(),
        )).valueOrNull ==
        12.5,
    'typed ZfaHandler invokes use case',
  );

  // CircuitBreakerMiddleware driven by ZfaVirtualClock.
  final clock = ZfaVirtualClock(0);
  final breaker = CircuitBreakerMiddleware<LoadPriceIntent, double>(
    clock: clock,
    failureThreshold: 2,
    resetTimeout: const Duration(seconds: 10),
    channel: 'pricing',
  );
  final breakerPipeline = ZfaPipeline<LoadPriceIntent, double>(
    middlewares: <ZfaMiddleware<LoadPriceIntent, double>>[breaker],
  );
  _check(breaker.state == ZfaCircuitState.closed, 'breaker starts closed');
  var breakerResult = Result<double, AppFailure>.err(
    AppFailure.network(message: 'down'),
  );
  Future<Result<double, AppFailure>> breakerHandler(
    LoadPriceIntent intent,
    ZfaContext ctx,
  ) async => breakerResult;

  await breakerPipeline.run(
    LoadPriceIntent(sku: 'SKU-1'),
    ZfaContext.root(clock: clock),
    handler: breakerHandler,
  );
  await breakerPipeline.run(
    LoadPriceIntent(sku: 'SKU-1'),
    ZfaContext.root(clock: clock),
    handler: breakerHandler,
  );
  _check(
    breaker.state == ZfaCircuitState.open,
    'breaker opens after threshold',
  );
  final fastFail = await breakerPipeline.run(
    LoadPriceIntent(sku: 'SKU-1'),
    ZfaContext.root(clock: clock),
    handler: breakerHandler,
  );
  _check(
    fastFail.errorOrNull?.code == 'circuit_open',
    'open breaker fails fast with circuit_open',
  );
  clock.advance(const Duration(seconds: 10));
  final probeGate = Completer<Result<double, AppFailure>>();
  final probeFuture = breakerPipeline.run(
    LoadPriceIntent(sku: 'SKU-1'),
    ZfaContext.root(clock: clock),
    handler: (_, _) => probeGate.future,
  );
  _check(
    breaker.state == ZfaCircuitState.halfOpen,
    'breaker enters halfOpen for probe',
  );
  final blockedWhileProbing = await breakerPipeline.run(
    LoadPriceIntent(sku: 'SKU-1'),
    ZfaContext.root(clock: clock),
    handler: breakerHandler,
  );
  _check(
    blockedWhileProbing.errorOrNull?.code == 'circuit_open',
    'concurrent call fails fast during halfOpen probe',
  );
  probeGate.complete(const Ok<double, AppFailure>(12.5));
  _check((await probeFuture).isOk, 'probe ok succeeds');
  _check(breaker.state == ZfaCircuitState.closed, 'breaker closes after probe');

  // BulkheadMiddleware: bounds concurrency, queues up to maxWaiting, releases on throw.
  final bulkhead = BulkheadMiddleware<LoadPriceIntent, double>(
    maxConcurrent: 1,
    maxWaiting: 1,
    channel: 'bulk',
  );
  final slotGate = Completer<void>();
  final firstBulk = bulkhead.intercept(
    LoadPriceIntent(sku: '1'),
    ZfaContext.root(),
    (_, _) async {
      await slotGate.future;
      throw StateError('inner boom');
    },
  );
  final secondBulk = bulkhead.intercept(
    LoadPriceIntent(sku: '2'),
    ZfaContext.root(),
    (_, _) async => const Ok<double, AppFailure>(2.0),
  );
  _check(
    bulkhead.inFlight == 1 && bulkhead.waiting == 1,
    'bulkhead reports active and waiting counts',
  );
  final thirdBulk = await bulkhead.intercept(
    LoadPriceIntent(sku: '3'),
    ZfaContext.root(),
    (_, _) async => const Ok<double, AppFailure>(3.0),
  );
  _check(
    thirdBulk.errorOrNull is RateLimitFailure,
    'saturated bulkhead fails fast with RateLimitFailure',
  );
  slotGate.complete();
  Object? firstBulkErr;
  try {
    await firstBulk;
  } on StateError catch (e) {
    firstBulkErr = e;
  }
  _check(firstBulkErr is StateError, 'bulkhead propagates raw throw');
  _check(
    (await secondBulk).valueOrNull == 2.0,
    'queued call gets released slot',
  );
  _check(bulkhead.inFlight == 0, 'bulkhead releases permit after throw');

  // RateLimitMiddleware: burst limit + virtual-clock refill.
  final rlClock = ZfaVirtualClock(0);
  final rateLimiter = RateLimitMiddleware<LoadPriceIntent, double>(
    clock: rlClock,
    maxTokens: 1,
    refillInterval: const Duration(seconds: 5),
    channel: 'rate',
  );
  final rlPipeline = ZfaPipeline<LoadPriceIntent, double>(
    middlewares: <ZfaMiddleware<LoadPriceIntent, double>>[rateLimiter],
  );
  _check(
    (await rlPipeline.run(
      LoadPriceIntent(sku: 'SKU-1'),
      ZfaContext.root(clock: rlClock),
      handler: loadPrice,
    )).isOk,
    'rate limiter allows first token',
  );
  final throttled = await rlPipeline.run(
    LoadPriceIntent(sku: 'SKU-1'),
    ZfaContext.root(clock: rlClock),
    handler: loadPrice,
  );
  _check(
    throttled.errorOrNull is RateLimitFailure &&
        (throttled.errorOrNull! as RateLimitFailure).retryAfter ==
            const Duration(seconds: 5),
    'exhausted rate limiter reports retryAfter',
  );
  rlClock.advance(const Duration(seconds: 5));
  _check(
    (await rlPipeline.run(
      LoadPriceIntent(sku: 'SKU-1'),
      ZfaContext.root(clock: rlClock),
      handler: loadPrice,
    )).isOk,
    'rate limiter refills after interval',
  );

  // ZfaTokenMint + ZfaTokenRefresher + TokenRefreshMiddleware (single-flight).
  var mintCalls = 0;
  final mintGate = Completer<Result<String, AppFailure>>();
  Future<Result<String, AppFailure>> mintFn(String? stale) async {
    mintCalls++;
    return mintGate.future;
  }

  final ZfaTokenMint mint = mintFn;
  final refresher = ZfaTokenRefresher(mint: mint, initialToken: 'stale');
  final refreshMw = TokenRefreshMiddleware<LoadPriceIntent, double>(
    refresher: refresher,
    isUnauthenticated: (failure) => failure is UnauthenticatedFailure,
    withToken: (ctx, token) =>
        ctx.child(metadata: <String, Object>{'token': token}),
  );
  Future<Result<double, AppFailure>> authHandler(
    LoadPriceIntent intent,
    ZfaContext ctx,
  ) async => ctx.metadata['token'] == 'fresh'
      ? const Ok<double, AppFailure>(12.5)
      : Err<double, AppFailure>(AppFailure.unauthenticated(message: 'expired'));
  final refreshA = refreshMw.intercept(
    LoadPriceIntent(sku: 'a'),
    ZfaContext.root(),
    authHandler,
  );
  final refreshB = refreshMw.intercept(
    LoadPriceIntent(sku: 'b'),
    ZfaContext.root(),
    authHandler,
  );
  await Future<void>.delayed(Duration.zero);
  _check(refresher.isRefreshing, 'refresher reports in-flight mint');
  mintGate.complete(const Ok<String, AppFailure>('fresh'));
  final results = await Future.wait<Result<double, AppFailure>>([
    refreshA,
    refreshB,
  ]);
  _check(
    mintCalls == 1 &&
        results.every((r) => r.valueOrNull == 12.5) &&
        refresher.currentToken == 'fresh',
    'TokenRefreshMiddleware shares one mint across concurrent 401s',
  );

  // Battle-test probe: retry returning UnauthenticatedFailure stops after 1 retry.
  var alwaysFailAttempts = 0;
  final alwaysFailRefresher = ZfaTokenRefresher(
    mint: (_) async => const Ok<String, AppFailure>('still-bad'),
    initialToken: 'old',
  )..adopt('adopted');
  _check(alwaysFailRefresher.currentToken == 'adopted', 'adopt updates token');
  final onceOnlyMw = TokenRefreshMiddleware<LoadPriceIntent, double>(
    refresher: alwaysFailRefresher,
    isUnauthenticated: (f) => f is UnauthenticatedFailure,
    withToken: (ctx, token) =>
        ctx.child(metadata: <String, Object>{'token': token}),
  );
  final stillUnauth = await onceOnlyMw.intercept(
    LoadPriceIntent(sku: 'x'),
    ZfaContext.root(),
    (_, _) async {
      alwaysFailAttempts++;
      return Err<double, AppFailure>(
        AppFailure.unauthenticated(message: 'still expired'),
      );
    },
  );
  _check(
    stillUnauth.errorOrNull is UnauthenticatedFailure &&
        alwaysFailAttempts == 2,
    'TokenRefreshMiddleware retries exactly once (no infinite loop)',
  );
}

// ---------------------------------------------------------------------------
// 8. Cache middleware with each CachePolicy variant.
// ---------------------------------------------------------------------------

Future<void> _cacheMiddleware() async {
  print('== Cache middleware ==');

  var calls = 0;
  Future<Result<double, AppFailure>> handler(
    LoadPriceIntent intent,
    ZfaContext ctx,
  ) async {
    calls++;
    return Result<double, AppFailure>.ok(12.5);
  }

  ZfaCacheDecoder<LoadPriceIntent> decode = _decodeLoadPriceIntentWire;
  final clock = ZfaVirtualClock(0);

  for (final policy in <CachePolicy>[
    CachePolicy.noCache(),
    CachePolicy.cacheFirst(ttl: const Duration(minutes: 1)),
    CachePolicy.networkFirst(ttl: const Duration(minutes: 1)),
    CachePolicy.staleWhileRevalidate(maxAge: const Duration(minutes: 5)),
  ]) {
    calls = 0;
    final mw = ZfaStoreCacheMiddleware<LoadPriceIntent, double>(
      policy: policy,
      decode: decode,
      clock: () => clock.now,
      // Key the cache on the generated value-based digest so value-equal
      // intents share an entry (the kernel default is identity-based).
      digest: (intent) => intent.intentDigest(),
    );
    final p = ZfaPipeline<LoadPriceIntent, double>(
      middlewares: <ZfaMiddleware<LoadPriceIntent, double>>[mw],
    );
    final ctx = ZfaContext.root();
    await p.run(LoadPriceIntent(sku: 'SKU-1'), ctx, handler: handler);
    await p.run(LoadPriceIntent(sku: 'SKU-1'), ctx, handler: handler);
    switch (policy) {
      case NoCachePolicy():
        _check(calls == 2, 'noCache always calls handler');
      case CacheFirstPolicy():
        _check(calls == 1, 'cacheFirst serves second from cache');
      case NetworkFirstPolicy():
        _check(calls == 2, 'networkFirst always calls handler');
      case StaleWhileRevalidatePolicy():
        _check(calls == 2, 'SWR revalidates');
    }
  }

  // decodeIngress: strict mode rejects unknown keys.
  final strict = ZfaStoreCacheMiddleware<LoadPriceIntent, double>(
    policy: CachePolicy.noCache(),
    decode: decode,
    mode: ZorphyWireMode.strict,
  );
  final badIngress = strict.decodeIngress(<String, Object?>{
    'sku': 'SKU-1',
    'extra': 'unknown',
  });
  _check(
    badIngress.fold((_) => false, (f) => f is BoundaryViolationFailure),
    'strict ingress rejects unknown key',
  );
}

// ---------------------------------------------------------------------------
// 9. Controller.
// ---------------------------------------------------------------------------

Future<void> _controller() async {
  print('== Controller ==');

  final owner = Object();
  final controller =
      ZfaDefaultController<Product, ZfaUseCase<ZorphyIntentBase, Product>>(
        descriptor: Product.descriptor,
        useCase: _ProductUseCase(),
        owner: owner,
      );

  // The status signal is idle before the first dispatch.
  _check(controller.status.value is AsyncSliceIdle<Product>, 'status idle');

  // Dispatch success → Ready.
  final result = await controller.dispatch(
    LoadPriceIntent(sku: 'SKU-1'),
    ZfaContext.root(),
  );
  _check(result is Ok<Product?, AppFailure>, 'controller dispatch ok');
  _check(controller.status.value is AsyncSliceReady<Product>, 'status ready');
  controller.dispose();
  final disposedDispatch = await controller.dispatch(
    LoadPriceIntent(sku: 'SKU-1'),
    ZfaContext.root(),
  );
  _check(
    disposedDispatch.errorOrNull?.code == 'controller.disposed',
    'disposed controller returns typed Err',
  );

  // Direct ZfaController base subclass.
  final base = _CounterController(owner);
  final baseOut = await base.dispatch(
    LoadPriceIntent(sku: 'SKU-1'),
    ZfaContext.root(),
  );
  _check(
    baseOut.valueOrNull == 1 && base.state.value == 1,
    'ZfaController base',
  );
  base.dispose();
}

// ---------------------------------------------------------------------------
// 10. Feature state + AsyncSlice + PatchDraft.
// ---------------------------------------------------------------------------

void _featureStateAndAsyncSlice() {
  print('== Feature state / AsyncSlice ==');

  final state = ZfaFeatureState<Product>(descriptor: Product.descriptor);
  final p1 = Product.fromTrusted(id: 'p1', name: 'Lamp', price: 40);
  state.put(p1, AsyncSlice.ready(data: p1, isRefreshing: false));
  _check(state.length == 1, 'state has one slice');
  _check(state.get('p1') is AsyncSliceReady<Product>, 'get by key');
  _check(state.sliceFor(p1) is AsyncSliceReady<Product>, 'sliceFor');
  _check(state.remove('p1'), 'remove');
  _check(state.length == 0, 'state empty after remove');

  // AsyncSlice exhaustive switch + AsyncSliceWhenE + all 4 *Morphing extensions.
  final slices = <AsyncSlice<int>>[
    AsyncSlice.idle(),
    AsyncSlice.loading(),
    AsyncSlice.ready(data: 1, isRefreshing: false),
    AsyncSlice.failed(failure: AppFailure.network(message: 'n'), staleData: 99),
  ];
  final kinds = <String>[];
  for (final s in slices) {
    kinds.add(switch (s) {
      AsyncSliceIdle<int>() => 'idle',
      AsyncSliceLoading<int>() => 'loading',
      AsyncSliceReady<int>() => 'ready',
      AsyncSliceFailed<int>() => 'failed',
    });
    final whenLabel = AsyncSliceWhenE<int>(s).when<String>(
      asyncSliceIdle: (_) => 'idle',
      asyncSliceLoading: (_) => 'loading',
      asyncSliceReady: (_) => 'ready',
      asyncSliceFailed: (_) => 'failed',
    );
    _check(whenLabel == kinds.last, 'AsyncSliceWhenE.when matches $whenLabel');
    _check(
      AsyncSliceWhenE<int>(s).maybeWhen<String>(
            asyncSliceReady: (_) => 'ready',
            orElse: () => 'other',
          ) ==
          (s is AsyncSliceReady<int> ? 'ready' : 'other'),
      'AsyncSliceWhenE.maybeWhen works',
    );
  }
  _check(kinds.join(',') == 'idle,loading,ready,failed', 'exhaustive switch');

  final idleSlice = slices[0] as AsyncSliceIdle<int>;
  final loadingSlice = slices[1] as AsyncSliceLoading<int>;
  final readySlice = slices[2] as AsyncSliceReady<int>;
  final failedSlice = slices[3] as AsyncSliceFailed<int>;
  final AsyncSliceLoading<int> morphedLoading = AsyncSliceIdleMorphing<int>(
    idleSlice,
  ).changeToAsyncSliceLoading();
  _check(morphedLoading == AsyncSlice<int>.loading(), 'AsyncSliceIdleMorphing');
  _check(
    AsyncSliceLoadingMorphing<int>(loadingSlice)
            .changeToAsyncSliceReady(data: 7, isRefreshing: false)
            .data ==
        7,
    'AsyncSliceLoadingMorphing',
  );
  _check(
    AsyncSliceReadyMorphing<int>(readySlice)
            .changeToAsyncSliceFailed(
              failure: AppFailure.timeout(message: 'slow'),
              staleData: readySlice.data,
            )
            .staleData ==
        1,
    'AsyncSliceReadyMorphing',
  );
  _check(
    AsyncSliceFailedMorphing<int>(failedSlice)
            .changeToAsyncSliceReady(
              data: failedSlice.staleData!,
              isRefreshing: false,
            )
            .data ==
        99,
    'AsyncSliceFailedMorphing',
  );
  final AsyncSliceLoading<int> morphedFromFailed =
      AsyncSliceFailedMorphing<int>(failedSlice).changeToAsyncSliceLoading();
  _check(
    morphedFromFailed == AsyncSlice<int>.loading(),
    'AsyncSliceFailedMorphing to loading',
  );

  // AsyncSlice wire round-trip with a codec.
  final codec = ZfaCodec<int>(
    encode: (v) => v,
    decode: (raw) => raw is int
        ? BoundaryOk<int>(raw)
        : BoundaryErr<int>(
            targetType: 'int',
            violations: const <FieldViolation>[],
          ),
  );
  final wire = AsyncSlice.ready(data: 7, isRefreshing: true).toWire();
  final back = asyncSliceFromWire<int>(wire, codec: codec);
  _check(back is BoundaryOk<AsyncSlice<int>>, 'slice wire round-trip');

  // PatchDraft: empty + merge.
  final empty = PatchDraft<Product>();
  _check(empty.isEmpty, 'empty draft');
  final draft = empty
      .merge(ProductPatch().withName('A'))
      .merge(ProductPatch().withPrice(1.0));
  _check(!draft.isEmpty, 'merged draft not empty');
  _check(
    draft.patch?.toWire().containsKey('name') ?? false,
    'draft toWire has name',
  );
}

// ---------------------------------------------------------------------------
// 11. Sync outbox + conflict strategies + three-way merge.
// ---------------------------------------------------------------------------

void _syncOutbox() {
  print('== Sync outbox ==');

  // Conflict strategies (ZfaConflictStrategy is an enum since #79; the merge
  // policy it feeds is `zfaMergeThreeWay(strategy:)`).
  final local = ProductPatch().withName('local');
  final remote = ProductPatch().withName('remote');
  _check(
    zfaMergeThreeWay<Product>(
      local: local,
      remote: remote,
      strategy: ZfaConflictStrategy.localWins,
    ) is Ok<ZorphyPatch<Product>, AppFailure>,
    'localWins composes divergent edits',
  );
  _check(
    zfaMergeThreeWay<Product>(
      local: local,
      remote: remote,
      strategy: ZfaConflictStrategy.remoteWins,
    ) is Ok<ZorphyPatch<Product>, AppFailure>,
    'remoteWins composes divergent edits',
  );
  _check(
    zfaMergeThreeWay<Product>(
      local: local,
      remote: remote,
      strategy: ZfaConflictStrategy.failOnConflict,
    ).fold((_) => false, (f) => f.code == 'sync.conflict'),
    'failOnConflict → sync.conflict',
  );

  // Three-way merge: disjoint edits compose.
  final disjoint = zfaMergeThreeWay<Product>(
    local: ProductPatch().withName('A'),
    remote: ProductPatch().withPrice(9.0),
  );
  _check(disjoint is Ok<ZorphyPatch<Product>, AppFailure>, 'disjoint composes');

  // Divergent edits conflict.
  final divergent = zfaMergeThreeWay<Product>(
    local: ProductPatch().withName('A'),
    remote: ProductPatch().withName('B'),
  );
  _check(
    divergent.fold((_) => false, (f) => f.code == 'sync.conflict'),
    'divergent → sync.conflict',
  );
}

// ---------------------------------------------------------------------------
// 12. WAL journal + supervisor.
// ---------------------------------------------------------------------------

Future<void> _wal() async {
  print('== WAL ==');

  // The #79 journal is async and storage-backed; appendWire journals a wire
  // payload under an intent name (that name is what recovery rehydrates).
  final journal = ZfaWalJournal();
  final pending0 = await journal.readUncommitted();
  _check(pending0.isEmpty, 'journal starts empty');
  final r1 = await journal.appendWire(
    intentName: 'LoadPriceIntent',
    wirePayload: <String, Object?>{'sku': 'SKU-1'},
    replaySafe: true,
  );
  await journal.appendWire(
    intentName: 'LoadPriceIntent',
    wirePayload: <String, Object?>{'sku': 'SKU-2'},
    replaySafe: true,
  );
  _check((await journal.readAll()).length == 2, 'two records');
  _check((await journal.readUncommitted()).length == 2, 'both pending');

  await journal.markCommitted(r1.recordId);
  _check(
    (await journal.readUncommitted()).length == 1,
    'one pending after commit',
  );

  // Sequence allocation is monotonic per storage.
  final maxSeq = await journal.storage.maxSequence();
  _check(maxSeq == 2, 'storage max sequence is 2');

  // Supervisor: register a use case, then dispatch through the journal —
  // dispatch writes the pending record first and commits on Ok.
  final supervisor = ZfaSupervisor();
  supervisor.registerUseCase<LoadPriceIntent, double>(
    intentName: 'LoadPriceIntent',
    decodeIntent: (wire) {
      final decoded = LoadPriceIntent.fromWire(wire);
      return decoded is BoundaryOk<LoadPriceIntent>
          ? decoded.value
          : LoadPriceIntent(sku: '');
    },
    useCase: const LoadPriceUseCase(),
  );
  final ok = await supervisor.dispatch(
    'LoadPriceIntent',
    LoadPriceIntent(sku: 'SKU-1').toWire(),
    ZfaContext.root(),
  );
  _check(ok is Ok<Object?, AppFailure>, 'supervisor ok');
  _check(
    (await supervisor.journal.readUncommitted()).isEmpty,
    'committed after ok',
  );

  final bad = await supervisor.dispatch('UnknownIntent', <String, Object?>{
    'sku': 'SKU-9',
  }, ZfaContext.root());
  _check(bad is Err<Object?, AppFailure>, 'unregistered intent → err');
  _check(
    (await supervisor.journal.readUncommitted()).isEmpty,
    'unregistered dispatch journals nothing (no use case to run)',
  );

  // Journal a pending record directly, then let recover replay it — the
  // registered use case runs the journaled wire payload.
  await supervisor.journal.appendWire(
    intentName: 'LoadPriceIntent',
    wirePayload: LoadPriceIntent(sku: 'SKU-2').toWire(),
    replaySafe: true,
  );
  final recovered = await supervisor.recover(ZfaContext.root());
  _check(
    recovered.fold((committed) => committed == 1, (_) => false),
    'recover replays pending and commits the survivor',
  );
  _check(
    (await supervisor.journal.readUncommitted()).isEmpty,
    'nothing left pending after successful recover',
  );
}

// ---------------------------------------------------------------------------
// 13. Reaction bus.
// ---------------------------------------------------------------------------

Future<void> _reactionBus() async {
  print('== Reaction bus ==');

  final bus = ZfaReactionBus();
  bus.onSuccess<LoadPriceIntent, String>(
    (intent, output) => LoadPriceIntent(sku: 'next'),
    reactionId: 'chain',
  );

  final seen = <String>[];
  var hops = 0;
  final result = await bus.run(
    LoadPriceIntent(sku: 'start'),
    ZfaContext.root(),
    handler: (intent, _) async {
      seen.add(intent is LoadPriceIntent ? intent.sku : '?');
      hops++;
      // First hop returns a String (reaction matches); second returns a non-
      // String the reaction no longer matches, ending the chain.
      return Result<Object?, AppFailure>.ok(hops == 1 ? 'done' : 42);
    },
  );
  // `run` answers a report, not the terminal output: a chain that fails still
  // answers `Ok`, carrying the failure on `run.failure` (zuraffa_core#241).
  _check(result is Ok<ZfaReactionRun, AppFailure>, 'reaction ok');
  final run = result.valueOrNull!;
  _check(!run.hasFailure, 'a matching chain reports no failure');
  _check(run.fired.length == 2, 'the report counts the hops it dispatched');
  _check(seen.length == 2, 'chain ends when no reaction matches');

  // Cycle detection. `LoadPriceIntent` carries value equality (generated by
  // zorphy); the self-emitting loop is exercised here with a plain value-equal
  // type (`String`) so it is unambiguous, and the cycle guard denies it with
  // `reaction.cycle`.
  final cyclic = ZfaReactionBus();
  cyclic.onSuccess<String, String>((intent, _) => 'same', reactionId: 'loop');
  final looped = await cyclic.run(
    'same',
    ZfaContext.root(),
    handler: (intent, _) async => Result<Object?, AppFailure>.ok('same'),
  );
  final cycleReport = looped.valueOrNull!;
  _check(cycleReport.hasFailure, 'a halted cycle is a failed run');
  _check(
    cycleReport.failure is PolicyDeniedFailure &&
        cycleReport.failure!.code == 'reaction.cycle',
    'cycle → reaction.cycle',
  );

  // Depth guard.
  final deep = ZfaReactionBus(maxCascadeDepth: 1);
  deep.onSuccess<LoadPriceIntent, String>(
    (intent, _) => LoadPriceIntent(sku: 'b'),
    reactionId: 'r1',
  );
  deep.onSuccess<LoadPriceIntent, String>(
    (intent, _) => LoadPriceIntent(sku: 'c'),
    reactionId: 'r2',
  );
  final tooDeep = await deep.run(
    LoadPriceIntent(sku: 'a'),
    ZfaContext.root(),
    handler: (intent, _) async => Result<Object?, AppFailure>.ok('x'),
  );
  final depthReport = tooDeep.valueOrNull!;
  _check(
    depthReport.failure is PolicyDeniedFailure &&
        depthReport.failure!.code == 'reaction.cycleDepth',
    'depth → reaction.cycleDepth',
  );
}

// ---------------------------------------------------------------------------
// 14. Links: InMemoryZfaLink (full-duplex patch transport).
// ---------------------------------------------------------------------------

Future<void> _links() async {
  print('== Links ==');

  ZfaPatchDecoder<Product> decode = _decodeProductPatchWire;
  final link = InMemoryZfaLink<Product>(decode);
  final received = <ZorphyPatch<Product>>[];
  final sub = link.patches.listen(received.add);

  await link.send(ProductPatch().withName('A'));
  await link.send(ProductPatch().withPrice(1.0));
  await link.close();
  await sub.cancel();

  _check(received.length == 2, 'loopback delivers in order');
  _check(received.first.toWire()['name'] != null, 'first patch carries name');

  // Sending after close is a no-op.
  await link.send(ProductPatch().withName('B'));
  _check(received.length == 2, 'send after close is a no-op');

  // Closing twice is a no-op.
  await link.close();
  _check(true, 'double close is a no-op');

  // ZfaLink and ZfaLinkBase are the transport contracts every link implements.
  final ZfaLink<Product> baseLink = InMemoryZfaLink<Product>(decode);
  await baseLink.close();
  final ZfaLinkBase<Product> linkBase = InMemoryZfaLink<Product>(decode);
  await linkBase.send(ProductPatch().withName('via-base'));
  await linkBase.close();
  await linkBase.close();

  // Isolate link over one receive port used as both ends.
  final port = ReceivePort();
  final isolateLink = IsolateZfaLink<Product>(
    outgoing: port.sendPort,
    incoming: port,
    decoder: decode,
  );
  final isolateDelivered = isolateLink.patches.first.timeout(
    const Duration(seconds: 5),
  );
  await isolateLink.send(ProductPatch().withPrice(3.0));
  _check(
    (await isolateDelivered).toWire()['price'] == 3.0,
    'isolate link delivers a frame over ports',
  );
  await isolateLink.close();
  port.close();

  // Socket link over a loopback pair: newline-delimited JSON frames.
  final server = await ServerSocket.bind(InternetAddress.loopbackIPv4, 0);
  final client = await Socket.connect(
    InternetAddress.loopbackIPv4,
    server.port,
  );
  final serverSide = await server.first;
  final clientLink = SocketZfaLink<Product>(socket: client, decoder: decode);
  final serverLink = SocketZfaLink<Product>(
    socket: serverSide,
    decoder: decode,
  );
  final socketDelivered = serverLink.patches.first.timeout(
    const Duration(seconds: 5),
  );
  await clientLink.send(ProductPatch().withName('socket'));
  _check(
    (await socketDelivered).toWire()['name'] == 'socket',
    'socket link reassembles a newline frame',
  );
  await clientLink.close();
  await clientLink.close();
  await serverLink.close();
  await server.close();
}

// ---------------------------------------------------------------------------
// 15. Proof layer: virtual clock, leak detector, fuzz runner, differential
//     gate, proof harness, proof suite, wire boundary proof.
// ---------------------------------------------------------------------------

void _proof() {
  print('== Proof ==');

  // Virtual clock.
  final clock = ZfaVirtualClock(1);
  final epoch = clock.epoch;
  clock.advance(const Duration(minutes: 5));
  _check(clock.elapsed == const Duration(minutes: 5), 'clock advanced');
  _check(
    clock.now.difference(epoch) == const Duration(minutes: 5),
    'now moved',
  );
  clock.advance(const Duration(seconds: -1));
  _check(
    clock.elapsed == const Duration(minutes: 5),
    'negative advance clamped',
  );

  // Boundary fuzz runner: every malformed field is refused.
  final corpus = <Map<String, Object?>>[
    ProductWireFixtures.validMap(seed: 0),
    ProductWireFixtures.validMap(seed: 1),
  ];
  final fuzz = ZfaBoundaryFuzzRunner<Product>(
    descriptor: Product.descriptor,
    corpus: corpus,
  ).run();
  _check(fuzz.passed, 'fuzz run passed');
  _check(fuzz.leakedCases == 0, 'no leaked cases');
  _check(ZfaFuzzReportDerived(fuzz).cleanCases > 0, 'fuzz derived extension');

  // Report & row archetypes round-trip through toWire / fromWire.
  final ZfaFuzzReport fuzzRoundTrip = ZfaFuzzReport.fromWire(fuzz.toWire())
      .valueOrNull!;
  _check(fuzzRoundTrip == fuzz, 'ZfaFuzzReport wire round-trip');
  final ZfaFuzzOutcome fuzzOutcome = fuzz.rows.first;
  final ZfaFuzzCase fuzzCase = fuzzOutcome.probe;
  _check(
    ZfaFuzzCase.fromWire(fuzzCase.toWire()).valueOrNull == fuzzCase,
    'ZfaFuzzCase wire round-trip',
  );
  _check(
    ZfaFuzzOutcome.fromWire(fuzzOutcome.toWire()).valueOrNull == fuzzOutcome,
    'ZfaFuzzOutcome wire round-trip',
  );
  const fuzzRejection = ZfaFuzzRejection(index: 0, reason: 'bad seed');
  _check(
    ZfaFuzzRejection.fromWire(fuzzRejection.toWire()).valueOrNull ==
        fuzzRejection,
    'ZfaFuzzRejection wire round-trip',
  );
  // Deterministic ordering across repeated runs.
  final fuzzAgain = ZfaBoundaryFuzzRunner<Product>(
    descriptor: Product.descriptor,
    corpus: corpus,
  ).run();
  _check(fuzzAgain == fuzz, 'ZfaBoundaryFuzzRunner is deterministic');

  // Differential gate: parity + storm-proof + drift.
  final gate = const ZfaWorldDifferentialGate();
  final report = gate.run(<ZfaDifferentialBehavior>[
    ZfaDifferentialBehavior(name: 'parity', world: () => 1, real: () => 1),
    ZfaDifferentialBehavior(
      name: 'storm',
      world: () => throw StateError('world red'),
      real: () => 2,
      expectWorldRed: true,
      expectWorldError: (e) => e is StateError,
    ),
  ]);
  _check(report.verdict == ZfaDiffVerdict.pass, 'differential pass');
  _check(report.parity == 1 && report.stormProof == 1, 'parity + stormProof');
  _check(ZfaDiffReportDerived(report).parity == 1, 'diff derived extension');
  _check(ZfaDiffClass.values.length == 3, 'diff classes are exhaustive');
  _check(ZfaDiffOutcome.of(() => 1).passed, 'diff outcome captures a run');
  final ZfaDiffRow diffRow = report.rows.first;
  _check(
    ZfaDiffRow.fromWire(diffRow.toWire()).valueOrNull == diffRow,
    'ZfaDiffRow wire round-trip',
  );
  _check(
    ZfaDiffReport.fromWire(report.toWire()).valueOrNull == report,
    'ZfaDiffReport wire round-trip',
  );
  final driftReport = gate.run(<ZfaDifferentialBehavior>[
    ZfaDifferentialBehavior(name: 'drift', world: () => 1, real: () => 2),
  ]);
  _check(
    driftReport.verdict == ZfaDiffVerdict.drift &&
        driftReport.rows.single.outcome == ZfaDiffClass.drift,
    'differential gate detects injected divergence',
  );

  // Proof harness: a seeded mutant is killed.
  final harness = ZfaProofHarness(
    mutants: <ZfaSeededMutant>[const _OffByOneMutant()],
  );
  final proofReport = harness.run();
  _check(proofReport.passed, 'proof harness passed');
  _check(proofReport.killedCount == 1, 'mutant killed');
  _check(
    ZfaProofReportDerived(proofReport).score == 1.0,
    'harness derived extension',
  );
  final ZfaMutantRow mutantRow = proofReport.mutants.single;
  _check(
    ZfaMutantRow.fromWire(mutantRow.toWire()).valueOrNull == mutantRow,
    'ZfaMutantRow wire round-trip',
  );
  _check(
    ZfaProofReport.fromWire(proofReport.toWire()).valueOrNull == proofReport,
    'ZfaProofReport wire round-trip',
  );

  // Proof suite: wire-boundary flow certifies.
  final suite = ZfaProofSuite(
    flows: <ZfaProofFlow>[const ZfaWireBoundaryProof().flow()],
  );
  final suiteReport = suite.certifyAll();
  _check(suiteReport.certified, 'suite certified');
  _check(
    ZfaProofSuiteReportCertified(suiteReport).certified,
    'suite derived extension',
  );
  _check(
    ZfaProofSuiteReport.fromWire(suiteReport.toWire()).valueOrNull ==
        suiteReport,
    'ZfaProofSuiteReport wire round-trip',
  );

  // Signal leak detector: a watched node that is dropped is reclaimed.
  // (We do not assert `certified` here — GC timing is nondeterministic — but
  // we exercise the watch/verify surface.)
  final detector = ZfaSignalLeakDetector();
  final owner = Object();
  final signal = ZfaSignal<int>(owner, 1);
  detector.watch(signal);
  _check(detector.watchedCount == 1, 'watching one node');
  detector.unwatch(signal);
  _check(detector.watchedCount == 0, 'unwatched');
}

// ---------------------------------------------------------------------------
// 16. Plugin contract.
// ---------------------------------------------------------------------------

void _pluginContract() {
  print('== Plugin contract ==');

  const contract = ZfaPluginContract();
  _check(kZfaPluginApiVersion == 1, 'api version pinned');
  _check(contract.protocol == 'json-rpc', 'protocol');
  _check(contract.transport == 'stdio', 'transport');
  _check(contract.configKey == 'zfa.yaml', 'config key');
  _check(contract.generatedFileSpecType == 'GeneratedFileSpec', 'spec type');
  _check(contract.capabilities.length == 2, 'two capabilities');

  final wire = contract.toWire();
  final back = ZfaPluginContract.fromWire(wire);
  _check(back.isOk && back.getOrThrow() == contract, 'round-trip ok');

  final wrongVersion = <String, Object?>{'pluginApiVersion': 999};
  _check(
    tryDecodePluginContract(wrongVersion) == null,
    'version mismatch → null',
  );
  _check(tryDecodePluginContract('not-a-map') == null, 'non-map → null');
}

// ---------------------------------------------------------------------------
// 17. Services.
// ---------------------------------------------------------------------------

void _services() {
  print('== Services ==');

  final services = _FakeServices();
  _check(services.clock.now() == services.clock.now(), 'clock now stable');
  services.clock.sleep(const Duration(seconds: 1));
  _check(services.clock.now().second == 1, 'clock advanced via sleep');

  final id1 = services.ids.nextId();
  final id2 = services.ids.nextId();
  _check(id1 != id2, 'ids unique');

  final hash = services.hash.sha256(<int>[1, 2, 3]);
  _check(hash.isNotEmpty, 'sha256 non-empty');

  _check(services.i18n.activeLocale == 'en', 'locale');
  _check(
    services.i18n.t('greet', <String, Object?>{'sku': 'X'}) == 'greet:X',
    't interpolates',
  );

  services.session.write('k', 'v');
  _check(services.session.read('k') == 'v', 'session write/read');
  services.session.clear();
  _check(services.session.read('k') == null, 'session clear');
}

// ---------------------------------------------------------------------------
// 18. Layer spec.
// ---------------------------------------------------------------------------

void _layerSpec() {
  print('== Layer spec ==');

  final spec = ZfaLayerSpec.fromTrusted(
    publicExports: <String>['zuraffa_core'],
    persistence: ZfaPersistenceDescriptor.inMemory(),
    capabilities: <ZfaCapabilityDescriptor>[ZfaCapabilityDescriptor.clock],
    links: ZfaLinkDescriptor.inProcess,
    diContract: ZfaDiBootstrapDescriptor.fromTrusted(
      entrypoint: 'buildHost',
      singletonPolicy: ZfaSingletonPolicy.eager(),
      recoveryPolicy: ZfaRecoveryPolicy.recoverOnStartup(),
    ),
    testingContract: ZfaTestingContract.fromTrusted(
      injectFakes: true,
      deterministicClock: true,
    ),
    flutterBridge: ZfaWidgetBridgeDescriptor.fromTrusted(
      mountPoint: '/host',
      hotReload: true,
    ),
  );
  _check(
    spec.persistence == ZfaPersistenceDescriptor.inMemory(),
    'persistence',
  );
  _check(
    spec.capabilities.contains(ZfaCapabilityDescriptor.clock),
    'capabilities',
  );
  _check(spec.links == ZfaLinkDescriptor.inProcess, 'links');
  _check(spec.diContract.entrypoint == 'buildHost', 'di entrypoint');
  _check(spec.testingContract.injectFakes, 'testing injectFakes');
  _check(spec.flutterBridge.mountPoint == '/host', 'flutter mount');

  final misuse = ZfaMisuseError('bad', fixHint: 'do this');
  _check(
    misuse.message == 'bad' && misuse.fixHint == 'do this',
    'misuse fields',
  );
  _check(
    misuse == const ZfaMisuseError('bad', fixHint: 'do this'),
    'misuse equality',
  );

  // Wire codecs, WhenE and Morphing for persistence, singleton & recovery unions.
  final inMem = ZfaPersistenceDescriptor.inMemory();
  final sqlite = ZfaPersistenceDescriptor.sqlite(tasksTable: 'custom_tasks');
  final fileWal = ZfaPersistenceDescriptor.fileWal(
    directoryPath: '/tmp/zfa-wal',
    schemaVersion: 2,
  );
  for (final p in <ZfaPersistenceDescriptor>[inMem, sqlite, fileWal]) {
    final typeName = ZfaPersistenceDescriptorWireCodecs.table.typeNameOf(p)!;
    final wire = ZfaPersistenceDescriptorWireCodecs.table.encodeWire(p)!;
    final decoded = ZfaPersistenceDescriptorWireCodecs.table.decodeWire(
      typeName,
      wire,
    );
    _check(decoded == p, 'persistence wire round-trip');
    final label = ZfaPersistenceDescriptorWhenE(p).when<String>(
      inMemoryPersistenceDescriptor: (_) => 'mem',
      sqlitePersistenceDescriptor: (_) => 'sqlite',
      fileWalPersistenceDescriptor: (_) => 'wal',
    );
    _check(label.isNotEmpty, 'ZfaPersistenceDescriptorWhenE.when');
  }
  final SqlitePersistenceDescriptor morphedSqlite =
      InMemoryPersistenceDescriptorMorphing(
        inMem as InMemoryPersistenceDescriptor,
      ).changeToSqlitePersistenceDescriptor(
        tasksTable: 't',
        checkpointsTable: 'c',
        idempotencyTable: 'i',
        journalTable: 'j',
        outboxTable: 'o',
      );
  _check(morphedSqlite.tasksTable == 't', 'InMemory -> Sqlite morph');
  final FileWalPersistenceDescriptor morphedWal =
      SqlitePersistenceDescriptorMorphing(morphedSqlite)
          .changeToFileWalPersistenceDescriptor(
            directoryPath: '/tmp/wal2',
            schemaVersion: 3,
          );
  _check(morphedWal.schemaVersion == 3, 'Sqlite -> FileWal morph');
  final InMemoryPersistenceDescriptor morphedInMem =
      FileWalPersistenceDescriptorMorphing(morphedWal)
          .changeToInMemoryPersistenceDescriptor();
  _check(morphedInMem == inMem, 'FileWal -> InMemory morph');

  final eager = ZfaSingletonPolicy.eager();
  final lazy = ZfaSingletonPolicy.lazy();
  for (final s in <ZfaSingletonPolicy>[eager, lazy]) {
    final typeName = ZfaSingletonPolicyWireCodecs.table.typeNameOf(s)!;
    final wire = ZfaSingletonPolicyWireCodecs.table.encodeWire(s)!;
    _check(
      ZfaSingletonPolicyWireCodecs.table.decodeWire(typeName, wire) == s,
      'singleton policy wire round-trip',
    );
    _check(
      ZfaSingletonPolicyWhenE(s)
          .when<String>(
            eagerSingletonPolicy: (_) => 'eager',
            lazySingletonPolicy: (_) => 'lazy',
          )
          .isNotEmpty,
      'ZfaSingletonPolicyWhenE.when',
    );
  }
  final LazySingletonPolicy morphedLazy = EagerSingletonPolicyMorphing(
    eager as EagerSingletonPolicy,
  ).changeToLazySingletonPolicy();
  _check(morphedLazy == lazy, 'Eager -> Lazy morph');
  final EagerSingletonPolicy morphedEager = LazySingletonPolicyMorphing(
    lazy as LazySingletonPolicy,
  ).changeToEagerSingletonPolicy();
  _check(morphedEager == eager, 'Lazy -> Eager morph');

  final recoverNow = ZfaRecoveryPolicy.recoverOnStartup();
  final recoverLater = ZfaRecoveryPolicy.deferRecovery();
  for (final r in <ZfaRecoveryPolicy>[recoverNow, recoverLater]) {
    final typeName = ZfaRecoveryPolicyWireCodecs.table.typeNameOf(r)!;
    final wire = ZfaRecoveryPolicyWireCodecs.table.encodeWire(r)!;
    _check(
      ZfaRecoveryPolicyWireCodecs.table.decodeWire(typeName, wire) == r,
      'recovery policy wire round-trip',
    );
    _check(
      ZfaRecoveryPolicyWhenE(r)
          .when<String>(
            recoverOnStartupPolicy: (_) => 'now',
            deferRecoveryPolicy: (_) => 'later',
          )
          .isNotEmpty,
      'ZfaRecoveryPolicyWhenE.when',
    );
  }
  final DeferRecoveryPolicy morphedDefer = RecoverOnStartupPolicyMorphing(
    recoverNow as RecoverOnStartupPolicy,
  ).changeToDeferRecoveryPolicy();
  _check(morphedDefer == recoverLater, 'RecoverOnStartup -> Defer morph');
  final RecoverOnStartupPolicy morphedRecover = DeferRecoveryPolicyMorphing(
    recoverLater as DeferRecoveryPolicy,
  ).changeToRecoverOnStartupPolicy();
  _check(morphedRecover == recoverNow, 'Defer -> RecoverOnStartup morph');

  const outcome = ZfaTaskRecoveryOutcome(
    taskId: 't@v1#{}',
    taskName: 't',
    durationMillis: 12,
  );
  _check(
    ZfaTaskRecoveryOutcome.fromWire(outcome.toWire()).valueOrNull == outcome,
    'ZfaTaskRecoveryOutcome wire round-trip',
  );
}

// ---------------------------------------------------------------------------
// 19. Runtime extras: clocks, cost ledger, retry policy, concurrency pool.
// ---------------------------------------------------------------------------

Future<void> _advancedRuntime() async {
  print('== Runtime extras ==');

  final ZfaClock system = const ZfaSystemClock();
  _check(system.nowMillis > 0, 'system clock reads epoch millis');
  await system.sleep(Duration.zero);
  _check(system.now.year >= 2020, 'system clock reads a wall time');

  final ledger = ZfaCostLedger(
    limits: const CostBudget(maxTokens: 10, maxUsd: 0, maxRequests: 0),
  );
  _check(
    ledger.recordCost(tokens: 4) is Ok<CostBudget, AppFailure>,
    'ledger records spend within the ceiling',
  );
  _check(!ledger.isExhausted, 'ledger is live under the ceiling');
  _check(
    ledger.recordCost(tokens: 7) is Err<CostBudget, AppFailure>,
    'ledger reports the overrun as Err',
  );
  _check(ledger.isExhausted, 'ledger is exhausted after the overrun');
  _check(
    ledger.recordCost(tokens: -1) is Err<CostBudget, AppFailure>,
    'negative spend is refused',
  );

  final capped = ZfaTaskRetryPolicy.linear(
    maxAttempts: 3,
    retryBackoff: const Duration(seconds: 1),
    maxRetryDelay: const Duration(seconds: 2),
  );
  _check(
    capped.delayFor(attempt: 0, taskId: 'task') == Duration.zero,
    'no wait before the first attempt',
  );
  _check(
    capped.delayFor(attempt: 5, taskId: 'task') == const Duration(seconds: 2),
    'backoff is capped by maxDelay',
  );
  final jittered = ZfaTaskRetryPolicy.linear(
    maxAttempts: 3,
    retryBackoff: const Duration(seconds: 1),
    jitter: 0.5,
  );
  _check(
    jittered.delayFor(attempt: 2, taskId: 'task') ==
        jittered.delayFor(attempt: 2, taskId: 'task'),
    'jitter is deterministic per (task, attempt)',
  );
  _check(
    const ZfaTaskRetryPolicy.noRetry().maxAttempts == 1,
    'noRetry allows one attempt',
  );

  final pool = ZfaPool(2);
  final one = await pool.withResource<int>(() => 1);
  _check(one.fold((value) => value, (_) => 0) == 1, 'pool runs one resource');
  final many = await pool.withResources<int>(<FutureOr<int> Function()>[
    () => 2,
    () async => 3,
  ]);
  _check(
    many.fold((values) => values.join(','), (_) => '') == '2,3',
    'pool preserves input order',
  );
  _check(pool.stats.maxAllocated == 2, 'pool stats know the bound');
  final zeroStats = const ZfaPoolStats(
    allocated: 0,
    available: 2,
    queued: 0,
    maxAllocated: 2,
  );
  _check(
    pool.stats == zeroStats &&
        ZfaPoolStats.fromWire(zeroStats.toWire()).valueOrNull == zeroStats &&
        zeroStats.copyWith(allocated: 1, available: 1).allocated == 1,
    'ZfaPoolStats equality, copyWith, and wire round-trip preserve zero counts',
  );
  final singlePool = ZfaPool(1);
  final holdSlot = Completer<void>();
  final activeRun = singlePool.withResource<int>(() async {
    await holdSlot.future;
    return 1;
  });
  final queuedRun = singlePool.withResource<int>(() async => 2);
  _check(
    singlePool.stats.allocated == 1 &&
        singlePool.stats.available == 0 &&
        singlePool.stats.queued == 1,
    'pool stats reflect active and queued work',
  );
  holdSlot.complete();
  await Future.wait([activeRun, queuedRun]);
  await singlePool.close();
  await pool.close();
  final closed = await pool.withResource<int>(() => 4);
  _check(
    closed.fold((_) => false, (failure) => failure.code == 'pool.closed'),
    'closed pool refuses work as a typed Err',
  );
  Object? argumentError;
  try {
    ZfaPool(0);
  } on ArgumentError catch (error) {
    argumentError = error;
  }
  _check(argumentError is ArgumentError, 'pool rejects zero capacity');
}

// ---------------------------------------------------------------------------
// 20. Failure classification: kind tags, classifiers, checked wire decode.
// ---------------------------------------------------------------------------

void _failureClassification() {
  print('== Failure classification ==');

  final network = AppFailure.network(
    message: 'offline',
    reason: NetworkFailureReason.offline,
  );
  _check(
    AppFailureClassification(network).kind == 'network',
    'the classification extension is invoked explicitly',
  );
  _check(network.kind == 'network', 'kind is the stable variant tag');
  _check(!network.isTerminal, 'network is retryable, hence not terminal');
  _check(
    AppFailure.cancelled(message: 'x').isTerminal,
    'cancelled is terminal',
  );

  AppFailure? classifyCallback(Object error, StackTrace? stackTrace) =>
      error is FormatException
      ? AppFailure.boundaryViolation(
          message: 'bad input',
          violations: const <FieldViolation>[],
        )
      : null;
  final FailureClassifier callback = classifyCallback;
  final ZfaFailureClassifier<AppFailure> callbackClassifier =
      ZfaCallbackFailureClassifier<AppFailure>(callback);
  final ZfaFailureClassifier<AppFailure> byRuntimeType =
      ZfaRuntimeTypeFailureClassifier<AppFailure>(
        <String, AppFailure Function(Object, StackTrace?)>{
          'StateError': (error, stackTrace) =>
              AppFailure.unexpected(message: '$error'),
        },
      );
  final ZfaFailureClassifier<AppFailure> transport =
      ZfaTransportFailureClassifier<AppFailure>(
        (message) => AppFailure.network(
          message: message,
          reason: NetworkFailureReason.reset,
        ),
      );
  final chain = ZfaChainedFailureClassifier<AppFailure>(
    <ZfaFailureClassifier<AppFailure>>[
      callbackClassifier,
      byRuntimeType,
      transport,
    ],
  );
  _check(
    chain.classify(FormatException('x'), null) is BoundaryViolationFailure,
    'callback classifier answers first',
  );
  _check(
    chain.classify(StateError('x'), null) is UnexpectedFailure,
    'runtime-type classifier matches the exact type name',
  );
  _check(
    zfaTransportErrorTypeNames.isNotEmpty &&
        zfaTransportErrorTypeNames.contains('SocketException') &&
        zfaTransportErrorTypeNames.contains('ClientException'),
    'zfaTransportErrorTypeNames lists core transport types',
  );
  _check(
    chain.classify(SocketException('boom'), null) is NetworkFailure,
    'transport classifier recognizes SocketException',
  );
  _check(
    chain.classify(ArgumentError('x'), null) == null,
    'an unknown error falls through to the kernel default',
  );
  _check(
    AppFailure.from(ArgumentError('x'), null, chain) is UnexpectedFailure,
    'unclassified error normalizes to UnexpectedFailure',
  );

  final wire = AppFailure.interrupted(
    message: 'partial',
    partialOutput: <String, Object?>{'ok': 1},
  ).toWire();
  _check(
    appFailureFromWireChecked(wire) is BoundaryOk<AppFailure>,
    'checked wire decode accepts JSON values',
  );
  final badWire = Map<String, Object?>.of(wire)
    ..['partialOutput'] = <String, Object?>{'when': DateTime(2020)};
  _check(
    appFailureFromWireChecked(badWire) is BoundaryErr<AppFailure>,
    'checked wire decode rejects a non-JSON partial output',
  );

  final aborted = ZfaContextAbortedException(network);
  _check(
    aborted.message == network.message && aborted.failure == network,
    'the abort exception wraps its typed failure',
  );
}

// ---------------------------------------------------------------------------
// 21. Presentation, routes and the architectural annotations.
// ---------------------------------------------------------------------------

Future<void> _presentationAndRoutes() async {
  print('== Presentation / routes / annotations ==');

  final presenter = const _ProductPresenter();
  _check(
    presenter.present(
          ZfaFeatureState<Product>(descriptor: Product.descriptor),
        ) ==
        'products:0',
    'presenter projects feature state',
  );

  final routeState = ZfaRouteState.fromTrusted(
    location: '/products/7?page=2',
    path: '/products/:id',
    matchedLocation: '/products/7',
    pathParameters: const <String, String>{'id': '7'},
    queryParameters: const <String, String>{'page': '2'},
  );
  const guard = _ProductGuard();
  _check(
    guard.canActivate(routeState, ZfaContext.root()) == true,
    'guard activates a route with its path parameter',
  );
  _check(
    guard.onRejected(
          ZfaRouteState.fromTrusted(
            location: '/x',
            path: '/x',
            matchedLocation: '/x',
          ),
          ZfaContext.root(),
        ) ==
        '/not-found',
    'guard redirects a rejected route',
  );
  final params = _ProductRouteParams(routeState.pathParameters['id']!);
  _check(params.id == '7', 'typed route params carry the parsed id');

  final navigation = _MemoryNavigationPort();
  final seen = <ZfaRouteState>[];
  final subscription = navigation.stateStream.listen(seen.add);
  final context = ZfaContext.root();
  _check(
    (await navigation.goNamed(
      '/products',
      pathParameters: const <String, String>{'id': '7'},
      context: context,
    )) is Ok<void, AppFailure>,
    'goNamed succeeds',
  );
  _check(
    (await navigation.pushNamed('/details', context: context))
        is Ok<void, AppFailure>,
    'pushNamed succeeds',
  );
  _check(
    (await navigation.replaceNamed('/edit', context: context))
        is Ok<void, AppFailure>,
    'replaceNamed succeeds',
  );
  _check(
    (await navigation.pop(context)) is Ok<void, AppFailure>,
    'pop succeeds',
  );
  _check(navigation.currentState.location == '/products', 'pop reveals below');
  await Future<void>.delayed(Duration.zero);
  await subscription.cancel();
  _check(seen.length == 3, 'every move was published on stateStream');
  await navigation.dispose();
  _check(
    (await navigation.goNamed('/after', context: context))
        is Err<void, AppFailure>,
    'a disposed port answers Err instead of throwing',
  );

  const route = ZfaRoute(
    path: '/products',
    name: 'products',
    middleware: <Type>[_ProductGuard],
  );
  _check(
    route.path == '/products' && route.middleware.single == _ProductGuard,
    'route annotation carries path, name and guard types',
  );
  const durable = ZfaDurableTask(
    name: 'loadPrice',
    version: 1,
    identity: <Symbol>[#sku],
    retryPolicy: ZfaTaskRetryPolicy.noRetry(),
  );
  _check(
    durable.name == 'loadPrice' && durable.identity.single == #sku,
    'durable-task annotation declares identity fields',
  );
  const phase = ZfaPhase(name: 'fetch', memoized: true, compensate: #undoFetch);
  _check(
    phase.memoized && phase.compensate == #undoFetch,
    'phase annotation declares memoization and compensation',
  );
}

// ---------------------------------------------------------------------------
// 22. Services, dedupe middleware, replay declaration, explicit extension.
// ---------------------------------------------------------------------------

Future<void> _servicesAndMiddleware() async {
  print('== Services / middleware extras ==');

  final clock = ZfaVirtualClock(0);
  final scheduler = _VirtualScheduler(clock);
  var fired = 0;
  final cancellation = scheduler.schedule(
    const Duration(seconds: 1),
    () => fired++,
  );
  _check(
    fired == 1 && !cancellation.isCancelled,
    'scheduler fires the callback once',
  );
  cancellation.cancel();
  await scheduler.tick(const Duration(seconds: 1)).toList();
  _check(
    clock.elapsed == const Duration(seconds: 3),
    'scheduler tick advances the virtual clock',
  );

  final keyValue = _MemoryKeyValueStore();
  _check(
    await keyValue.write('k', 'v') is Ok<void, AppFailure>,
    'key-value write',
  );
  final read = await keyValue.read('k');
  _check(read.fold((value) => value, (_) => null) == 'v', 'key-value read');
  _check(keyValue.watch('k').value == 'v', 'key-value watch sees the write');

  const owner = _OwnerService();
  _check(owner.ownerId == 'example-owner', 'idempotency owner id');
  final ZfaCancellation token = CancellationToken();
  _check(!token.isCancelled, 'ZfaCancellation aliases CancellationToken');

  var calls = 0;
  final dedupe = DedupeMiddleware<LoadPriceIntent, double>(
    digest: (intent) => intent.intentDigest(),
  );
  final pipeline = ZfaPipeline<LoadPriceIntent, double>(
    middlewares: <ZfaMiddleware<LoadPriceIntent, double>>[dedupe],
  );
  Future<Result<double, AppFailure>> handler(
    LoadPriceIntent intent,
    ZfaContext context,
  ) async {
    calls++;
    await Future<void>.delayed(Duration.zero);
    return Result<double, AppFailure>.ok(1.0);
  }

  await Future.wait<Result<double, AppFailure>>(
    <Future<Result<double, AppFailure>>>[
      pipeline.run(
        LoadPriceIntent(sku: 'SKU-1'),
        ZfaContext.root(),
        handler: handler,
      ),
      pipeline.run(
        LoadPriceIntent(sku: 'SKU-1'),
        ZfaContext.root(),
        handler: handler,
      ),
    ],
  );
  _check(calls == 1, 'dedupe collapses identical in-flight calls');

  _check(
    ZfaReplayDeclaringIntent.replaySafeOf(LoadPriceIntent(sku: 'SKU-1')),
    'the generated intent declares replaySafe',
  );

  final slice = AsyncSlice<int>.ready(data: 1, isRefreshing: false);
  final codec = ZfaCodec<int>(
    encode: (value) => value,
    decode: (raw) => raw is int
        ? BoundaryOk<int>(raw)
        : BoundaryErr<int>(targetType: 'int', violations: const []),
  );
  final wire = slice.toWire();
  _check(
    asyncSliceFromWire<int>(wire, codec: codec) is BoundaryOk<AsyncSlice<int>>,
    'the generated toWire round-trips with the codec',
  );
}

// ---------------------------------------------------------------------------
// 23. Reaction extras: reactions, hops, retry policy, dead letters.
// ---------------------------------------------------------------------------

Future<void> _reactionExtras() async {
  print('== Reaction extras / dead letters ==');

  final bus = ZfaReactionBus();
  final ZfaReaction<LoadPriceIntent, String> reaction = bus
      .onSuccess<LoadPriceIntent, String>(
        (intent, output) => LoadPriceIntent(sku: 'next'),
        reactionId: 'mapped',
      );
  _check(
    reaction.matches(LoadPriceIntent(sku: 'x'), 'output'),
    'a reaction matches only its intent/output pair',
  );

  Future<Result<Object?, AppFailure>> runner(
    Object? intent,
    ZfaContext context,
  ) async => Result<Object?, AppFailure>.ok('ran');
  final ZfaReactionRunner asRunner = runner;
  final ran = await asRunner(null, ZfaContext.root());
  _check(ran.fold((value) => value, (_) => '') == 'ran', 'runner typedef');

  final chained = await bus.run(
    LoadPriceIntent(sku: 'start'),
    ZfaContext.root(),
    handler: (intent, context) async => Result<Object?, AppFailure>.ok('done'),
  );
  final ZfaReactionHop hop = chained.valueOrNull!.fired.first;
  _check(
    hop.reactionId == null && hop.attempts == 1,
    'the root hop carries no reaction id',
  );

  final retryBus = ZfaReactionBus();
  retryBus.onSuccess<LoadPriceIntent, String>(
    (intent, output) => LoadPriceIntent(sku: 'again'),
    reactionId: 'retry',
    maxDepth: 1,
    retryPolicy: const ZfaReactionRetryPolicy(
      maxAttempts: 2,
      backoff: _retryBackoff,
    ),
  );
  var dispatches = 0;
  final retried = await retryBus.run(
    LoadPriceIntent(sku: 'a'),
    ZfaContext.root(),
    handler: (intent, context) async {
      dispatches++;
      return dispatches == 2
          ? Result<Object?, AppFailure>.err(AppFailure.timeout(message: 'slow'))
          : Result<Object?, AppFailure>.ok('done');
    },
  );
  _check(
    retried.valueOrNull!.fired.last.attempts == 2,
    'a retryable hop failure is retried by the policy',
  );

  final deadLetters = InMemoryReactionDeadLetter();
  final ZfaReactionDeadLetter deadLetterPort = deadLetters;
  final entryId = await deadLetterPort.write(
    ZfaReactionDeadLetterEntry(
      intentName: 'LoadPriceIntent',
      intent: LoadPriceIntent(sku: 'x'),
      failure: AppFailure.timeout(message: 't'),
      reactionId: 'r',
      attempts: 2,
    ),
  );
  _check(
    (await deadLetters.readAll()).single.entryId == entryId,
    'in-memory dead letter is written',
  );
  await deadLetters.remove(entryId);
  _check(
    (await deadLetters.readAll()).isEmpty,
    'in-memory dead letter removed',
  );

  const codec = _LoadPriceIntentCodec();
  final walDeadLetters = ZfaWalReactionDeadLetter(
    ZfaWalJournal(),
    intentCodec: codec,
  );
  final walId = await walDeadLetters.write(
    ZfaReactionDeadLetterEntry(
      intentName: 'LoadPriceIntent',
      intent: LoadPriceIntent(sku: 'y'),
      failure: AppFailure.timeout(message: 't'),
      reactionId: 'r',
    ),
  );
  final decoded = (await walDeadLetters.readAll()).single;
  _check(
    decoded.intent is LoadPriceIntent &&
        (decoded.intent! as LoadPriceIntent).sku == 'y',
    'WAL dead letter round-trips the intent through its codec',
  );
  await walDeadLetters.remove(walId);
  _check((await walDeadLetters.readAll()).isEmpty, 'WAL dead letter removed');
}

// ---------------------------------------------------------------------------
// 24. Store extras: plans, indexes, watches, batches, mutation reports.
// ---------------------------------------------------------------------------

Future<void> _advancedStore() async {
  print('== Store extras ==');

  final registry = ZfaTypeRegistry()..register(Product.descriptor);
  final store = ZfaStore(registry: registry);
  final lamp = Product.fromTrusted(id: 'p1', name: 'Lamp', price: 40);
  store.upsert(Product.descriptor, lamp);

  final ZfaQuery<Product> query = store
      .query(Product.descriptor)
      .where(ProductFields.price.greaterThan(0));
  final ZfaQueryPlan<Product> plan = query.plan;
  _check(plan.describe().isNotEmpty, 'query plan describes itself');
  _check(store.readCandidates(plan).length == 1, 'plan reads its candidates');

  final index = zfaStoreIndex<Product>(fields: [ProductFields.price]);
  final ZfaStoreIndex<Product> typedIndex = index;
  _check(
    ZfaStoreIndexTuple<Product>(typedIndex).paths.contains('/price'),
    'index tuple extension exposes its paths',
  );
  _check(
    typedIndex.valuesOf(lamp).single == 40,
    'index tuple reads the entity values',
  );
  _check(typedIndex.tupleOf(lamp).isNotEmpty, 'index tuple renders a key');

  final ZfaWatch<List<Product>> watch = store.watchAll(Product.descriptor);
  _check(watch.value.length == 1 && !watch.isDisposed, 'watch reads');
  store.upsert(
    Product.descriptor,
    Product.fromTrusted(id: 'p2', name: 'Desk', price: 220),
  );
  _check(watch.value.length == 2, 'watch updates on a store mutation');
  watch.dispose();
  _check(watch.isDisposed, 'watch is disposed');

  final ZfaStoreMutation mutation = store.batch((ZfaStoreBatch batch) {
    batch.upsert(
      Product.descriptor,
      Product.fromTrusted(id: 'p3', name: 'Chair', price: 10),
    );
    batch.patch(Product.descriptor, 'p1', ProductPatch().withPrice(41.0));
  });
  _check(mutation.entries.length == 2, 'batch applies every staged write');
  final ZfaStoreMutationKind kind = mutation.entries.first.kind;
  _check(kind == ZfaStoreMutationKind.upsert, 'mutation entry keeps its kind');
  final ZfaStoreMutationEntry entry = mutation.entries.last;
  _check(
    entry.typeName == 'Product' && entry.key == 'p1',
    'mutation entry names the type and key',
  );
  _check(mutation.touchedKeys == 2, 'the report counts touched keys');
  _check(
    ZfaIndexPlanKind.values.length == 3,
    'the index plan kinds are exhaustive',
  );

  final ZfaDocument<Product> document = store.document(
    Product.descriptor,
    'p1',
  );
  _check(document.value?.price == 41.0, 'document view sees the batch patch');

  final adapter = InMemoryZfaStore<Product>(
    store: store,
    descriptor: Product.descriptor,
  );
  final ZfaStoreAdapter<Product> asAdapter = adapter;
  _check(asAdapter.descriptor.typeName == 'Product', 'adapter contract');
  Product seedProduct({int seed = 0}) => Product.fromTrusted(
    id: 'seed-$seed',
    name: 'Seed',
    price: seed.toDouble(),
  );
  final ZfaMockSeedBuilder<Product> seedBuilder = seedProduct;
  _check(seedBuilder(seed: 3).id == 'seed-3', 'mock seed builder');

  _check(
    ZfaDescriptorPrincipalKey<Product>(Product.descriptor)
            .zfaPrincipalKeyOf(lamp) ==
        'p1',
    'principal key extension reads the identity',
  );
  _check(
    Product.descriptor.zfaPrincipalKeyField.name == 'id',
    'principal key field names the identity component',
  );
}

// ---------------------------------------------------------------------------
// 25. Idempotency: execute once, replay committed work, leases.
// ---------------------------------------------------------------------------

Future<void> _idempotency() async {
  print('== Idempotency ==');

  final storage = InMemoryIdempotencyStorage();
  final ZfaIdempotencyStorage asStorage = storage;
  final store = ZfaIdempotencyStore(
    storage: storage,
    ownerId: 'owner-1',
    defaultLeaseDuration: const Duration(seconds: 5),
  );
  final context = ZfaContext.root();
  var runs = 0;
  Future<Result<int, AppFailure>> action(ZfaContext context) async {
    runs++;
    return Result<int, AppFailure>.ok(7);
  }

  final first = await store.executeOnce<int>(
    requestId: 'req-1',
    context: context,
    encode: (value) => <String, Object?>{'v': value},
    decode: (wire) => wire['v']! as int,
    action: action,
    replayPolicy: ZfaReplayPolicy.safe,
  );
  _check(
    first.fold((value) => value, (_) => 0) == 7 && runs == 1,
    'the first execution runs the action',
  );
  final replay = await store.executeOnce<int>(
    requestId: 'req-1',
    context: context,
    encode: (value) => <String, Object?>{'v': value},
    decode: (wire) => wire['v']! as int,
    action: action,
    replayPolicy: ZfaReplayPolicy.safe,
  );
  _check(
    replay.fold((value) => value, (_) => 0) == 7 && runs == 1,
    'a committed result replays without running the action',
  );
  final record = await asStorage.load('req-1');
  _check(
    record?.status == ZfaIdempotencyStatus.committed,
    'the record is committed',
  );
  _check(
    record?.replayPolicy == ZfaReplayPolicy.safe,
    'the replay policy is persisted',
  );
  final ZfaIdempotencyRecord typedRecord = record!;
  _check(
    ZfaIdempotencyRecord.fromWire(typedRecord.toWire()).valueOrNull ==
        typedRecord,
    'ZfaIdempotencyRecord survives wire round-trip',
  );

  // ZfaProfileScope, ZfaProfileScoped and ZfaIdempotencyStorageProfiles.
  final scopeA = ZfaProfileScope.named('tenant-a');
  final scopeB = ZfaProfileScope.named('tenant-b');
  _check(
    ZfaProfileScope.root.isRoot &&
        scopeA.child('sub').id == 'tenant-a/sub' &&
        ZfaProfileScope.named('a').qualify('b/c') !=
            ZfaProfileScope.named('a/b').qualify('c'),
    'ZfaProfileScope qualifies keys injectively',
  );
  final ZfaProfileScoped<ZfaIdempotencyStorage> scoped = storage;
  _check(scoped.profileScope == ZfaProfileScope.root, 'root profile scope');
  final storageA = ZfaIdempotencyStorageProfiles(asStorage).forProfile(scopeA);
  final storageB = ZfaIdempotencyStorageProfiles(asStorage).forProfile(scopeB);
  await storageA.commit(typedRecord.copyWith(requestId: 'isolated-1'));
  _check(
    await storageA.load('isolated-1') != null &&
        await storageB.load('isolated-1') == null,
    'ZfaIdempotencyStorageProfiles isolates profiles',
  );
  Object? badScopeErr;
  try {
    ZfaProfileScope.named('');
  } on ArgumentError catch (e) {
    badScopeErr = e;
  }
  _check(badScopeErr is ArgumentError, 'empty profile scope id rejected');
  Object? traversalErr;
  try {
    ZfaProfileScope.named('a/../b');
  } on ArgumentError catch (e) {
    traversalErr = e;
  }
  _check(traversalErr is ArgumentError, 'relative profile segment rejected');
  _check(
    !await store.renewLease(requestId: 'req-1', context: context),
    'a committed lease cannot be renewed',
  );
  _check(
    await store.compactOlderThan(const Duration(days: 1), context: context) ==
        0,
    'nothing old enough to compact',
  );
}

// ---------------------------------------------------------------------------
// 26. Module lifecycle: descriptors, configure, start, reverse teardown.
// ---------------------------------------------------------------------------

Future<void> _moduleLifecycle() async {
  print('== Module lifecycle ==');

  final log = <String>[];
  final module = _ExampleModule(log);
  final registry = ZfaTypeRegistry();
  module.registerDescriptors(registry);
  _check(registry.contains('Product'), 'module registered its descriptor');

  final builder = ZfaBootstrapBuilder();
  module.configure(builder);
  _check(
    builder.failureClassifiers.length == 1,
    'module configured a classifier',
  );
  _check(
    builder.buildFailureClassifier().classify(FormatException('x'), null)
        is BoundaryViolationFailure,
    'the bootstrap chain classifies',
  );
  _check(
    builder.reactionRegistrars.length == 1,
    'module registered a reaction',
  );
  _check(
    builder.taskRegistrars.length == 1,
    'module registered a task registrar',
  );
  _check(
    builder.backgroundSchedules.length == 1,
    'module registered a background schedule',
  );

  final started = await module.start(ZfaContext.root());
  _check(started is Ok<void, AppFailure>, 'module starts');
  await module.stop();
  await module.stop();
  _check(
    log.join(',') == 'register,configure,start,stop,stop',
    'lifecycle runs in order and teardown is idempotent',
  );
}

// ---------------------------------------------------------------------------
// 27. Durable task runner: phases, checkpoints, memo, registry, use case.
// ---------------------------------------------------------------------------

Future<void> _taskRunnerSection() async {
  print('== Durable task runner ==');

  final storage = InMemoryTaskStorage();
  final ZfaTaskStorage asStorage = storage;
  final registry = ZfaTaskRegistry()
    ..register<int, int>(
      taskName: 'doubleTask',
      decodeInitialInput: (wire) => wire['v']! as int,
      buildTask: _doubleTask,
    );
  final runner = ZfaTaskRunner(
    storage: storage,
    ownerId: 'runner-1',
    registry: registry,
    retryPolicy: ZfaTaskRetryPolicy.noRetry(),
  );
  final context = ZfaContext.root();
  final task = _doubleTask(21);

  final result = await runner.runOrResume(task, context);
  _check(
    result.fold((value) => value, (_) => 0) == 42,
    'the runner executes a phase',
  );
  final record = await asStorage.loadTask(task.taskId);
  _check(
    record?.status == ZfaTaskStatus.completed,
    'the task record is completed',
  );
  final checkpoints = await asStorage.loadCheckpoints(task.taskId);
  _check(
    checkpoints.any(
      (checkpoint) => checkpoint.status == ZfaCheckpointStatus.committed,
    ),
    'the phase checkpoint is committed',
  );
  final ZfaTaskRecord typedTaskRecord = record!;
  _check(
    zfaDecodeTaskRecord(typedTaskRecord.toWire()).valueOrNull!.taskId ==
        task.taskId,
    'the task record wire decodes back',
  );
  final ZfaTaskCheckpoint typedCheckpoint = checkpoints.first;
  _check(
    ZfaTaskCheckpoint.fromWire(typedCheckpoint.toWire()).valueOrNull ==
        typedCheckpoint,
    'ZfaTaskCheckpoint survives wire round-trip',
  );
  final taskScopeA = ZfaTaskStorageProfiles(asStorage)
      .forProfile(ZfaProfileScope.named('task-a'));
  _check(
    ZfaTaskStorageProfiles(taskScopeA).profileScope.id == 'task-a' &&
        await taskScopeA.loadTask(task.taskId) == null,
    'ZfaTaskStorageProfiles isolates profiles',
  );
  final List<ZfaTaskResumeOutcome> outcomes = await runner.resumeAll(context);
  _check(outcomes.isEmpty, 'nothing incomplete is left to resume');

  final memo = ZfaMemo(storage, ownerId: 'runner-1');
  var computed = 0;
  Future<int> compute() async {
    computed++;
    return 9;
  }

  final firstMemo = await memo.getOrCompute<int>(
    taskId: task.taskId,
    taskName: task.name,
    taskVersion: task.version,
    memoKey: 'k',
    toWire: (value) => <String, Object?>{'v': value},
    fromWire: (wire) => wire['v']! as int,
    compute: compute,
  );
  final secondMemo = await memo.getOrCompute<int>(
    taskId: task.taskId,
    taskName: task.name,
    taskVersion: task.version,
    memoKey: 'k',
    toWire: (value) => <String, Object?>{'v': value},
    fromWire: (wire) => wire['v']! as int,
    compute: compute,
  );
  _check(
    firstMemo == 9 && secondMemo == 9 && computed == 1,
    'ZfaMemo computes once and replays',
  );

  final durable = _DurableLoadPrice(runner);
  final durableResult = await durable.call(
    LoadPriceIntent(sku: 'SKU-1'),
    context,
  );
  _check(
    durableResult.fold((value) => value, (_) => 0) == 12.5,
    'the declarative durable use case runs',
  );
  final ZfaUseCase<LoadPriceIntent, double> asUseCase = durable.toUseCase();
  final adapted = await asUseCase.call(LoadPriceIntent(sku: 'SKU-1'), context);
  _check(
    adapted.fold((value) => value, (_) => 0) == 12.5,
    'the durable use case adapts to ZfaUseCase and replays its answer',
  );
}

// ---------------------------------------------------------------------------
// 28. Sync outbox and worker: policy, codec, drain, transport, conflict.
// ---------------------------------------------------------------------------

Future<void> _syncSection() async {
  print('== Sync outbox / worker ==');

  final policy = ZfaSyncDrainPolicy.interval(
    const Duration(seconds: 1),
    retryBackoff: const Duration(milliseconds: 100),
  );
  _check(policy.tickDelay == const Duration(seconds: 1), 'interval tick delay');
  _check(!policy.drainsOnEnqueue, 'interval does not drain on enqueue');
  _check(
    policy.retryDelay(2) == const Duration(milliseconds: 200),
    'retry delay grows linearly',
  );
  _check(
    const ZfaSyncDrainPolicy.onEnqueue().drainsOnEnqueue,
    'onEnqueue drains when the queue grows',
  );
  _check(
    const ZfaSyncDrainPolicy.manual().tickDelay == Duration.zero,
    'manual has no tick delay',
  );

  final storage = InMemoryOutboxStorage();
  final ZfaOutboxStorage asStorage = storage;
  final codec = zfaDescriptorOutboxCodec<Product, String>(
    Product.descriptor,
    patchFromWire: ProductPatch.fromWire,
  );
  final ZfaOutboxCodec<Product, String> asCodec = codec;
  final outbox = ZfaSyncOutbox<Product, String>(
    storage: storage,
    codec: codec,
    conflictStrategy: ZfaConflictStrategy.localWins,
    createdAtMillis: () => 0,
  );
  await outbox.enqueue('p1', ProductPatch().withName('A'), requestId: 'req-1');
  final pending = await asStorage.readPending();
  _check(pending.length == 1, 'the outbox storage holds one entry');
  final outboxScopeA = ZfaOutboxStorageProfiles(asStorage)
      .forProfile(ZfaProfileScope.named('outbox-a'));
  _check(
    ZfaOutboxStorageProfiles(outboxScopeA).profileScope.id == 'outbox-a' &&
        (await outboxScopeA.readPending()).isEmpty,
    'ZfaOutboxStorageProfiles isolates profiles',
  );
  final ZfaOutboxEntry entry = pending.single;
  _check(entry.entityType.isNotEmpty, 'the entry carries its entity type');
  final decodedEntry = zfaDecodeOutboxEntry(entry.toWire());
  _check(
    decodedEntry is BoundaryOk<ZfaOutboxEntry>,
    'the entry wire decodes with retry defaults',
  );
  final ZfaDecodedOutboxMutation decodedMutation = ZfaDecodedOutboxMutation(
    key: 'p1',
    patch: ProductPatch().withName('A'),
    replacesEntryIds: <String>[entry.entryId],
  );
  _check(
    decodedMutation.replacesEntryIds.single == entry.entryId,
    'a decoded mutation names the entries it replaces',
  );
  _check(
    asCodec.encodePatch(ProductPatch().withName('B')).containsKey('name'),
    'the descriptor codec encodes a patch',
  );
  _check(
    zfaSyncIdempotencyKey(<String>['a', 'b'], 'cursor').isNotEmpty,
    'the idempotency key is canonical',
  );

  final transport = _MemorySyncTransport();
  final worker = ZfaSyncWorker<Product, String>(
    outbox: outbox,
    clock: _ClockProvider(ZfaVirtualClock(0)),
    transport: transport,
    policy: policy,
  );
  final tick = await worker.tick();
  _check(
    tick is Ok<ZfaSyncTick<Product, String>, AppFailure>,
    'the worker tick succeeds',
  );
  final ZfaSyncTick<Product, String> syncTick = tick.valueOrNull!;
  _check(syncTick.pushed.length == 1, 'the worker pushed the queued key');
  _check(transport.pushes.length == 1, 'the transport received the push');
  final ZfaSyncPull<Product, String> pull =
      (await transport.remotePatches()).valueOrNull!;
  _check(pull.cursor == 'cursor-1', 'the transport answers a pull');
  worker.dispose();

  final ZfaSyncConflict<Product, String> conflict =
      ZfaSyncConflict<Product, String>(
        key: 'p1',
        local: ProductPatch().withName('A'),
        remote: ProductPatch().withName('B'),
        conflictingPaths: <String>['/name'],
      );
  _check(
    conflict.failure.code == 'sync.conflict',
    'a conflict reaches the caller as a typed failure',
  );
  final drained = await outbox.resolve(
    const <String, ZorphyPatch<Product>>{},
    dueAtMillis: 0,
  );
  _check(
    drained is Ok<ZfaOutboxDrain<Product, String>, AppFailure>,
    'resolve answers a drain',
  );
  final ZfaOutboxDrain<Product, String> drain = drained.valueOrNull!;
  _check(drain.entryIds.isEmpty, 'the pushed entry was retired');
}

// ---------------------------------------------------------------------------
// 29. WAL storage: JSONL segment, record keys, intent registry.
// ---------------------------------------------------------------------------

Future<void> _walStorageSection() async {
  print('== WAL storage / intent registry ==');

  final storage = InMemoryJournalStorage();
  final ZfaJournalStorage asStorage = storage;
  final journal = ZfaWalJournal(asStorage);
  final registry = ZfaIntentRegistry()
    ..register<LoadPriceIntent>(
      intentName: 'LoadPriceIntent',
      decode: (wire) => LoadPriceIntent(sku: (wire['sku'] as String?) ?? ''),
    );
  _check(registry.isRegistered('LoadPriceIntent'), 'intent registry lookup');
  final rehydrated = registry.rehydrate('LoadPriceIntent', <String, Object?>{
    'sku': 'SKU-1',
  });
  _check(
    rehydrated is Ok<ZorphyIntentBase, AppFailure>,
    'a registered intent rehydrates',
  );
  _check(
    registry.rehydrate('Nope', const <String, Object?>{})
        is Err<ZorphyIntentBase, AppFailure>,
    'an unregistered intent is a typed Err',
  );

  final record = await journal.appendWire(
    intentName: 'LoadPriceIntent',
    wirePayload: <String, Object?>{'sku': 'SKU-1'},
    replaySafe: true,
  );
  _check(record.status == ZfaWalStatus.pending, 'a new record is pending');
  final ZfaWalRecord typedWalRecord = record;
  _check(
    ZfaWalRecord.fromWire(typedWalRecord.toWire()).valueOrNull ==
        typedWalRecord,
    'ZfaWalRecord survives wire round-trip',
  );
  _check(
    ZfaWalRecordKey(record).recordId == record.recordId,
    'the record-key extension is invoked explicitly',
  );
  final journalScopeA = ZfaJournalStorageProfiles(asStorage)
      .forProfile(ZfaProfileScope.named('journal-a'));
  _check(
    ZfaJournalStorageProfiles(journalScopeA).profileScope.id == 'journal-a' &&
        (await journalScopeA.readAll()).isEmpty,
    'ZfaJournalStorageProfiles isolates profiles',
  );
  await journal.markCommitted(record.recordId);
  _check(
    (await journal.readUncommitted()).isEmpty,
    'a committed record is no longer pending',
  );

  final segment = InMemoryJournalSegment();
  final ZfaJournalSegment asSegment = segment;
  final jsonl = JsonlJournalStorage(asSegment);
  final ZfaJournalStorageDurability durableJournal = jsonl;
  final jsonlJournal = ZfaWalJournal(jsonl);
  final appended = await jsonlJournal.appendWire(
    intentName: 'LoadPriceIntent',
    wirePayload: <String, Object?>{'sku': 'SKU-2'},
    replaySafe: true,
  );
  await durableJournal.fsync();
  _check(
    (await jsonl.readAll()).single.recordId == appended.recordId,
    'the JSONL segment round-trips a record',
  );
  await jsonl.markCommitted(appended.recordId);
  _check((await jsonl.readUncommitted()).isEmpty, 'the JSONL commit lands');
  _check((await asSegment.readBytes()).isNotEmpty, 'the segment holds bytes');

  // Reopen the same segment on a new handle and verify persistence.
  final reopened = JsonlJournalStorage(asSegment);
  _check(
    (await reopened.readAll()).single.recordId == appended.recordId,
    'JsonlJournalStorage survives reopen',
  );
  await durableJournal.close();

  // Battle-test probe: a corrupt complete trailing line fails closed with StorageFailure.
  final corruptSeg = InMemoryJournalSegment(utf8.encode('{corrupt\n'));
  final corruptJournal = JsonlJournalStorage(corruptSeg);
  Object? corruptErr;
  try {
    await corruptJournal.readAll();
  } on AppFailure catch (failure) {
    corruptErr = failure;
  }
  _check(
    corruptErr is StorageFailure && corruptErr.code == 'corrupt_wal_record',
    'corrupt JSONL line fails closed with StorageFailure',
  );
}

// ---------------------------------------------------------------------------
// 30. Mock scenario policy.
// ---------------------------------------------------------------------------

void _testingPolicies() {
  print('== Testing policies ==');

  final labels = <String>[];
  for (final policy in MockScenarioPolicy.values) {
    labels.add(switch (policy) {
      MockScenarioPolicy.happyPath => 'happy',
      MockScenarioPolicy.empty => 'empty',
      MockScenarioPolicy.failure => 'failure',
      MockScenarioPolicy.timeout => 'timeout',
      MockScenarioPolicy.cancelled => 'cancelled',
    });
  }
  _check(
    labels.join(',') == 'happy,empty,failure,timeout,cancelled',
    'the mock scenario policy is exhaustive',
  );
}

// ---------------------------------------------------------------------------
// 31. REQ-07: Money, FX rates & ISO 4217 arithmetic.
// ---------------------------------------------------------------------------

void _moneyAndFx() {
  print('== Money / FX / ISO 4217 ==');

  _check(zfaIso4217MinorUnits['JPY'] == 0, 'ISO 4217 table lists JPY');
  _check(zfaIso4217MinorUnitDigits('USD') == 2, 'USD has 2 minor digits');
  _check(zfaIso4217MinorUnitDigits('jpy') == 0, 'JPY has 0 minor digits');
  _check(zfaIso4217MinorUnitDigits('KWD') == 3, 'KWD has 3 minor digits');

  final usd = const ZfaMoney(amountMinor: 100, currencyCode: 'USD');
  final jpy = const ZfaMoney(amountMinor: 500, currencyCode: 'JPY');
  final kwd = const ZfaMoney(amountMinor: 1250, currencyCode: 'KWD');
  _check(
    ZfaMoney.fromWire(usd.toWire()).valueOrNull == usd &&
        ZfaMoney.fromWire(kwd.toWire()).valueOrNull == kwd,
    'ZfaMoney survives wire round-trip',
  );
  final fx = const ZfaFxRate(numerator: 1, denominator: 100);
  _check(
    ZfaFxRate.fromWire(fx.toWire()).valueOrNull == fx,
    'ZfaFxRate survives wire round-trip',
  );

  // Exact add/subtract & currency-mismatch refusal.
  _check(
    ZfaMoneyArithmetic(usd)
            .add(const ZfaMoney(amountMinor: 50, currencyCode: 'USD'))
            .valueOrNull ==
        const ZfaMoney(amountMinor: 150, currencyCode: 'USD'),
    'same-currency add is exact',
  );
  _check(
    ZfaMoneyArithmetic(usd)
            .subtract(const ZfaMoney(amountMinor: 25, currencyCode: 'USD'))
            .valueOrNull ==
        const ZfaMoney(amountMinor: 75, currencyCode: 'USD'),
    'same-currency subtract is exact',
  );
  _check(
    ZfaMoneyArithmetic(usd).add(jpy).isErr,
    'cross-currency add without FX rate returns Err',
  );
  _check(
    ZfaMoneyArithmetic(usd).add(jpy, fxRate: fx).valueOrNull ==
        const ZfaMoney(amountMinor: 600, currencyCode: 'USD'),
    'cross-currency add converts with exact FX rate',
  );

  // Every ZfaMoneyRounding mode.
  final five = const ZfaMoney(amountMinor: 5, currencyCode: 'USD');
  _check(
    ZfaMoneyArithmetic(five)
            .multiply(
              1,
              denominator: 2,
              rounding: ZfaMoneyRounding.halfAwayFromZero,
            )
            .valueOrNull!
            .amountMinor ==
        3,
    'halfAwayFromZero rounds 5/2 to 3',
  );
  _check(
    ZfaMoneyArithmetic(five)
            .multiply(1, denominator: 2, rounding: ZfaMoneyRounding.halfEven)
            .valueOrNull!
            .amountMinor ==
        2,
    'halfEven rounds 5/2 to 2',
  );
  _check(
    ZfaMoneyArithmetic(five)
            .multiply(1, denominator: 2, rounding: ZfaMoneyRounding.towardZero)
            .valueOrNull!
            .amountMinor ==
        2,
    'towardZero rounds 5/2 to 2',
  );
  _check(
    ZfaMoneyArithmetic(const ZfaMoney(amountMinor: -5, currencyCode: 'USD'))
            .multiply(1, denominator: 2, rounding: ZfaMoneyRounding.floor)
            .valueOrNull!
            .amountMinor ==
        -3,
    'floor rounds -5/2 to -3',
  );
  _check(
    ZfaMoneyArithmetic(five)
            .multiply(1, denominator: 2, rounding: ZfaMoneyRounding.ceiling)
            .valueOrNull!
            .amountMinor ==
        3,
    'ceiling rounds 5/2 to 3',
  );

  // Allocation preserves remainder exactly ($1.00 / 3 => 34, 33, 33).
  final shares = ZfaMoneyArithmetic(usd)
      .allocate(const <int>[1, 1, 1])
      .valueOrNull!;
  _check(
    shares.map((s) => s.amountMinor).toList().join(',') == '34,33,33' &&
        shares.fold<int>(0, (sum, s) => sum + s.amountMinor) == 100,
    'allocation distributes remainder without losing cents',
  );
}

// ---------------------------------------------------------------------------
// 32. REQ-08: App version gate, feature flags, connectivity, market, principal.
// ---------------------------------------------------------------------------

Future<void> _versionFlagsConnectivityPrincipal() async {
  print('== Version gate / flags / connectivity / principal ==');

  _check(
    compareAppVersions('8.0.0-dev.9', '8.0.0-dev.10') < 0 &&
        compareAppVersions('8.0.0-dev.10', '8.0.0') < 0,
    'compareAppVersions handles numeric prerelease ordering',
  );

  const market = ZfaMarketContext(
    languageTag: 'en-US',
    countryCode: 'US',
    currencyCode: 'USD',
    timeZoneId: 'America/New_York',
    isRtl: false,
  );
  _check(
    ZfaMarketContext.fromWire(market.toWire()).valueOrNull == market,
    'ZfaMarketContext survives wire round-trip',
  );

  const policy = ZfaAppVersionPolicy(
    minimumSupportedVersion: '2.0.0',
    latestVersion: '2.5.0',
    storeUrl: 'https://example.invalid/store',
    storeUrlsByCountry: <String, String>{'US': 'https://example.invalid/us'},
  );
  _check(
    ZfaAppVersionPolicy.fromWire(policy.toWire()).valueOrNull == policy,
    'ZfaAppVersionPolicy survives wire round-trip',
  );
  final AppVersionPolicySource versionSource = InMemoryAppVersionPolicySource(
    policy,
  );
  final gate = AppVersionGateService(
    market: market,
    currentVersion: '1.9.0',
    source: versionSource,
  );
  _check((await gate.refresh()).isOk, 'version gate refresh ok');
  _check(
    gate.status == AppVersionStatus.forceUpgradeRequired && gate.blocksApp,
    'below minimumSupportedVersion requires force upgrade',
  );
  gate.currentVersion = '2.2.0';
  _check(
    gate.status == AppVersionStatus.softUpgradeAvailable && !gate.blocksApp,
    'below latestVersion offers soft upgrade',
  );
  gate.currentVersion = '2.5.0';
  _check(
    gate.status == AppVersionStatus.supported,
    'at latestVersion is supported',
  );
  gate.applyPolicy(policy.copyWith(maintenance: true));
  _check(
    gate.status == AppVersionStatus.regionalMaintenance && gate.blocksApp,
    'maintenance overrides supported version',
  );

  final flags = <ZfaFeatureFlag>[
    const ZfaFeatureFlag(
      key: 'checkout.fast',
      type: ZfaFeatureFlagType.boolean,
      boolValue: true,
    ),
    const ZfaFeatureFlag(
      key: 'checkout.label',
      type: ZfaFeatureFlagType.string,
      stringValue: 'Pay',
    ),
    const ZfaFeatureFlag(
      key: 'checkout.max_items',
      type: ZfaFeatureFlagType.integer,
      intValue: 10,
    ),
  ];
  for (final flag in flags) {
    _check(
      ZfaFeatureFlag.fromWire(flag.toWire()).valueOrNull == flag,
      'ZfaFeatureFlag survives wire round-trip (${flag.key})',
    );
  }
  final flagSource = InMemoryFeatureFlagSource(flags);
  final FeatureFlagSource asFlagSource = flagSource;
  final flagCache = InMemoryFeatureFlagCache();
  final FeatureFlagCache asFlagCache = flagCache;
  final flagService = FeatureFlagService(
    market: market,
    appVersion: '2.5.0',
    accountId: 'acct-1',
    source: asFlagSource,
    cache: asFlagCache,
  );
  _check((await flagService.refresh()).isOk, 'feature flag refresh ok');
  _check(
    flagService.boolFlag('checkout.fast') &&
        flagService.stringFlag('checkout.label') == 'Pay' &&
        flagService.intFlag('checkout.max_items') == 10,
    'all three ZfaFeatureFlagType evaluators work',
  );
  flagSource.fail(AppFailure.network(message: 'offline'));
  _check(
    (await flagService.refresh()).isErr &&
        flagService.boolFlag('checkout.fast'),
    'failed refresh falls back to cached flags',
  );

  final connectivity = ZfaConnectivityService(
    initial: ZfaConnectivityState.offline,
  );
  final transitions = <String>[];
  final detach = connectivity.onConnectivityChange((prev, next) {
    transitions.add('${prev.name}->${next.name}');
  });
  connectivity.update(ZfaConnectivityState.wifi);
  connectivity.update(ZfaConnectivityState.wifi);
  connectivity.update(ZfaConnectivityState.cellular);
  detach();
  _check(
    transitions.join(',') == 'offline->wifi,wifi->cellular' &&
        connectivity.isOnline &&
        connectivity.isMetered,
    'connectivity emits only real transitions',
  );

  const principal = ZfaPrincipal(
    id: 'user-42',
    kind: ZfaPrincipalKind.authenticated,
    scopes: <String>['read', 'write'],
  );
  _check(
    ZfaPrincipal.fromWire(principal.toWire()).valueOrNull == principal &&
        principal.copyWith(id: '').kind == ZfaPrincipalKind.authenticated,
    'ZfaPrincipal survives wire round-trip and copyWith',
  );
}

// ---------------------------------------------------------------------------
// 33. REQ-09: Platform call guard, failure mapper & port registry.
// ---------------------------------------------------------------------------

Future<void> _platformCallGuardAndPorts() async {
  print('== Platform call guard / ports ==');

  final registry = ZfaPlatformPortRegistry<_FakePlatformPort>(
    _FakePlatformPort.new,
  );
  final first = registry.port;
  final replacement = _FakePlatformPort();
  registry.register(replacement);
  _check(
    identical(registry.port, replacement),
    'registry replaces active port',
  );
  await registry.resetForTesting();
  _check(replacement.disposeCount == 1, 'resetForTesting disposes cached port');
  _check(!identical(registry.port, replacement), 'port recreated after reset');
  await registry.dispose();
  _check(first.disposeCount == 0, 'unregistered port stays caller-owned');
  Object? closedErr;
  try {
    registry.port;
  } on StateError catch (e) {
    closedErr = e;
  }
  _check(closedErr is StateError, 'disposed registry throws StateError');

  const mapper = ZfaPlatformFailureMapper();
  const guard = ZfaPlatformCallGuard(mapper: mapper);
  final ctx = ZfaContext.root();
  final missing = await guard.run<int>(
    () async => throw const MissingPluginException('nope'),
    context: ctx,
  );
  _check(
    missing.errorOrNull is NotFoundFailure &&
        missing.errorOrNull!.code == zfaPlatformMissingPluginCode,
    'MissingPluginException maps to NotFoundFailure with code',
  );
  final channel = await guard.run<int>(
    () async => throw const PlatformException('err'),
    context: ctx,
  );
  _check(
    channel.errorOrNull is UnexpectedFailure &&
        channel.errorOrNull!.code == zfaPlatformChannelErrorCode,
    'PlatformException maps to UnexpectedFailure with code',
  );
  final native = await guard.run<int>(
    () async => throw StateError('ffi trap'),
    context: ctx,
  );
  _check(
    native.errorOrNull is UnexpectedFailure &&
        native.errorOrNull!.code == zfaPlatformNativeErrorCode,
    'native error maps to UnexpectedFailure with code',
  );
}

// ---------------------------------------------------------------------------
// 34. REQ-10: Telemetry records & service registry.
// ---------------------------------------------------------------------------

Future<void> _telemetryAndServiceRegistry() async {
  print('== Telemetry / service registry ==');

  final clock = ZfaVirtualClock(0);
  final ctx = ZfaContext.root(clock: clock);
  final sink = RecordingTelemetrySink();
  final TelemetryInstrumentation instrumentation = sink;

  final span = zfaSpanRecord(
    name: 'db.query',
    timestamp: clock.now,
    traceId: ctx.traceId,
    elapsed: const Duration(milliseconds: 5),
    spanId: ctx.spanId,
    status: TelemetryStatus.ok,
  );
  final metric = zfaMetricRecord(
    name: 'cache.hit',
    timestamp: clock.now,
    traceId: ctx.traceId,
    value: 1,
  );
  final ctxSpan = zfaContextSpanRecord(
    name: 'http.get',
    context: ctx,
    elapsed: const Duration(milliseconds: 10),
    status: TelemetryStatus.error,
  );
  instrumentation.record(span);
  instrumentation.record(metric);
  instrumentation.record(ctxSpan);

  _check(sink.records.length == 3, 'instrumentation records spans & metrics');
  _check(
    ctxSpan.traceId == ctx.traceId && ctxSpan.spanId == ctx.spanId,
    'zfaContextSpanRecord preserves traceId and spanId',
  );
  _check(
    span.severity == TelemetrySeverity.info &&
        span.kind == TelemetrySignalKind.span &&
        span.status == TelemetryStatus.ok &&
        metric.kind == TelemetrySignalKind.metric &&
        ctxSpan.severity == TelemetrySeverity.error,
    'TelemetryRecord carries exact severity/status/kind',
  );
  for (final record in sink.records) {
    _check(
      TelemetryRecord.fromWire(record.toWire()).valueOrNull == record,
      'TelemetryRecord survives wire round-trip (${record.name})',
    );
  }

  const labelKey = ZfaServiceKey<String>('label');
  const credsKey = ZfaServiceKey<SecureCredentialService>('creds');
  const sinkKey = ZfaServiceKey<TelemetrySinkService>('telemetry');
  final scope = ZfaServiceScope();
  final ZfaServiceRegistry root = scope;
  root.register<String>(labelKey, 'root');
  root.register<SecureCredentialService>(
    credsKey,
    _FakeSecureCredentialService(),
  );
  root.register<TelemetrySinkService>(sinkKey, sink);

  final child = root.child();
  child.register<String>(labelKey, 'child');
  _check(
    root.resolve<String>(labelKey) == 'root' &&
        child.resolve<String>(labelKey) == 'child',
    'child ZfaServiceScope overrides without mutating parent',
  );
  final creds = child.resolve<SecureCredentialService>(credsKey);
  _check((await creds.write('tok', 'abc')).isOk, 'credential write ok');
  _check((await creds.read('tok')).valueOrNull == 'abc', 'credential read ok');
  _check((await creds.delete('tok')).isOk, 'credential delete ok');
  Object? missingServiceErr;
  try {
    child.resolve<int>(const ZfaServiceKey<int>('missing'));
  } on StateError catch (e) {
    missingServiceErr = e;
  }
  _check(missingServiceErr is StateError, 'missing service throws StateError');
  child.dispose();
  scope.dispose();
}

// ---------------------------------------------------------------------------
// 35. REQ-12: Root DI container & bootstrap lifecycle.
// ---------------------------------------------------------------------------

Future<void> _diContainerAndBootstrap() async {
  print('== DI container / bootstrap ==');

  final ownerProvider = ProcessIdempotencyOwnerProvider();
  _check(
    ownerProvider.ownerId.isNotEmpty &&
        ownerProvider.ownerId == ownerProvider.ownerId,
    'ProcessIdempotencyOwnerProvider returns stable ownerId per instance',
  );
  _check(
    ProcessIdempotencyOwnerProvider('fixed-owner').ownerId == 'fixed-owner',
    'ProcessIdempotencyOwnerProvider honors explicit ownerId',
  );

  // Unbootstrapped container throws ZfaMisuseError with actionable fixHint.
  final unbootstrapped = ZfaContainer(
    registry: ZfaTypeRegistry(),
    store: null,
    outboxStorage: InMemoryOutboxStorage(),
    reactionBus: ZfaReactionBus(),
  );
  Object? misuseErr;
  try {
    unbootstrapped.requireStore();
  } on ZfaMisuseError catch (e) {
    misuseErr = e;
  }
  _check(
    misuseErr is ZfaMisuseError && misuseErr.fixHint.isNotEmpty,
    'unbootstrapped requireStore throws ZfaMisuseError with fixHint',
  );

  final bootResult = await ZuraffaBootstrap.run(
    descriptors: <ZorphyEntityDescriptor>[Product.descriptor],
    persistence: ZfaPersistenceDescriptor.inMemory(),
  );
  _check(bootResult.isOk, 'ZuraffaBootstrap.run succeeds');
  final bootstrap = bootResult.valueOrNull!;
  final ZfaStartupReport report = bootstrap.startupReport;
  _check(
    report.recoveredTasks == 0 && report.failedRecoveries.isEmpty,
    'ZfaStartupReport reflects clean startup',
  );
  final container = bootstrap.container;
  _check(container.store != null, 'container exposes booted store');
  container.register<String>('root-service');
  final child = ZfaContainer.child(container);
  child.register<String>('child-service');
  _check(
    container.resolve<String>() == 'root-service' &&
        child.resolve<String>() == 'child-service',
    'child container shadows parent binding',
  );
  await child.dispose();
  await bootstrap.dispose();
  await bootstrap.dispose();
  _check(
    !bootstrap.drainTimedOut,
    'bootstrap dispose drains cleanly and idempotently',
  );
}

// ---------------------------------------------------------------------------
// 36. REQ-13 extras: canonical JSON, principal keys, commits, migrations.
// ---------------------------------------------------------------------------

void _storeExtrasReq13() {
  print('== Store canonical JSON / principal keys / migrations ==');

  final c1 = zfaCanonicalJson(<String, Object?>{'b': 1, 'a': 2});
  final c2 = zfaCanonicalJson(<String, Object?>{'a': 2, 'b': 1});
  _check(c1 == c2, 'zfaCanonicalJson is key-order independent');
  _check(
    zfaCanonicalDigest(<String, Object?>{'b': 1, 'a': 2}) ==
        zfaCanonicalDigest(<String, Object?>{'a': 2, 'b': 1}),
    'zfaCanonicalDigest matches across key orders',
  );

  // Principal key helpers & collision probe.
  final wireA = zfaEncodePrincipalKey(Product.descriptor, 'p1');
  final wireB = zfaEncodePrincipalKey(Product.descriptor, 'p1');
  _check(
    zfaDecodePrincipalKey<Product, String>(
          Product.descriptor,
          wireA,
        ).valueOrNull ==
        'p1',
    'zfaDecodePrincipalKey round-trips encoded key',
  );
  _check(
    zfaDecodePrincipalKey<Product, String>(
      Product.descriptor,
      const <String, Object?>{'@key': <String, Object?>{}},
    ) is BoundaryErr<String>,
    'zfaDecodePrincipalKey rejects empty @key envelope',
  );
  _check(
    zfaSamePrincipalKey(wireA, wireB),
    'zfaSamePrincipalKey matches equal',
  );
  _check(
    zfaPrincipalKeyDigest(Product.descriptor, 'p1') ==
        zfaPrincipalKeyWireDigest(wireA),
    'zfaPrincipalKeyDigest matches zfaPrincipalKeyWireDigest',
  );
  _check(
    zfaPrincipalKeyWireValue('p1') == 'p1' &&
        zfaCanonicalKeyText(<String>['a:b', 'c']) !=
            zfaCanonicalKeyText(<String>['a', 'b:c']),
    'principal key text avoids separator collisions',
  );

  // ZfaStoreCommit & ZfaStoreKeyRef via onCommit.
  final registry = ZfaTypeRegistry()..register(Product.descriptor);
  final store = ZfaStore(registry: registry);
  final commits = <ZfaStoreCommit>[];
  final detach = store.onCommit(commits.add);
  store.upsert(
    Product.descriptor,
    Product.fromTrusted(id: 'k1', name: 'Item', price: 9.0),
  );
  detach();
  final ZfaStoreCommit commit = commits.single;
  final ZfaStoreKeyRef keyRef = commit.keys.single;
  _check(
    keyRef.typeName == 'Product' &&
        keyRef.principalKey == 'k1' &&
        keyRef.kind == ZfaStoreMutationKind.upsert,
    'onCommit delivers ZfaStoreCommit with ZfaStoreKeyRef',
  );

  // ZfaSchemaMigration & ZfaSchemaMigrationPlan.
  final plan = ZfaSchemaMigrationPlan(<ZfaSchemaMigration>[
    ZfaSchemaMigration(
      fromVersion: 1,
      toVersion: 2,
      migrate: (r) => <String, Object?>{...r, 'currency': 'USD'},
    ),
  ]);
  final migrated = plan.migrate(<String, Object?>{'id': 'p1'}, fromVersion: 1);
  _check(
    migrated.valueOrNull?['currency'] == 'USD' &&
        migrated.valueOrNull?['schemaVersion'] == 2,
    'ZfaSchemaMigrationPlan migrates v1 to v2',
  );
  _check(
    plan.migrate(<String, Object?>{'id': 'p1'}, fromVersion: 3).isErr,
    'ZfaSchemaMigrationPlan rejects newer record version',
  );
  Object? badMigrationErr;
  try {
    ZfaSchemaMigrationPlan(<ZfaSchemaMigration>[
      ZfaSchemaMigration(fromVersion: 1, toVersion: 2, migrate: (r) => r),
      ZfaSchemaMigration(fromVersion: 1, toVersion: 2, migrate: (r) => r),
    ]);
  } on ArgumentError catch (e) {
    badMigrationErr = e;
  }
  _check(
    badMigrationErr is ArgumentError,
    'ZfaSchemaMigrationPlan rejects duplicate version steps',
  );
}

// ---------------------------------------------------------------------------
// 37. REQ-14 extras: CachePolicy codecs/when/morphing & ZfaMediaCacheService.
// ---------------------------------------------------------------------------

Future<void> _cachePolicyMorphingAndMediaCache() async {
  print('== CachePolicy morphing / media cache ==');

  final noCache = CachePolicy.noCache();
  final cacheFirst = CachePolicy.cacheFirst(ttl: const Duration(minutes: 2));
  final networkFirst = CachePolicy.networkFirst(
    ttl: const Duration(seconds: 30),
  );
  final swr = CachePolicy.staleWhileRevalidate(
    maxAge: const Duration(minutes: 5),
  );
  for (final policy in <CachePolicy>[noCache, cacheFirst, networkFirst, swr]) {
    final typeName = CachePolicyWireCodecs.table.typeNameOf(policy)!;
    final wire = CachePolicyWireCodecs.table.encodeWire(policy)!;
    _check(
      CachePolicyWireCodecs.table.decodeWire(typeName, wire) == policy,
      'CachePolicy wire round-trip',
    );
    _check(
      CachePolicyWhenE(policy)
          .when<String>(
            noCachePolicy: (_) => 'none',
            cacheFirstPolicy: (_) => 'cf',
            networkFirstPolicy: (_) => 'nf',
            staleWhileRevalidatePolicy: (_) => 'swr',
          )
          .isNotEmpty,
      'CachePolicyWhenE.when',
    );
  }
  final CacheFirstPolicy morphedCf = NoCachePolicyMorphing(
    noCache as NoCachePolicy,
  ).changeToCacheFirstPolicy(ttl: const Duration(seconds: 1));
  _check(morphedCf.ttl == const Duration(seconds: 1), 'NoCachePolicyMorphing');
  final NetworkFirstPolicy morphedNf = CacheFirstPolicyMorphing(
    cacheFirst as CacheFirstPolicy,
  ).changeToNetworkFirstPolicy();
  _check(morphedNf.ttl == cacheFirst.ttl, 'CacheFirstPolicyMorphing');
  final StaleWhileRevalidatePolicy morphedSwr = NetworkFirstPolicyMorphing(
    networkFirst as NetworkFirstPolicy,
  ).changeToStaleWhileRevalidatePolicy(maxAge: const Duration(minutes: 1));
  _check(
    morphedSwr.maxAge == const Duration(minutes: 1),
    'NetworkFirstPolicyMorphing',
  );
  final NoCachePolicy morphedNc = StaleWhileRevalidatePolicyMorphing(
    swr as StaleWhileRevalidatePolicy,
  ).changeToNoCachePolicy();
  _check(morphedNc == noCache, 'StaleWhileRevalidatePolicyMorphing');

  // ZfaMediaCacheService & CachedAsset.
  final clock = ZfaVirtualClock(0);
  final ZfaMediaCacheService mediaCache = _MemoryMediaCacheService(
    maxBytes: 100,
    maxEntries: 2,
    ttl: const Duration(minutes: 1),
    clock: clock,
  );
  final uri = Uri.parse('https://example.invalid/a.png');
  var fetches = 0;
  final miss = await mediaCache.getOrFetch(
    uri,
    contentType: 'image/png',
    fetch: () async {
      fetches++;
      return const Ok<List<int>, AppFailure>(<int>[1, 2, 3, 4]);
    },
  );
  final CachedAsset asset = miss.valueOrNull!;
  _check(!asset.fromCache && asset.byteLength == 4, 'media cache miss fetches');
  final hit = await mediaCache.getOrFetch(
    uri,
    fetch: () async {
      fetches++;
      return const Ok<List<int>, AppFailure>(<int>[9]);
    },
  );
  _check(
    hit.valueOrNull!.fromCache && fetches == 1,
    'media cache hit skips fetch',
  );
  clock.advance(const Duration(minutes: 2));
  _check(
    (await mediaCache.evictExpired()).valueOrNull == 1 &&
        mediaCache.entryCount == 0,
    'media cache evicts expired entries',
  );
  await mediaCache.clear();
}

// ---------------------------------------------------------------------------
// 38. REQ-17 extras: Background scheduler port & checkpoint ledger.
// ---------------------------------------------------------------------------

Future<void> _backgroundScheduler() async {
  print('== Background scheduler ==');

  final scheduler = InMemoryBackgroundScheduler();
  final ZfaBackgroundSchedulerPort port = scheduler;
  final ZfaBackgroundCheckpointLedger ledger = scheduler;
  final ZfaBackgroundSchedulerSubject subject = scheduler;
  final ctx = ZfaContext.root();

  const schedule = ZfaBackgroundSchedule(
    id: 'sync-job',
    taskName: 'sync',
    interval: Duration(minutes: 15),
    requiresNetwork: true,
    backoffPolicy: ZfaBackgroundBackoffPolicy.exponential,
  );
  _check(
    ZfaBackgroundSchedule.fromWire(schedule.toWire()).valueOrNull == schedule,
    'ZfaBackgroundSchedule survives wire round-trip',
  );
  _check(
    (await port.schedulePeriodic(schedule, ctx)).isOk &&
        (await subject.listScheduled(ctx)).valueOrNull!.single == schedule,
    'schedulePeriodic registers schedule',
  );
  _check(
    (await port.schedulePeriodic(
      schedule.copyWith(interval: Duration.zero),
      ctx,
    )).isErr,
    'non-positive periodic interval rejected',
  );
  ledger.saveCheckpoint('sync-job', <String, Object?>{'cursor': 42});
  ledger.recordRunOutcome('sync-job', ZfaBackgroundRunOutcome.failedRetryable);
  _check(
    ledger.attemptCountOf('sync-job') == 1 &&
        ledger.checkpointOf('sync-job')?['cursor'] == 42,
    'failedRetryable preserves checkpoint and increments attempts',
  );
  ledger.recordRunOutcome(
    'sync-job',
    ZfaBackgroundRunOutcome.checkpointedForForeground,
  );
  _check(
    ledger.isParkedForForeground('sync-job') &&
        ledger.attemptCountOf('sync-job') == 1,
    'checkpointedForForeground parks without burning retry budget',
  );
  ledger.recordRunOutcome('sync-job', ZfaBackgroundRunOutcome.completed);
  _check(
    ledger.checkpointOf('sync-job') == null &&
        ledger.attemptCountOf('sync-job') == 0,
    'completed clears checkpoint and attempts',
  );
}

// ---------------------------------------------------------------------------
// 39. REQ-18: Flight recorder, incident bundles & PII redaction.
// ---------------------------------------------------------------------------

ZfaIncidentBundle _flightRecorderAndIncidentBundles() {
  print('== Flight recorder / incident bundles / PII redaction ==');

  _check(
    zfaRedactedMarker == '<redacted>' &&
        zfaDefaultSensitiveKeyFragments.contains('password') &&
        zfaDefaultSensitiveKeyFragments.contains('token'),
    'redaction marker and default sensitive fragments present',
  );
  const redaction = ZfaPiiRedactionPolicy();
  final redacted = redaction.redact(<String, Object?>{
    'password': 'secret',
    'nested': <String, Object?>{
      'authorization': 'Bearer abc.def',
      'list': <Object?>[
        <String, Object?>{'email': 'a@example.com'},
      ],
    },
  });
  redaction.assertRedacted(redacted);
  _check(
    redacted['password'] == zfaRedactedMarker &&
        (redacted['nested']! as Map<String, Object?>)['authorization'] ==
            zfaRedactedMarker,
    'nested sensitive keys are redacted',
  );

  final clock = ZfaVirtualClock(0);
  final archive = InMemoryFlightRecorderArchive();
  final ZfaFlightRecorderArchive asArchive = archive;
  final recorder = ZfaFlightRecorder(
    clock: clock,
    maxEntries: 10,
    maxBytes: 10000,
    redaction: redaction,
    archive: asArchive,
  );
  final ZfaFlightRecord bootRecord = recorder.recordBootMilestone('boot.done');
  _check(bootRecord.kind == ZfaFlightRecordKind.boot, 'boot milestone kind');
  recorder.recordMarketContext(
    const ZfaMarketContext(
      languageTag: 'en',
      countryCode: 'US',
      currencyCode: 'USD',
      timeZoneId: 'UTC',
      isRtl: false,
    ),
  );
  recorder.recordConnectivity(ZfaConnectivityState.wifi);
  recorder.recordStoreRevision('products', 'rev-1');
  recorder.recordTelemetry(
    zfaMetricRecord(
      name: 'req.count',
      timestamp: clock.now,
      traceId: 'trace-1',
      value: 1,
    ),
  );
  recorder.recordIntent(
    LoadPriceIntent(sku: 'SKU-1'),
    traceId: 'trace-1',
    name: 'LoadPriceIntent',
  );
  final terminalFailure = AppFailure.timeout(
    message: 'boom',
    traceId: 'trace-1',
  );
  recorder.recordFailure(terminalFailure, traceId: 'trace-1');

  final ZfaIncidentBundle bundle = recorder.export(
    appVersion: '8.0.0-dev.68',
    bootId: 'boot-1',
    failure: terminalFailure,
  );
  _check(
    bundle.schemaVersion == zfaIncidentBundleSchemaVersion &&
        ZfaIncidentBundleConnectivity(bundle).connectivityState ==
            ZfaConnectivityState.wifi &&
        bundle.records.length == ZfaFlightRecordKind.values.length,
    'incident bundle captures every ZfaFlightRecordKind',
  );
  final traceJson = ZfaIncidentBundleTraceJson(bundle).toTraceJson();
  final decoded = zfaIncidentBundleFromTraceJson(traceJson);
  _check(
    decoded.schemaVersion == zfaIncidentBundleSchemaVersion &&
        decoded.records.length == bundle.records.length,
    'incident bundle trace JSON round-trips cleanly',
  );
  Object? badSchemaErr;
  try {
    final wrong = Map<String, Object?>.of(bundle.toWire())
      ..['schemaVersion'] = 'zfa.trace.v999';
    zfaIncidentBundleFromTraceJson(jsonEncode(wrong));
  } on FormatException catch (e) {
    badSchemaErr = e;
  }
  _check(badSchemaErr is FormatException, 'wrong schema version rejected');
  _check(asArchive.read().length == bundle.records.length, 'archive flushed');
  return bundle;
}

// ---------------------------------------------------------------------------
// 40. REQ-20: Conformance suites, fakes, telemetry sinks & incident replay.
// ---------------------------------------------------------------------------

Future<void> _conformanceAndReplay(ZfaIncidentBundle bundle) async {
  print('== Conformance suites / sinks / incident replay ==');

  // Verify standalone harness runs tearDown even when a test throws.
  var tearDownRan = false;
  final probeRunner = _StandaloneConformanceRunner();
  probeRunner.harness.test('failing probe', () {
    probeRunner.harness.addTearDown?.call(() => tearDownRan = true);
    throw StateError('intentional failure');
  });
  await probeRunner.runAll();
  _check(
    tearDownRan && probeRunner.failures.length == 1,
    'conformance harness invokes tearDown on failing test',
  );

  final runner = _StandaloneConformanceRunner();
  final harness = runner.harness;

  // All 7 conformance suites (6 named in REQ-20 + store adapter suite).
  ZfaBackgroundSchedulerConformanceSuite(
    harness: harness,
    subject: InMemoryBackgroundScheduler(),
  ).run();
  ZfaPlatformConformanceSuite(
    harness: harness,
    subject: _FakePlatformConformanceSubject(),
  ).run();
  runIdempotencyStorageConformanceSuite<InMemoryIdempotencyStorage>(
    harness: harness,
    createBackingStore: () async => InMemoryIdempotencyStorage(),
    openHandle: (store) async => store,
  );
  runJournalStorageConformanceSuite<InMemoryJournalStorage>(
    harness: harness,
    createBackingStore: () async => InMemoryJournalStorage(),
    openHandle: (store) async => store,
  );
  runOutboxStorageConformanceSuite<InMemoryOutboxStorage>(
    harness: harness,
    createBackingStore: () async => InMemoryOutboxStorage(),
    openHandle: (store) async => store,
  );
  runTaskStorageConformanceSuite<InMemoryTaskStorage>(
    harness: harness,
    createBackingStore: () async => InMemoryTaskStorage(),
    openHandle: (store) async => store,
  );
  runStoreAdapterConformanceSuite<Product>(
    harness: harness,
    createAdapter: () => InMemoryZfaStore<Product>(
      store: ZfaStore(
        registry: ZfaTypeRegistry()..register(Product.descriptor),
      ),
      descriptor: Product.descriptor,
    ),
    buildEntity: (seed) => Product.fromTrusted(
      id: 'p-$seed',
      name: 'Product $seed',
      price: seed.toDouble(),
    ),
    buildPatch: (entity) => ProductPatch().withPrice(entity.price + 1),
    // Aligned with buildPatch: filter on the field the patch modifies so the
    // patch stage exercises the patched field, not the untouched id.
    buildFilter: (entity) => ProductFields.price.equals(entity.price),
  );

  await runner.runAll();
  _check(
    runner.failures.isEmpty && runner.passed > 0,
    'all conformance suites pass (${runner.passed} passed, ${runner.failures.join('; ')})',
  );

  // Telemetry sinks: Noop & Recording.
  final ctx = ZfaContext.root();
  const noopSink = NoopTelemetrySink();
  final recSink = RecordingTelemetrySink();
  final sampleRecord = zfaMetricRecord(
    name: 'ex.metric',
    timestamp: ctx.clock.now,
    traceId: ctx.traceId,
    value: 42,
  );
  noopSink.record(sampleRecord);
  recSink.record(sampleRecord);
  _check(
    (await noopSink.flush(context: ctx)).isOk &&
        (await recSink.flush(context: ctx)).isOk &&
        recSink.records.single == sampleRecord,
    'NoopTelemetrySink and RecordingTelemetrySink behave as declared',
  );

  // Incident replay.
  Future<Result<Object?, AppFailure>> replayHandler(
    Object? intent,
    ZfaContext replayCtx,
  ) async => Result<Object?, AppFailure>.err(
    AppFailure.timeout(message: 'boom', traceId: 'trace-1'),
  );
  final ZfaIncidentReplayHandler handler = replayHandler;
  final replay =
      ZfaIncidentReplay(bundle: bundle, bus: ZfaReactionBus(), handler: handler)
        ..registerIntent<LoadPriceIntent>(
          'LoadPriceIntent',
          (wire) => LoadPriceIntent(sku: (wire['sku'] as String?) ?? ''),
        );
  final ZfaIncidentReplayResult replayResult = await replay.replay();
  _check(
    replayResult.reproduced && replayResult.replayedIntents == 1,
    'ZfaIncidentReplay reproduces incident bundle cleanly',
  );
}

// ---------------------------------------------------------------------------
// Tiny check helper.
// ---------------------------------------------------------------------------

void _check(bool condition, String what) {
  if (!condition) {
    throw StateError('example check failed: $what');
  }
}
