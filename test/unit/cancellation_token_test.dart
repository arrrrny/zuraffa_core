import 'dart:async';

import 'package:test/test.dart';
import 'package:zuraffa_core/zuraffa_core.dart';

void main() {
  group('CancellationToken', () {
    test('a fresh root token is not cancelled', () {
      final token = CancellationToken();
      expect(token.isCancelled, isFalse);
      expect(token.reason, isNull);
      expect(token.throwIfCancelled, returnsNormally);
    });

    test('cancel marks the token cancelled and records the reason', () {
      final token = CancellationToken();
      token.cancel('stop');
      expect(token.isCancelled, isTrue);
      expect(token.reason, 'stop');
    });

    test('cancel is idempotent — the first reason wins', () {
      final token = CancellationToken();
      token.cancel('first');
      token.cancel('second');
      expect(token.reason, 'first');
    });

    test('throwIfCancelled throws a typed cancelled AppFailure', () {
      final token = CancellationToken()..cancel('bye');
      expect(
        token.throwIfCancelled,
        throwsA(
          isA<AppFailure>().having(
            (f) => f.message,
            'message',
            contains('bye'),
          ),
        ),
      );
    });

    test('cancellation propagates to children', () {
      final root = CancellationToken();
      final child = root.newChild();
      final grandchild = child.newChild();
      expect(child.isCancelled, isFalse);
      root.cancel('root-reason');
      expect(child.isCancelled, isTrue);
      expect(grandchild.isCancelled, isTrue);
      expect(grandchild.reason, 'root-reason');
    });

    test('a child of an already-cancelled parent is born cancelled', () {
      final root = CancellationToken()..cancel('early');
      final child = CancellationToken.childOf(root);
      expect(child.isCancelled, isTrue);
      expect(child.reason, 'early');
    });

    test('a directly cancelled child does not propagate up to the parent', () {
      final root = CancellationToken();
      final child = root.newChild();
      child.cancel('child-only');
      expect(child.isCancelled, isTrue);
      expect(root.isCancelled, isFalse);
    });

    test('onCancel completes when the token is cancelled', () async {
      final token = CancellationToken();
      final fired = token.onCancel;
      token.cancel();
      await fired;
    });

    test(
      'onCancel on an already-cancelled token completes immediately',
      () async {
        final token = CancellationToken()..cancel();
        await token.onCancel;
      },
    );
  });
}
