import 'package:zorphy_annotation/zorphy_annotation.dart';

part 'zfa_route_state.zorphy.dart';

/// How the router arrived at a [ZfaRouteState] (zuraffa_core#346).
///
/// [navigation] is an in-app move, [deepLink] an OS open-URL (cold start
/// included), and [restore] a state replayed from a saved session.
enum ZfaRouteIngress { navigation, deepLink, restore }

/// The router boundary value a [ZfaRouteGuard] receives (issue #189).
///
/// The v8 route surface named this type but defined it nowhere: the pre-v8
/// `zuraffa` package carried a hand-typed `ZuraffaRouteState`, and the cutover
/// replaced it with a generated facade while `RoutePlugin` kept emitting
/// references to it. It is a router boundary value, so it is a Zorphy value
/// archetype (AGENTS.md rule 7): equality, `copyWith`, lenses and the wire codec
/// are generated from the fields below, never hand-written.
///
/// The field set is exactly what a guard reads from a `GoRouterState` (the
/// pre-v8 adapter mirrored the same routing fields): the current [location], the
/// route template [path], the resolved [matchedLocation], and the matched
/// [pathParameters] and [queryParameters]. `GoRouterState.extra` is deliberately
/// absent: it is an untyped `Object?`, and a boundary value's wire codec accepts
/// any value for such a field, so the generated wire contract has no corrupt
/// value it could pin it with. A guard that needs opaque payloads can read them
/// from a typed subclass or a later, wire-safe field.
@ZorphyValue()
@immutable
class $ZfaRouteState {
  /// The current route location, e.g. `'/products/42?page=2'`.
  final String location;

  /// The route template pattern, e.g. `'/products/:id'`.
  final String path;

  /// The matched URI location, e.g. `'/products/42'`.
  final String matchedLocation;

  /// Path parameters matched by the route pattern.
  final Map<String, String> pathParameters;

  /// Query parameters from the URI.
  final Map<String, String> queryParameters;

  /// The window this state belongs to (zuraffa_core#346).
  ///
  /// A desktop host runs more than one window over one router; `main` is the
  /// window a single-window host reports, so the scoping fields stay
  /// backward-compatible with the flat stack they extend.
  final String windowId;

  /// The tab within [windowId], when the host has tabs.
  final String? tabId;

  /// The profile the window is showing, when the host has profiles.
  final String? profileId;

  /// How the router arrived here.
  final ZfaRouteIngress ingress;

  /// The OS URL that produced this state on a [ZfaRouteIngress.deepLink].
  ///
  /// Kept as the raw URI string so it stays wire-safe; `null` for an in-app
  /// navigation or a restore.
  final String? sourceUri;

  const $ZfaRouteState({
    required this.location,
    required this.path,
    required this.matchedLocation,
    this.pathParameters = const <String, String>{},
    this.queryParameters = const <String, String>{},
    this.windowId = 'main',
    this.tabId,
    this.profileId,
    this.ingress = ZfaRouteIngress.navigation,
    this.sourceUri,
  });
}
