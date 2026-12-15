import 'dart:convert';

import 'package:test/test.dart';
import 'package:zuraffa_core/zuraffa_core.dart';

/// Contract for Layer 1's only architectural decorator (issue #74).
///
/// `@ZfaRoute` is emitted by `RoutePlugin` as
/// `ZfaRoute(path: path, name: name, middleware: [...])`, so the annotation must
/// accept exactly that call shape in a const context. Anything narrower makes
/// every generated route definition uncompilable, which is the defect
/// `arrrrny/zuraffa_codegen`'s route compiles-clean gate now catches.
void main() {
  group('ZfaRoute', () {
    test(
      'declares path, name and middleware as a const-constructible value',
      () {
        const route = ZfaRoute(path: '/products/:id');
        expect(route.path, '/products/:id');
        expect(route.name, isNull);
        expect(route.middleware, isEmpty);

        // The shape `RoutePlugin.routeDefinition` emits.
        const emitted = ZfaRoute(
          path: '/products/:id',
          name: 'productDetailView',
          middleware: <Type>[ZfaRoute],
        );
        expect(emitted.path, '/products/:id');
        expect(emitted.name, 'productDetailView');
        expect(emitted.middleware, <Type>[ZfaRoute]);
      },
    );

    test('is immutable and carries no runtime state beyond its arguments', () {
      // An annotation is a compile-time constant: a const instance must be
      // canonicalized, so two identical const declarations are the same object.
      const a = ZfaRoute(path: '/orders');
      const b = ZfaRoute(path: '/orders');
      expect(identical(a, b), isTrue);

      expect(const ZfaRoute(path: '/x').runtimeType, equals(ZfaRoute));
    });

    test(
      'middleware default is a shared const empty list, not a fresh one',
      () {
        const withoutMiddleware = ZfaRoute(path: '/a');
        const explicitEmpty = ZfaRoute(path: '/b', middleware: <Type>[]);
        expect(withoutMiddleware.middleware, isEmpty);
        expect(explicitEmpty.middleware, isEmpty);
        expect(withoutMiddleware.middleware, same(explicitEmpty.middleware));
      },
    );

    test('the wire codec round-trips only an empty middleware list', () {
      // Documented limitation of the generated codec: `middleware` is a
      // `List<Type>`, and a `Type` has no JSON representation. `toWire` emits
      // the raw `Type` objects, so encoding a route with guards throws...
      const guarded = ZfaRoute(path: '/x', middleware: <Type>[ZfaRoute]);
      expect(
        () => jsonEncode(guarded.toJson()),
        throwsA(isA<JsonUnsupportedObjectError>()),
      );

      // ...and `fromWire` requires each element to already be a `Type`, which
      // a JSON decode can never produce (it yields strings), so the decode
      // reports boundary violations instead of a route.
      final fromJson = ZfaRoute.fromWire(<String, Object?>{
        'path': '/x',
        'middleware': <Object?>['ZfaRoute'],
      });
      expect(fromJson.isOk, isFalse);

      // The one shape that survives both sides is the empty list.
      const bare = ZfaRoute(path: '/orders');
      final roundTrip = ZfaRoute.fromWire(bare.toWire());
      expect(roundTrip.isOk, isTrue);
      expect(roundTrip.getOrThrow().middleware, isEmpty);
    });
  });
}
