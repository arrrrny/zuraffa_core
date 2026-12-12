import 'dart:async';

import 'package:test/test.dart';
import 'package:zuraffa_core/zuraffa_core.dart';

/// A synchronous guard: the base contract is `FutureOr`, so a guard may decide
/// without an await.
final class _PathGuard extends ZfaRouteGuard {
  const _PathGuard();

  @override
  bool canActivate(ZfaRouteState state, ZfaContext context) =>
      state.pathParameters['id'] == '42' && context.traceId.isNotEmpty;

  @override
  String? onRejected(ZfaRouteState state, ZfaContext context) =>
      context.metadata['login'] as String? ?? '/login';
}

/// An asynchronous guard: `Future` returns are valid overrides of the
/// `FutureOr` base, so a generated guard may await.
final class _TokenGuard extends ZfaRouteGuard {
  const _TokenGuard();

  @override
  Future<bool> canActivate(ZfaRouteState state, ZfaContext context) async =>
      state.queryParameters['token'] == 'secret' &&
      context.cancellation.isCancelled == false;

  @override
  Future<String> onRejected(ZfaRouteState state, ZfaContext context) async =>
      '/denied?trace=${context.traceId}';
}

/// A navigation port double: records every wire-safe call the port makes.
final class _RecordingNavigationPort implements ZfaNavigationPort {
  _RecordingNavigationPort(this._state);

  final StreamController<ZfaRouteState> _states =
      StreamController<ZfaRouteState>.broadcast();
  final List<String> calls = <String>[];
  ZfaRouteState _state;

  @override
  ZfaRouteState get currentState => _state;

  @override
  Stream<ZfaRouteState> get stateStream => _states.stream;

  @override
  Future<Result<void, AppFailure>> goNamed(
    String name, {
    Map<String, String> pathParameters = const <String, String>{},
    Map<String, String> queryParameters = const <String, String>{},
    required ZfaContext context,
  }) async {
    calls.add(
      'go:$name:${pathParameters['id']}:${queryParameters['page']}:'
      '${context.traceId.isNotEmpty}',
    );
    return const Ok<void, AppFailure>(null);
  }

  @override
  Future<Result<void, AppFailure>> pushNamed(
    String name, {
    Map<String, String> pathParameters = const <String, String>{},
    Map<String, String> queryParameters = const <String, String>{},
    required ZfaContext context,
  }) async {
    calls.add('push:$name');
    return const Ok<void, AppFailure>(null);
  }

  @override
  Future<Result<void, AppFailure>> replaceNamed(
    String name, {
    Map<String, String> pathParameters = const <String, String>{},
    Map<String, String> queryParameters = const <String, String>{},
    required ZfaContext context,
  }) async {
    calls.add('replace:$name');
    return const Ok<void, AppFailure>(null);
  }

  @override
  Future<Result<void, AppFailure>> pop(ZfaContext context) async {
    calls.add('pop:${context.traceId.isNotEmpty}');
    return const Ok<void, AppFailure>(null);
  }

  Future<void> moveTo(ZfaRouteState state) async {
    _state = state;
    _states.add(state);
  }

  @override
  Future<void> dispose() => _states.close();
}

/// The shape `RoutePlugin` emits: `<View>RouteParams extends ZfaRouteParams`.
final class _ProductDetailRouteParams extends ZfaRouteParams {
  const _ProductDetailRouteParams({required this.id});

  final String id;
}

ZfaRouteState _state({
  Map<String, String> pathParameters = const <String, String>{'id': '42'},
  Map<String, String> queryParameters = const <String, String>{
    'token': 'secret',
  },
  String matchedLocation = '/products/42',
}) => ZfaRouteState.fromTrusted(
  location: '/products/42?token=secret',
  path: '/products/:id',
  matchedLocation: matchedLocation,
  pathParameters: pathParameters,
  queryParameters: queryParameters,
);

