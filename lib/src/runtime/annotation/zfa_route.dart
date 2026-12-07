import 'package:meta/meta.dart';

/// Layer 1's architectural decorator for a routable destination (issue #74).
///
/// The three-layer ruling (`arrrrny/zuraffa#2259`) splits annotation ownership:
/// Layer 0 (`zorphy_annotation`) owns the data/serialization/sealed-type
/// decorators (`@ZorphyEntity`, `@ZorphyValue`, `@ZorphyState`,
/// `@ZorphyIntent`, `@ZorphyUnion`), and Layer 1 (this kernel) owns the
/// architectural/behavioral decorators. [ZfaRoute] is the first of those to
/// ship, and it ships **only** because a consuming emitter now reads it: the
/// `RoutePlugin`'s first compiling op in `zuraffa_codegen` (L2-005) emits one
/// file that `dart analyze --fatal-infos` accepts from a class annotated with
/// this decorator. An annotation with no consumer is the defect this issue
/// documents — a contract surface no test can falsify — so `@ZfaReaction`,
/// `@ZfaCapability`, `@ZfaMiddleware` and `@ZfaDda` deliberately do NOT ship
/// here; each lands only in the wave whose emitter consumes it.
///
/// Entity identity is Layer 0's job, so there is intentionally no `@ZfaEntity`:
/// a duplicate entity decorator across layers is forbidden by the ruling.
///
/// A decorator **cannot** be a `@ZorphyValue`: a Dart annotation must be a
/// const-constructible invocation, and every zorphy-generated concrete class
/// ships a non-const constructor because it normalizes its collection fields.
/// The const-ness is why this class is hand-written and why the field set here
/// is only what the emitter actually passes — `path`, `name` and `middleware`.
///
/// The type is `final` and `@immutable` (AGENTS.md rule 3): an annotation is a
/// compile-time constant (`const ZfaRoute(...)`) whose fields are all final, so
/// its value is fully determined by the arguments below.
@immutable
final class ZfaRoute {
  /// The stable route path this destination is mounted at (e.g. `'/products'`).
  ///
  /// The consuming `RoutePlugin` reads this to build the typed `GoRouter` route
  /// table; it is the one field the emitter cannot infer from the annotated
  /// class alone.
  final String path;

  /// The route's stable name (e.g. `'productDetailView'`).
  ///
  /// `RoutePlugin` derives it from the annotated class name and passes it to
  /// `GoRouter`'s `name:` so navigation is by name rather than by interpolated
  /// path. `null` means "derive from the annotated declaration".
  final String? name;

  /// The guard classes evaluated before this route activates, in order.
  ///
  /// Types rather than values: a guard is constructed by the generated router,
  /// never carried in the annotation. An empty list means "no guard".
  final List<Type> middleware;

  /// A constant route definition mounted at [path].
  ///
  /// Every argument is named because the decorator is called by generated code:
  /// `RoutePlugin` emits `ZfaRoute(path: path, name: name, middleware: [...])`.
  const ZfaRoute({
    required this.path,
    this.name,
    this.middleware = const <Type>[],
  });
}
