/// Base class for generated typed route parameter objects (issue #189).
///
/// `RoutePlugin` emits one `<View>RouteParams extends ZfaRouteParams` per
/// routable view, carrying the typed path/query fields it parsed from a
/// `ZfaRouteState`. The base is behaviour only (AGENTS.md rule 7): it declares
/// no wire codec, because the generated subclass owns its own fields and
/// decoding.
abstract class ZfaRouteParams {
  const ZfaRouteParams();
}
