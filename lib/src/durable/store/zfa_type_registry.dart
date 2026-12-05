import 'package:zorphy_annotation/zorphy_annotation.dart';

import '../../runtime/failure/app_failure.dart';

/// A reflection-free registry of entity descriptors (ZFC-008).
///
/// Dart AOT has no `dart:mirrors`, so a generic container cannot discover an
/// entity's descriptor from a type at runtime. [ZfaTypeRegistry] closes that
/// gap the way the rest of the kernel does — by an EXPLICIT, code-generated
/// registration: each generated `@ZorphyEntity` carries a
/// `static const <Entity>descriptor`, and the application registers those
/// descriptors here once at startup. A [ZfaStore] then resolves any entity's
/// principal key, fields, diff, patch and wire codec purely through the
/// registered [ZorphyEntityDescriptor] — no `runtimeType` switch, valid under
/// AOT.
///
/// Descriptors are keyed by [ZorphyEntityDescriptor.typeName], the stable name
/// the generator emits. Registration is last-write-wins so a test or a
/// hot-swap can replace a descriptor under a name without rebuilding the
/// registry.
final class ZfaTypeRegistry {
  /// Creates a registry seeded with [initial], keyed by each descriptor's
  /// [ZorphyEntityDescriptor.typeName].
  ZfaTypeRegistry([
    Iterable<ZorphyEntityDescriptor> initial = const <ZorphyEntityDescriptor>[],
  ]) : _byName = <String, ZorphyEntityDescriptor>{
         for (final descriptor in initial) descriptor.typeName: descriptor,
       };

  final Map<String, ZorphyEntityDescriptor> _byName;

  /// Registers [descriptor] under its [ZorphyEntityDescriptor.typeName],
  /// replacing any descriptor already registered under that name.
  void register(ZorphyEntityDescriptor descriptor) {
    _byName[descriptor.typeName] = descriptor;
  }

  /// The descriptor registered under [typeName], or `null` when none is.
  ZorphyEntityDescriptor? find(String typeName) => _byName[typeName];

  /// Whether a descriptor is registered under [typeName].
  bool contains(String typeName) => _byName.containsKey(typeName);

  /// The descriptor registered under [typeName].
  ///
  /// Throws a typed [AppFailure.notFound] (code `registry.missing`) when no
  /// descriptor carries that name — a missing registration is a wiring error,
  /// surfaced as a typed failure rather than a raw cast (AGENTS.md rule 4).
  ZorphyEntityDescriptor require(String typeName) {
    final descriptor = _byName[typeName];
    if (descriptor == null) {
      throw AppFailure.notFound(
        message: 'No entity descriptor registered for "$typeName"',
        code: 'registry.missing',
      );
    }
    return descriptor;
  }

  /// The registered type names, in registration order, as an unmodifiable
  /// snapshot.
  List<String> get typeNames => List<String>.unmodifiable(_byName.keys);
}
