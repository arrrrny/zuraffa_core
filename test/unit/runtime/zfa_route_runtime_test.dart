import 'package:test/test.dart';
import 'package:zuraffa_core/zuraffa_core.dart';

/// A synchronous guard: the base contract is `FutureOr`, so a guard may decide
/// without an await.
final class _PathGuard extends ZfaRouteGuard {
  const _PathGuard();

  @override
  bool canActivate(ZfaRouteState state) => state.pathParameters['id'] == '42';

  @override
  String? onRejected(ZfaRouteState state) => '/login';
}

/// An asynchronous guard: `Future` returns are valid overrides of the
/// `FutureOr` base, so a generated guard may await.
final class _TokenGuard extends ZfaRouteGuard {
  const _TokenGuard();

  @override
  Future<bool> canActivate(ZfaRouteState state) async =>
      state.queryParameters['token'] == 'secret';

  @override
  Future<String> onRejected(ZfaRouteState state) async => '/denied';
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
}) => ZfaRouteState.fromTrusted(
  location: '/products/42?token=secret',
  path: '/products/:id',
  matchedLocation: '/products/42',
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

  group('ZfaRouteGuard (#189)', () {
    test('a synchronous guard decides without an await', () {
      const guard = _PathGuard();
      expect(guard.canActivate(_state()), isTrue);
      expect(
        guard.canActivate(
          _state(pathParameters: const <String, String>{'id': '1'}),
        ),
        isFalse,
      );
      expect(guard.onRejected(_state()), '/login');
    });

    test('an asynchronous guard overrides the FutureOr contract', () async {
      const guard = _TokenGuard();
      expect(await guard.canActivate(_state()), isTrue);
      expect(
        await guard.canActivate(
          _state(queryParameters: const <String, String>{}),
        ),
        isFalse,
      );
      expect(await guard.onRejected(_state()), '/denied');
    });

    test('guards are consumable polymorphically', () {
      const guards = <ZfaRouteGuard>[_PathGuard(), _TokenGuard()];
      expect(guards, hasLength(2));
    });
  });

  group('ZfaRouteParams (#189)', () {
    test('a generated-shaped params class extends the base', () {
      const params = _ProductDetailRouteParams(id: '42');
      expect(params, isA<ZfaRouteParams>());
      expect(params.id, '42');
    });
  });
}
