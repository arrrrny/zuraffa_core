import 'dart:async';

import 'package:test/test.dart';
import 'package:zuraffa_core/runtime.dart';

void main() {
  group('ZfaConnectivityState', () {
    test('only a real link is online', () {
      expect(
        {
          for (final state in ZfaConnectivityState.values)
            state: state.isOnline,
        },
        {
          ZfaConnectivityState.offline: false,
          ZfaConnectivityState.wifi: true,
          ZfaConnectivityState.cellular: true,
          ZfaConnectivityState.metered: true,
          ZfaConnectivityState.captivePortal: false,
        },
      );
    });

    test('a captive portal is unusable even though the transport answers', () {
      // The portal intercepts the request, so a drain through it would read a
      // login page as the remote side: it must pause like offline.
      expect(ZfaConnectivityState.captivePortal.isOnline, isFalse);
    });

    test('cellular and metered links are metered, wifi is not', () {
      expect(
        {
          for (final state in ZfaConnectivityState.values)
            state: state.isMetered,
        },
        {
          ZfaConnectivityState.offline: false,
          ZfaConnectivityState.wifi: false,
          ZfaConnectivityState.cellular: true,
          ZfaConnectivityState.metered: true,
          ZfaConnectivityState.captivePortal: false,
        },
      );
    });
  });

  group('ZfaConnectivityService', () {
    test('defaults to an online, unmetered link', () {
      final service = ZfaConnectivityService();
      expect(service.current, ZfaConnectivityState.wifi);
      expect(service.isOnline, isTrue);
      expect(service.isMetered, isFalse);
      expect(service.state.value, ZfaConnectivityState.wifi);
    });

    test('honours the initial state', () {
      final service = ZfaConnectivityService(
        initial: ZfaConnectivityState.offline,
      );
      expect(service.current, ZfaConnectivityState.offline);
      expect(service.isOnline, isFalse);
    });

    test('update writes the observable signal', () {
      final service = ZfaConnectivityService();
      service.update(ZfaConnectivityState.metered);
      expect(service.state.value, ZfaConnectivityState.metered);
      expect(service.current, ZfaConnectivityState.metered);
      expect(service.isMetered, isTrue);
    });

    test('update notifies every listener with the transition, in order', () {
      final service = ZfaConnectivityService();
      final seen = <String>[];
      service.onConnectivityChange((previous, next) {
        seen.add('a:$previous->$next');
      });
      service.onConnectivityChange((previous, next) {
        seen.add('b:$previous->$next');
      });

      service.update(ZfaConnectivityState.offline);

      expect(seen, [
        'a:ZfaConnectivityState.wifi->ZfaConnectivityState.offline',
        'b:ZfaConnectivityState.wifi->ZfaConnectivityState.offline',
      ]);
    });

    test('a repeated report notifies nobody', () {
      final service = ZfaConnectivityService();
      var calls = 0;
      service.onConnectivityChange((_, _) => calls++);

      service.update(ZfaConnectivityState.wifi);

      expect(calls, 0);
    });

    test('the disposer removes exactly its listener, and is idempotent', () {
      final service = ZfaConnectivityService();
      final seen = <String>[];
      final stopFirst = service.onConnectivityChange((_, _) {
        seen.add('first');
      });
      service.onConnectivityChange((_, _) {
        seen.add('second');
      });

      stopFirst();
      stopFirst();
      service.update(ZfaConnectivityState.offline);

      expect(seen, ['second']);
    });

    test(
      'a listener that unsubscribes during dispatch does not disturb it',
      () {
        final service = ZfaConnectivityService();
        final seen = <String>[];
        late void Function() stop;
        stop = service.onConnectivityChange((_, _) {
          seen.add('first');
          stop();
        });
        service.onConnectivityChange((_, _) {
          seen.add('second');
        });

        service.update(ZfaConnectivityState.offline);

        expect(seen, ['first', 'second']);
      },
    );

    test('a throwing listener does not starve the rest of the dispatch', () {
      final service = ZfaConnectivityService();
      final seen = <String>[];
      final zoneErrors = <Object>[];
      service.onConnectivityChange(
        (_, _) => throw StateError('bad subscriber'),
      );
      service.onConnectivityChange((_, _) {
        seen.add('second');
      });

      // The routing sends the throwing listener's error to the current zone's
      // handler instead of swallowing it; capture it here so the test asserts
      // the routing, while still proving the dispatch continued and the state
      // was written (no uncaught error escapes to the runner).
      runZoned(
        () => service.update(ZfaConnectivityState.offline),
        zoneSpecification: ZoneSpecification(
          handleUncaughtError: (self, parent, zone, error, stackTrace) {
            zoneErrors.add(error);
          },
        ),
      );

      expect(zoneErrors, [
        isA<StateError>(),
      ]); // routed to the zone, not swallowed
      expect(seen, ['second']); // the dispatch continued past the thrower
      expect(service.current, ZfaConnectivityState.offline); // state written
    });
  });
}
