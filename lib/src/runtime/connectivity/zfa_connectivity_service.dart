/// Connectivity awareness for the runtime kernel (zuraffa_core#348).
///
/// A host reports the current link quality through [ZfaConnectivityService],
/// and the kernel's background drivers (the durable `ZfaSyncWorker` and
/// `ZfaTaskRunner`) read it to pause work on a dead or captive link and to
/// flush the moment the link returns.
library;

import 'dart:async';

import '../signals/zfa_signals.dart';

/// The link states a host can report (zuraffa_core#348).
///
/// The set is deliberately coarse: it is what a background driver needs to
/// decide whether to run at all ([isOnline]) and whether heavy work should be
/// throttled ([isMetered]), not a platform-specific radio detail.
enum ZfaConnectivityState {
  /// No usable link: the device is offline.
  offline,

  /// An unmetered wireless link.
  wifi,

  /// A mobile link, usually metered.
  cellular,

  /// A link the host marked as metered (a capped hotspot, a tether).
  metered,

  /// A link that answers the transport but intercepts traffic until the user
  /// authenticates (a hotel or airport portal).
  ///
  /// Treated as [isOnline] `false`: a background drain issued through it would
  /// receive a portal page, not the remote side, so the useful behaviour is to
  /// pause exactly as when offline and flush once the portal is cleared.
  captivePortal;

  /// Whether background work may talk to the remote side on this link.
  bool get isOnline => switch (this) {
    ZfaConnectivityState.offline => false,
    ZfaConnectivityState.captivePortal => false,
    ZfaConnectivityState.wifi => true,
    ZfaConnectivityState.cellular => true,
    ZfaConnectivityState.metered => true,
  };

  /// Whether this link is metered, so heavy media and sync work should be
  /// throttled.
  bool get isMetered => switch (this) {
    ZfaConnectivityState.offline => false,
    ZfaConnectivityState.captivePortal => false,
    ZfaConnectivityState.wifi => false,
    ZfaConnectivityState.cellular => true,
    ZfaConnectivityState.metered => true,
  };
}

/// An observable report of the device's link state (zuraffa_core#348).
///
/// [state] is a [ZfaSignal], so a Flutter builder or a computed can watch it;
/// [update] is the write path that also notifies the imperative
/// [onConnectivityChange] listeners the kernel's drivers register. The two
/// exist together because a signal only notifies while a node is reading it,
/// whereas a driver needs a callback at the instant the link returns.
///
/// The service owns its signal ([this] is the signal's owner), so the whole
/// reactive island is collected with the service.
final class ZfaConnectivityService {
  /// Creates a service reporting [initial] (an unmetered wifi link by default).
  ZfaConnectivityService({
    ZfaConnectivityState initial = ZfaConnectivityState.wifi,
  }) {
    _state = ZfaSignal<ZfaConnectivityState>(this, initial);
  }

  late final ZfaSignal<ZfaConnectivityState> _state;

  final List<
    void Function(ZfaConnectivityState previous, ZfaConnectivityState next)
  >
  _listeners =
      <
        void Function(ZfaConnectivityState previous, ZfaConnectivityState next)
      >[];

  /// The observable link state.
  ZfaSignal<ZfaConnectivityState> get state => _state;

  /// The link state right now.
  ZfaConnectivityState get current => _state.value;

  /// Whether the current link can reach the remote side.
  bool get isOnline => current.isOnline;

  /// Whether the current link is metered, so heavy work should be throttled.
  bool get isMetered => current.isMetered;

  /// Reports [next] as the link state.
  ///
  /// Every listener registered through [onConnectivityChange] is called with
  /// the transition (`previous`, `next`) after the signal is written. A report
  /// equal to the current state changes nothing and notifies nobody: hosts
  /// re-report the same state on every platform event, and a spurious
  /// "reconnected" callback would flush a driver that never paused.
  ///
  /// Listeners are notified from a copy of the registry, so a listener that
  /// unsubscribes (or subscribes) while being called cannot disturb this
  /// dispatch. A listener that throws is routed to
  /// `Zone.current.handleUncaughtError`: the error is reported to the current
  /// zone's handler instead of being silently swallowed, and the remaining
  /// listeners still see the transition, so one bad subscriber cannot starve
  /// the rest of the dispatch.
  void update(ZfaConnectivityState next) {
    final previous = _state.value;
    _state.value = next;
    if (previous == next) return;
    for (final listener
        in List<void Function(ZfaConnectivityState, ZfaConnectivityState)>.of(
          _listeners,
        )) {
      try {
        listener(previous, next);
      } on Object catch (error, stack) {
        // Routed to the zone, not swallowed: the error is reported to the
        // current zone's handler while the dispatch continues, so one bad
        // subscriber cannot starve the rest.
        Zone.current.handleUncaughtError(error, stack);
      }
    }
  }

  /// Registers [listener] for every link transition, and returns the function
  /// that removes it.
  ///
  /// The returned disposer is idempotent: removing a listener that is already
  /// gone leaves the registry unchanged.
  void Function() onConnectivityChange(
    void Function(ZfaConnectivityState previous, ZfaConnectivityState next)
    listener,
  ) {
    _listeners.add(listener);
    return () => _listeners.remove(listener);
  }
}
