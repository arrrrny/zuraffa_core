import 'package:test/test.dart';
import 'package:zuraffa_core/testing.dart';
import 'package:zuraffa_core/zuraffa_core.dart';

/// zuraffa_core#346 — principal identity carried by `ZfaContext`.
void main() {
  const user = ZfaPrincipal(
    id: 'user-42',
    kind: ZfaPrincipalKind.authenticated,
    scopes: <String>['orders:read', 'orders:write'],
  );

  group('ZfaPrincipal', () {
    test('the default is anonymous with no id and no scopes', () {
      const principal = ZfaPrincipal();
      expect(principal.id, '');
      expect(principal.kind, ZfaPrincipalKind.anonymous);
      expect(principal.scopes, isEmpty);
    });

    test('is a value: equality and hashCode are structural', () {
      const clone = ZfaPrincipal(
        id: 'user-42',
        kind: ZfaPrincipalKind.authenticated,
        scopes: <String>['orders:read', 'orders:write'],
      );
      expect(user, clone);
      expect(user.hashCode, clone.hashCode);
      expect(user, isNot(const ZfaPrincipal()));
    });

    test('round-trips through its wire codec', () {
      final decoded = ZfaPrincipal.fromWire(user.toWire());
      expect(decoded.isOk, isTrue);
      expect(decoded.getOrThrow(), user);
    });
  });

  group('ZfaContext principal', () {
    test('root defaults to anonymous and accepts an explicit principal', () {
      expect(ZfaContext.root().principal, const ZfaPrincipal());
      final context = ZfaContext.root(principal: user);
      expect(context.principal, user);
    });

    test('a child inherits its parent principal unless it overrides it', () {
      final parent = ZfaContext.root(principal: user);
      expect(parent.child().principal, user);

      const service = ZfaPrincipal(
        id: 'worker-1',
        kind: ZfaPrincipalKind.service,
      );
      final scoped = parent.child(principal: service);
      expect(scoped.principal, service);
      expect(
        parent.principal,
        user,
        reason: 'a child scope never mutates its parent',
      );
    });

    test('withoutCancellation keeps the principal', () {
      final context = ZfaContext.root(principal: user);
      expect(context.withoutCancellation().principal, user);
    });

    test('equality and hashCode include the principal', () {
      final clock = ZfaVirtualClock(3);
      final ids = _FixedIds();
      final cancellation = CancellationToken();
      ZfaContext build(ZfaPrincipal principal) => ZfaContext(
        traceId: 'trace',
        spanId: 'span',
        deadline: null,
        cancellation: cancellation,
        budget: const CostBudget.unlimited(),
        clock: clock,
        ids: ids,
        principal: principal,
      );
      final anonymous = build(const ZfaPrincipal());
      final identified = build(user);
      expect(anonymous, isNot(equals(identified)));
      expect(anonymous.hashCode, isNot(equals(identified.hashCode)));
      final rebuilt = build(user);
      expect(identified, equals(rebuilt));
      expect(identified.hashCode, rebuilt.hashCode);
    });
  });
}

/// A deterministic id source, so two roots built in one test share identity
/// dimensions and differ only by the principal.
final class _FixedIds implements RandomIdService {
  int _next = 0;

  @override
  String nextId() => 'id-${_next++}';
}
