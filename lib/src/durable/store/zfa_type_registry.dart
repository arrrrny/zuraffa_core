import 'package:zorphy_annotation/zorphy_annotation.dart';

import '../../runtime/failure/app_failure.dart';

/// A reflection-free registry of type descriptors (ZFC-008).
///
/// Dart AOT has no `dart:mirrors`, so a generic container cannot discover an
/// entity's descriptor from a type at runtime. [ZfaTypeRegistry] closes that
/// gap the way the rest of the kernel does — by an EXPLICIT, code-generated
/// registration: each generated archetype carries a
/// `static const <Type>descriptor`, and the application registers those
/// descriptors here once at startup. A [ZfaStore] then resolves any entity's
/// principal key, fields, diff, patch and wire codec purely through the
/// registered [ZorphyEntityDescriptor] — no `runtimeType` switch, valid under
/// AOT.
///
/// It accepts every archetype family through [ZorphyTypeDescriptor]: an
/// entity descriptor for the store's identity-bearing aggregates and a value
/// descriptor for the identity-free types a module also puts on the wire
/// (`ZfaBackgroundSchedule`, task records, …). [find] and [require] remain the
/// entity view; [findType] and [requireType] resolve either family.
///
/// Descriptors are keyed by [ZorphyTypeDescriptor.typeName], the stable name
/// the generator emits. Registration is last-write-wins so a test or a
/// hot-swap can replace a descriptor under a name without rebuilding the
/// registry.
final class ZfaTypeRegistry {
  /// Creates a registry seeded with [initial], keyed by each descriptor's
  /// [ZorphyTypeDescriptor.typeName].
  ZfaTypeRegistry([
    Iterable<ZorphyTypeDescriptor<ZorphyPolymorphicBase>> initial =
        const <ZorphyTypeDescriptor<ZorphyPolymorphicBase>>[],
  ]) : _byName = <String, ZorphyTypeDescriptor<ZorphyPolymorphicBase>>{
         for (final descriptor in initial) descriptor.typeName: descriptor,
       };

  final Map<String, ZorphyTypeDescriptor<ZorphyPolymorphicBase>> _byName;

  /// Registers [descriptor] under its [ZorphyTypeDescriptor.typeName],
  /// replacing any descriptor already registered under that name.
  void register(ZorphyTypeDescriptor<ZorphyPolymorphicBase> descriptor) {
    _byName[descriptor.typeName] = descriptor;
  }

  /// The descriptor of any archetype family registered under [typeName], or
  /// `null` when none is.
  ZorphyTypeDescriptor<ZorphyPolymorphicBase>? findType(String typeName) =>
      _byName[typeName];

  /// Whether a descriptor is registered under [typeName].
  bool contains(String typeName) => _byName.containsKey(typeName);

  /// The descriptor of any archetype family registered under [typeName].
  ///
  /// Throws a typed [AppFailure.notFound] (code `registry.missing`) when no
  /// descriptor carries that name — a missing registration is a wiring error,
  /// surfaced as a typed failure rather than a raw cast (AGENTS.md rule 4).
  ZorphyTypeDescriptor<ZorphyPolymorphicBase> requireType(String typeName) {
    final descriptor = _byName[typeName];
    if (descriptor == null) {
      throw AppFailure.notFound(
        message: 'No type descriptor registered for "$typeName"',
        code: 'registry.missing',
      );
    }
    return descriptor;
  }

  /// The ENTITY descriptor registered under [typeName], or `null` when none is
  /// (including when a value descriptor holds the name).
  ZorphyEntityDescriptor? find(String typeName) {
    final descriptor = _byName[typeName];
    return descriptor is ZorphyEntityDescriptor ? descriptor : null;
  }

  /// The entity descriptor registered under [typeName].
  ///
  /// Throws a typed [AppFailure.notFound] (code `registry.missing`) when no
  /// descriptor carries that name, and `registry.notEntity` when the name
  /// holds a descriptor of another archetype family.
  ZorphyEntityDescriptor require(String typeName) {
    final descriptor = requireType(typeName);
    if (descriptor is! ZorphyEntityDescriptor) {
      throw AppFailure.notFound(
        message:
            'No entity descriptor registered for "$typeName": '
            'the registered descriptor is not an entity descriptor',
        code: 'registry.notEntity',
      );
    }
    return descriptor;
  }

  /// The registered type names, in registration order, as an unmodifiable
  /// snapshot.
  List<String> get typeNames => List<String>.unmodifiable(_byName.keys);
}