void main() {
  group('ZfaRouteState (v8 route runtime, #189)', () {
    test('carries the router boundary fields a guard reads', () {
      final state = _state();
      expect(state.location, '/products/42?token=secret');
      expect(state.path, '/products/:id');
      expect(state.matchedLocation, '/products/42');
      expect(state.pathParameters, <String, String>{'id': '42'});
      expect(state.queryParameters, <String, String>{'token': 'secret'});
    });

    test('is a value: equality, hashCode and copyWith are structural', () {
      final a = _state();
      final b = _state();
      expect(a, equals(b));
      expect(a.hashCode, b.hashCode);

      final moved = a.copyWith(
        matchedLocation: '/products/7',
        pathParameters: <String, String>{'id': '7'},
      );
      expect(moved, isNot(equals(a)));
      expect(moved.matchedLocation, '/products/7');
      expect(moved.pathParameters, <String, String>{'id': '7'});
      expect(moved.location, a.location);
    });

    test('round-trips through its wire codec', () {
      final state = _state();
      final decoded = ZfaRouteState.fromWire(state.toWire());
      expect(decoded.isOk, isTrue);
      expect(decoded.getOrThrow(), equals(state));
    });
  });

  group('ZfaRouteGuard (#189, context propagation #291)', () {
    test('a synchronous guard decides without an await', () {
      const guard = _PathGuard();
      final context = ZfaContext.root(
        metadata: const <String, Object>{'login': '/signin'},
      );
      expect(guard.canActivate(_state(), context), isTrue);
      expect(
        guard.canActivate(
          _state(pathParameters: const <String, String>{'id': '1'}),
          context,
        ),
        isFalse,
      );
      expect(guard.onRejected(_state(), context), '/signin');
      expect(guard.onRejected(_state(), ZfaContext.root()), '/login');
    });

    test('an asynchronous guard overrides the FutureOr contract', () async {
      const guard = _TokenGuard();
      final context = ZfaContext.root();
      expect(await guard.canActivate(_state(), context), isTrue);
      expect(
        await guard.canActivate(
          _state(queryParameters: const <String, String>{}),
          context,
        ),
        isFalse,
      );
      expect(
        await guard.onRejected(_state(), context),
        '/denied?trace=${context.traceId}',
      );
    });

    test('guards are consumable polymorphically', () {
      const guards = <ZfaRouteGuard>[_PathGuard(), _TokenGuard()];
      expect(guards, hasLength(2));
    });
  });

  group('ZfaNavigationPort (#291)', () {
    test('exposes the current state and a stream of state changes', () async {
      final port = _RecordingNavigationPort(_state());
      final seen = <ZfaRouteState>[];
      final subscription = port.stateStream.listen(seen.add);
      final next = _state(matchedLocation: '/products/7');
      await port.moveTo(next);
      await Future<void>.delayed(Duration.zero);
      await subscription.cancel();

      expect(port.currentState, next);
      expect(seen, <ZfaRouteState>[next]);
      await port.dispose();
    });

    test(
      'named navigation carries wire-safe parameters and the context',
      () async {
        final port = _RecordingNavigationPort(_state());
        final context = ZfaContext.root();

        final go = await port.goNamed(
          'productDetail',
          pathParameters: const <String, String>{'id': '42'},
          queryParameters: const <String, String>{'page': '2'},
          context: context,
        );
        final push = await port.pushNamed('cart', context: context);
        final replace = await port.replaceNamed('home', context: context);
        final pop = await port.pop(context);

        expect(go, isA<Ok<void, AppFailure>>());
        expect(push, isA<Ok<void, AppFailure>>());
        expect(replace, isA<Ok<void, AppFailure>>());
        expect(pop, isA<Ok<void, AppFailure>>());
        expect(port.calls, <String>[
          'go:productDetail:42:2:true',
          'push:cart',
          'replace:home',
          'pop:true',
        ]);
        await port.dispose();
      },
    );
  });

  group('ZfaRouteParams (#189)', () {
    test('a generated-shaped params class extends the base', () {
      const params = _ProductDetailRouteParams(id: '42');
      expect(params, isA<ZfaRouteParams>());
      expect(params.id, '42');
    });
  });
}
