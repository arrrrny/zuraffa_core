import 'dart:async';

import '../context/zfa_context.dart';
import 'zfa_route_state.dart';

/// Behaviour of a route guard (issue #189, context propagation #291).
///
/// A guard is behaviour only: it holds closures and returns decisions, so it is
/// hand-written and declares **no** wire codec (AGENTS.md rule 7). Generated
/// `<View>Guard` classes extend it and override the two members below.
///
/// Both members receive the caller's [ZfaContext] alongside the route [state]:
/// a guard is an async boundary like any other, so it can read the trace
/// identity, enforce cancellation/deadline/budget through
/// [ZfaContext.throwIfCancelled], and record its decision against the same
/// request that asked for the navigation.
///
/// Adding [context] is a BREAKING change to this public contract: every
/// external implementer (and every generated `<View>Guard` overriding these
/// members) must add the parameter. It ships on the `8.0.0-dev` line; the
/// release notes carry the migration line.
///
/// Both members return `FutureOr`, so a guard may decide synchronously
/// (`bool` / `String?`) or asynchronously (`Future<bool>` / `Future<String>`):
/// an override narrowing the return to a `Future` or to the bare value is
/// valid.
abstract class ZfaRouteGuard {
  const ZfaRouteGuard();

  /// Whether the route may be activated for [state] under [context].
  FutureOr<bool> canActivate(ZfaRouteState state, ZfaContext context);

  /// The path to redirect to when [canActivate] returns `false`.
  ///
  /// A `null` result means "reject without redirect".
  FutureOr<String?> onRejected(ZfaRouteState state, ZfaContext context);
}
