import 'dart:async';

import 'zfa_route_state.dart';

/// Behaviour of a route guard (issue #189).
///
/// A guard is behaviour only: it holds closures and returns decisions, so it is
/// hand-written and declares **no** wire codec (AGENTS.md rule 7). Generated
/// `<View>Guard` classes extend it and override the two members below.
///
/// Both members return `FutureOr`, so a guard may decide synchronously
/// (`bool` / `String?`) or asynchronously (`Future<bool>` / `Future<String>`):
/// an override narrowing the return to a `Future` or to the bare value is
/// valid.
abstract class ZfaRouteGuard {
  const ZfaRouteGuard();

  /// Whether the route may be activated for [state].
  FutureOr<bool> canActivate(ZfaRouteState state);

  /// The path to redirect to when [canActivate] returns `false`.
  ///
  /// A `null` result means "reject without redirect".
  FutureOr<String?> onRejected(ZfaRouteState state);
}
