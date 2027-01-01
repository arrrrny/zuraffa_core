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

// Compile-time + runtime probe for #881/#1746: `ZorphyDescriptorField` must be
// reachable through the umbrella barrel unqualified — zorphy 5.0.0's emitted
// shapes reference it that way. Before 5.0.0 (#1746/#1747) the annotation class
// was the bare `Field`, which collided with `code_builder.Field` (#2618) and
// was hidden in places; the 5.0.0 rename removed the collision for good, and
// io.dart drops its `hide Field` as well. If the barrel does not export
// `ZorphyDescriptorField`, this file does not compile.
ZorphyDescriptorField<Object?, Object?> _fieldProbe() =>
    const ZorphyDescriptorField<Object?, Object?>('probe');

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

  group('umbrella barrel exports zorphy_annotation.ZorphyDescriptorField for zorphy emitters (#881/#1746)', () {
    test('ZorphyDescriptorField is constructible through the umbrella barrel unqualified', () {
      final f = _fieldProbe();
      expect(f, isA<ZorphyDescriptorField<Object?, Object?>>());
      expect(f.name, 'probe');
    });
  });
}
