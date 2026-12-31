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

    test('addCancelListener fires once when the token is cancelled', () {
      final token = CancellationToken();
      var fired = 0;
      token.addCancelListener(() => fired++);
      expect(fired, 0);
      token.cancel();
      expect(fired, 1);
      token.cancel();
      expect(fired, 1);
    });

    test('detaching a listener prevents it from firing', () {
      final token = CancellationToken();
      var fired = 0;
      final detach = token.addCancelListener(() => fired++);
      detach();
      token.cancel();
      expect(fired, 0);
    });

    test('detaching the same listener twice is idempotent', () {
      final token = CancellationToken();
      var fired = 0;
      final detach = token.addCancelListener(() => fired++);
      detach();
      detach(); // a second detach is a safe no-op, not a throw or a re-remove
      expect(token.cancelListenerCount, 0);
      token.cancel();
      expect(fired, 0);
    });

    test('detaching after cancel is a no-op and never re-fires', () {
      final token = CancellationToken();
      var fired = 0;
      final detach = token.addCancelListener(() => fired++);
      token.cancel();
      expect(fired, 1);
      detach(); // detaching after the listener ran is a no-op
      detach(); // still idempotent
      expect(fired, 1);
      expect(token.cancelListenerCount, 0);
    });

    test('cancelListenerCount tracks registration and detach', () {
      final token = CancellationToken();
      final first = token.addCancelListener(() {});
      final second = token.addCancelListener(() {});
      expect(token.cancelListenerCount, 2);
      first();
      expect(token.cancelListenerCount, 1);
      second();
      expect(token.cancelListenerCount, 0);
    });

    test(
      'addCancelListener on an already-cancelled token runs immediately',
      () {
        final token = CancellationToken()..cancel();
        var fired = 0;
        final detach = token.addCancelListener(() => fired++);
        expect(fired, 1);
        expect(token.cancelListenerCount, 0);
        expect(detach, returnsNormally);
      },
    );

    test('a listener on a child fires when an ancestor is cancelled', () {
      final root = CancellationToken();
      final child = root.newChild();
      var fired = 0;
      child.addCancelListener(() => fired++);
      root.cancel('root');
      expect(fired, 1);
    });

    test('a listener may detach itself while cancellation notifies it', () {
      final token = CancellationToken();
      late void Function() detach;
      var fired = 0;
      detach = token.addCancelListener(() {
        fired++;
        detach();
      });
      expect(token.cancel, returnsNormally);
      expect(fired, 1);
      expect(token.cancelListenerCount, 0);
    });

    test('a listener added during cancellation runs immediately', () {
      final token = CancellationToken();
      var late = 0;
      token.addCancelListener(() {
        token.addCancelListener(() => late++);
      });
      token.cancel();
      expect(late, 1);
    });
  });

  test('onCancel reads share one future and complete on cancel', () async {
    final token = CancellationToken();
    final first = token.onCancel;
    final second = token.onCancel;
    // One completer per token, not one per read: a hot path must not
    // allocate a future that is never released until cancellation.
    expect(identical(first, second), isTrue);
    token.cancel();
    await first.timeout(const Duration(seconds: 5));
  });

  test('a throwing listener does not stop other listeners or descendants', () {
    final root = CancellationToken();
    final child = root.newChild();
    var ran = 0;
    final errors = <Object>[];
    runZonedGuarded(() {
      root.addCancelListener(() => throw StateError('boom'));
      root.addCancelListener(() => ran++);
      root.cancel();
    }, (error, _) => errors.add(error));
    expect(ran, 1);
    expect(child.isCancelled, isTrue);
    expect(errors.single, isA<StateError>());
  });

  test(
    'childOf propagates parent cancellation and the reason (issue #624)',
    () {
      final parent = CancellationToken();
      final child = CancellationToken.childOf(parent);
      final grandchild = CancellationToken.childOf(child);
      expect(child.isCancelled, isFalse);
      parent.cancel('propagated');
      expect(child.isCancelled, isTrue);
      expect(child.reason, 'propagated');
      expect(grandchild.isCancelled, isTrue);
      expect(grandchild.reason, 'propagated');
    },
  );

  test('newChild fires its listeners and cancels exactly once per parent cancellation', () {
    final parent = CancellationToken();
    final child = parent.newChild();
    var fired = 0;
    child.addCancelListener(() => fired++);
    parent.cancel('once');
    expect(fired, 1);
    parent.cancel('again');
    expect(fired, 1);
    expect(child.isCancelled, isTrue);
    expect(parent.isCancelled, isTrue);
  });

  test('a directly cancelled child does not propagate up to the parent (negative control)', () {
    final parent = CancellationToken();
    final child = CancellationToken.childOf(parent);
    child.cancel('local');
    expect(child.isCancelled, isTrue);
    expect(child.reason, 'local');
    expect(parent.isCancelled, isFalse);
  });

  test('detach stops downward propagation and is a safe no-op when repeated or on a root', () {
    final parent = CancellationToken();
    final child = CancellationToken.childOf(parent);
    child.detach();
    child.detach(); // idempotent
    final root = CancellationToken();
    root.detach(); // safe on a root token (no parent)
    parent.cancel('after-detach');
    expect(child.isCancelled, isFalse);
    expect(root.isCancelled, isFalse);
  });

  test('detach after cancellation is a safe no-op', () {
    final parent = CancellationToken();
    final child = CancellationToken.childOf(parent);
    parent.cancel('first');
    expect(child.isCancelled, isTrue);
    child.detach(); // no-op after cancellation
    child.detach(); // still idempotent
    expect(child.isCancelled, isTrue);
    expect(parent.isCancelled, isTrue);
  });

  test('a double detach cannot steal a second duplicate registration', () {
    // The detach is idempotent per registration: calling it twice must not
    // remove a duplicate registration of the same listener that belongs to
    // someone else (issue #685). With a remove-by-identity detach, the
    // second call steals the duplicate.
    final token = CancellationToken();
    var fired = 0;
    void listener() => fired++;
    final detach = token.addCancelListener(listener);
    token.addCancelListener(
      listener,
    ); // duplicate registration of the same closure
    expect(token.cancelListenerCount, 2);

    detach(); // detaches its own registration only
    expect(token.cancelListenerCount, 1, reason: 'the duplicate survives');

    detach(); // a second detach of the same closure is a no-op
    expect(token.cancelListenerCount, 1);

    token.cancel();
    expect(fired, 1, reason: 'the surviving registration fires exactly once');
  });
}
