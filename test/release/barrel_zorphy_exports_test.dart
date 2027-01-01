import 'package:test/test.dart';
import 'package:zuraffa_core/zuraffa_core.dart';

// Compile-time probes for #564: the umbrella barrel must re-export the zorphy
// facade bridge types so a consumer that imports ONLY
// `package:zuraffa_core/zuraffa_core.dart` (the zuraffa_flutter facade's
// import shape, PR #135) resolves them without importing zorphy_annotation
// itself. These top-level declarations are the proof: if the barrel does not
// export a name, this file does not compile.
//
// Note: the umbrella allowlist in public_surface_test.dart resolves exports by
// walking same-package imports only, so it cannot see an external re-export
// like this one — this compile-time probe is its pin (a runtime symbol set
// would silently pass while the barrel was missing the names).

ZorphyEntityBase<Object?> _zorphyEntityBaseProbe() =>
    throw StateError('compile-time probe');
ZorphyEntityDescriptor<ZorphyEntityBase<Object?>>
_zorphyEntityDescriptorProbe() => throw StateError('compile-time probe');
ZorphyFilter<Object?> _zorphyFilterProbe() =>
    throw StateError('compile-time probe');
ZorphyIntentBase _zorphyIntentBaseProbe() =>
    throw StateError('compile-time probe');
ZorphyWireMode _zorphyWireModeProbe() => throw StateError('compile-time probe');
BoundaryOk<Object?> _boundaryOkProbe() =>
    throw StateError('compile-time probe');
BoundaryErr<Object?> _boundaryErrProbe() =>
    throw StateError('compile-time probe');

// Compile-time + runtime probe for #881: `Field` must be reachable through the
// umbrella barrel unqualified — zorphy-emitted shapes reference it that way
// (issue #881: "emitted zorphy shapes reference unqualified `Field`", while
// the dev.73 barrel hid it). The #2618 hide removed it; #881 restores the
// export. Zuraffa_codegen consumers keep working because they `hide Field` and
// build with code_builder.Field (verified: zuraffa_codegen 8.0.0-dev.70
// analyzes clean against the fixed barrel). If the barrel does not export
// `Field`, this file does not compile — that is the #881 regression.
Field<Object?, Object?> _fieldProbe() => const Field<Object?, Object?>('probe');

void main() {
  group('umbrella barrel re-exports the zorphy facade bridge types (#564)', () {
    test(
      'all seven facade bridge types resolve through the umbrella barrel',
      () {
        expect(_zorphyEntityBaseProbe, throwsStateError);
        expect(_zorphyEntityDescriptorProbe, throwsStateError);
        expect(_zorphyFilterProbe, throwsStateError);
        expect(_zorphyIntentBaseProbe, throwsStateError);
        expect(_zorphyWireModeProbe, throwsStateError);
        expect(_boundaryOkProbe, throwsStateError);
        expect(_boundaryErrProbe, throwsStateError);
      },
    );
  });

  group('umbrella barrel exports zorphy_annotation.Field for zorphy emitters (#881)', () {
    test('Field is constructible through the umbrella barrel unqualified', () {
      final f = _fieldProbe();
      expect(f, isA<Field<Object?, Object?>>());
      expect(f.name, 'probe');
    });
  });
}
