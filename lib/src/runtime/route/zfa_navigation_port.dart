import 'dart:async';

import '../context/zfa_context.dart';
import '../failure/app_failure.dart';
import '../failure/result.dart';
import 'zfa_route_state.dart';

/// The navigation capability a feature controller, `zuraffa_ui` render
/// context or interactive SDUI node drives (zuraffa_core#291).
///
/// It is the one standard, mockable navigation seam in the kernel: the host
/// implements it over whatever router it runs (`go_router`, a browser
/// history, a test double) and nothing in this package depends on that
/// router. A consumer navigates by NAME with path/query parameters only.
///
/// ## Wire safety (Oracle Guardrail 2, HARD)
///
/// There is deliberately no `Object? extra` parameter anywhere on this port.
/// Every input is JSON-serializable — a [String] name and
/// `Map<String, String>` path/query parameters — so an SDUI action decoded
/// from the wire can drive navigation without carrying an untyped payload
/// the boundary codec cannot encode. A destination that needs richer input
/// reads it from the store after the route resolves, keyed by the parameters.
///
/// Every call answers a typed [Result]: a navigation the host refuses is an
/// [Err] carrying an [AppFailure], never a thrown router exception
/// (AGENTS.md rule 4). The [ZfaContext] is the caller's, so the host can
/// enforce cancellation, deadline and budget before it moves the router.
abstract interface class ZfaNavigationPort {
  /// The route state the router is on now.
  ///
  /// For a multi-window host this is the focused window's state; [windowStates]
  /// is every window's.
  ZfaRouteState get currentState;

  /// Every open window's route state, in host order (zuraffa_core#346).
  ///
  /// A single-window host answers the one [currentState]; a desktop host
  /// answers one entry per window, each carrying its own [ZfaRouteState.windowId]
  /// / [ZfaRouteState.tabId] / [ZfaRouteState.profileId] scoping.
  List<ZfaRouteState> get windowStates;

  /// Every route state the router moves to, as it moves.
  ///
  /// A BROADCAST stream: the router has more than one observer in practice (a
  /// render context, a feature controller, a test), and a single-subscription
  /// stream would throw `Bad state: Stream has already been listened to` for
  /// the second one. Implementations must expose a broadcast stream, and may
  /// replay or omit states only as documented by the host.
  Stream<ZfaRouteState> get stateStream;

  /// Navigates to the named route as a fresh location.
  ///
  /// This is `go_router`'s `go`, not its `replace`: the stack is rebuilt from
  /// the named location (a deep link), so it is the entry point for a route the
  /// host did not reach by pushing. Use [replaceNamed] to swap only the current
  /// entry and keep the rest of the stack.
  Future<Result<void, AppFailure>> goNamed(
    String name, {
    Map<String, String> pathParameters = const <String, String>{},
    Map<String, String> queryParameters = const <String, String>{},
    required ZfaContext context,
  });

  /// Pushes the named route onto the stack.
  Future<Result<void, AppFailure>> pushNamed(
    String name, {
    Map<String, String> pathParameters = const <String, String>{},
    Map<String, String> queryParameters = const <String, String>{},
    required ZfaContext context,
  });

  /// Replaces the current stack entry with the named route.
  ///
  /// This is `go_router`'s `replace` (or `pushReplacement`): unlike [goNamed]
  /// it does not rebuild the stack, it keeps everything below the top entry and
  /// swaps only that one.
  Future<Result<void, AppFailure>> replaceNamed(
    String name, {
    Map<String, String> pathParameters = const <String, String>{},
    Map<String, String> queryParameters = const <String, String>{},
    required ZfaContext context,
  });

  /// Navigates [name] inside one window/tab/profile scope (zuraffa_core#346).
  ///
  /// It is [goNamed] with an explicit target: the host routes the location into
  /// [windowId] (opening it when it is not open), the [tabId] within it, and the
  /// [profileId] whose session the window shows. The defaults name the focused
  /// single-window target, so a host that ignores scoping behaves like
  /// [goNamed]. Parameters stay wire-safe strings, exactly as on [goNamed].
  Future<Result<void, AppFailure>> goNamedScoped(
    String name, {
    String windowId = 'main',
    String? tabId,
    String? profileId,
    Map<String, String> pathParameters = const <String, String>{},
    Map<String, String> queryParameters = const <String, String>{},
    required ZfaContext context,
  });

  /// Handles an OS deep link / open-URL, cold start included
  /// (zuraffa_core#346).
  ///
  /// This is the ingress a platform hands a URL to before any in-app route
  /// exists: the host resolves [uri] to a named location (or an unknown-route
  /// failure), opens or focuses the window/tab/profile it names, and publishes
  /// the resulting [ZfaRouteState] with [ZfaRouteState.ingress] `deepLink` and
  /// its [ZfaRouteState.sourceUri]. A refused or unresolvable link is an [Err]
  /// carrying the typed [AppFailure], never a thrown platform exception.
  Future<Result<void, AppFailure>> openDeepLink(
    Uri uri, {
    required ZfaContext context,
  });

  /// Pops the current stack entry.
  ///
  /// The context is positional here, matching `ZfaModule.start` and the
  /// `ZFA006` context-last convention: there is nothing else to name.
  Future<Result<void, AppFailure>> pop(ZfaContext context);

  /// Releases the router subscription and any stream controller this port owns.
  ///
  /// It is idempotent, and a host calls it once when it tears the navigation
  /// layer down: without it the subscription to the router outlives the widget
  /// or isolate that created it. After it the port answers an [Err] from its
  /// navigation calls rather than throwing.
  ///
  /// The [Future] return is the pinned contract (zuraffa_core#470), not an
  /// accident: teardown awaits real async host work (a stream controller's
  /// [StreamController.close], a browser history flush, an OS window close), so
  /// a caller that can await does, and the port is fully released only when
  /// the returned future completes.
  ///
  /// This is a valid counterpart to `ChangeNotifier.dispose()`, which returns
  /// `void`: `Future<void>` is assignable to `void`, so
  /// `Future<void> dispose()` is a legal override and a `ChangeNotifier`
  /// subclass can implement both. Such a subclass must still call
  /// `super.dispose()` SYNCHRONOUSLY before it awaits anything: Flutter's
  /// notifier invariants (no listeners, no further notifications) hold from
  /// the moment that call returns, and awaiting stream closure first would
  /// leave the notifier alive mid-teardown.
  ///
  /// ```dart
  /// @override
  /// Future<void> dispose() async {
  ///   super.dispose(); // first, synchronously
  ///   await _states.close();
  /// }
  /// ```
  ///
  /// A synchronous caller that cannot await (`State.dispose`, for example)
  /// fires and forgets: `unawaited(port.dispose())`.
  Future<void> dispose();
}
