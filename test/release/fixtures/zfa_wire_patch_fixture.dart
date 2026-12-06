import 'package:zorphy_annotation/zorphy_annotation.dart';

part 'zfa_wire_patch_fixture.zorphy.dart';

/// A REAL generated patch, standing behind the `ZorphyPatch<T>` matrix row.
///
/// zuraffa_core never inspects a patch's fields: it encodes a patch through the
/// patch's own `toWire()` and decodes one through the `ZfaPatchDecoder<T>` the
/// app supplies ([ZfaLink.send], `Stream<ZorphyPatch<T>>`). The matrix row must
/// therefore prove the GENERATED code satisfies that boundary. A hand-written
/// `implements ZorphyPatch` proves the delegation only, not the generated
/// `toWire()` / `fromWire()` the boundary actually runs — so this spec is
/// annotated and `zfa_wire_patch_fixture.zorphy.dart` is committed beside it,
/// because zuraffa_core's CI does not run build_runner.
///
/// Regenerate after editing this file:
///
/// ```sh
/// dart run build_runner build --delete-conflicting-outputs
/// ```
@ZorphyEntity(principalKey: #id)
abstract class $ZfaWireDraft {
  /// The draft's identity.
  String get id;

  /// The text a patch mutates.
  String get name;

  /// A second patchable scalar, so a patch carries more than one field.
  int get revision;
}
