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
  ZfaRouteState get currentState;

  /// Every route state the router moves to, as it moves.
  Stream<ZfaRouteState> get stateStream;

  /// Navigates to the named route, replacing the current stack entry's
  /// target (a "go" / deep-link style move).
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
  Future<Result<void, AppFailure>> replaceNamed(
    String name, {
    Map<String, String> pathParameters = const <String, String>{},
    Map<String, String> queryParameters = const <String, String>{},
    required ZfaContext context,
  });

  /// Pops the current stack entry.
  ///
  /// The context is positional here, matching `ZfaModule.start` and the
  /// `ZFA006` context-last convention: there is nothing else to name.
  Future<Result<void, AppFailure>> pop(ZfaContext context);
}
