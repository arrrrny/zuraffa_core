import 'dart:io';

import 'package:test/test.dart';

/// ZFC-021 acceptance: the presentation-tier contract is the smallest surface
/// that lets an emitted presentation file compile against ONLY `zuraffa_core`
/// plus the generated entity — nothing from `zuraffa` (Layer 3) or `flutter`.
///
/// The `state`/`controller`/`presenter` emitters in `zuraffa_codegen` generate
/// concrete subclasses against [ZfaController]/[ZfaPresenter]. This test stands
/// in for one such emitted file: it imports `package:zuraffa_core/...` only
/// (the generated entity is inlined as a local stand-in, so no second import is
/// needed) and must analyze clean under `--fatal-infos` against the package's
/// own package config — so `package:zuraffa_core/...` resolves to this working
/// copy.
///
/// The snippet lives in a temp file OUTSIDE the committed tree (so the repo's
/// own `dart analyze` stays clean), mirroring the negative-analyzer test's
/// approach.
void main() {
  test(
    'an emitted presentation file imports only zuraffa_core + the entity',
    () {
      final packageConfig = File('.dart_tool/package_config.json').absolute
          .resolveSymbolicLinksSync();

      final dir = Directory.systemTemp.createTempSync(
        'issue-75-presentation-4cc815d5-',
      );
      final snippet = File('${dir.path}/emitted_presentation.dart');
      snippet.writeAsStringSync('''
// Post-#564: the zuraffa_core umbrella barrel re-exports the zorphy_annotation
// facade surface, so an emitted presentation file relies on the barrel and
// carries no direct zorphy_annotation import (one would be an unnecessary
// import under --fatal-infos). The entity is inlined as a local stand-in; the
// emitted file names no `package:zuraffa/...` and no `package:flutter/...` —
// the contract carries the whole presentation tier inside the dependency floor.
import 'package:zuraffa_core/zuraffa_core.dart';

// The generated entity stands in for `<Entity>`; the emitted file names no
// `package:zuraffa/...` and no `package:flutter/...` — the contract carries the
// whole presentation tier inside the dependency floor.
final class _Entity {
  const _Entity(this.id);

  final String id;
}

// A replay-safe intent the `controller` emitter would generate for the feature.
// The digest and the wire form are both opt-in capabilities
// (`ZorphyIntentDigestible`, `ZorphyWireEncodable`) in zorphy 3.9.0: the
// marker carries no members, so an emitted intent names every capability it
// implements or its override has nothing to override.
final class _EntityIntent
    implements ZorphyIntentBase, ZorphyIntentDigestible, ZorphyWireEncodable {
  const _EntityIntent(this.id);

  final String id;

  @override
  String intentDigest() => 'entity:\$id';

  @override
  Map<String, Object?> toWire({int depth = 0, int maxDepth = 64}) =>
      <String, Object?>{'id': id};
}

// A concrete controller the `controller` emitter generates: it implements the
// [ZfaController] contract directly and adds no behaviour of its own.
final class _EntityController
    extends ZfaController<_Entity, _EntityIntent, _Entity> {
  _EntityController() : _state = ZfaSignal<_Entity>(_owner, const _Entity(''));

  static final Object _owner = Object();
  final ZfaSignal<_Entity> _state;

  @override
  ZfaSignal<_Entity> get state => _state;

  @override
  Future<Result<_Entity?, AppFailure>> dispatch(
    _EntityIntent intent,
    ZfaContext ctx,
  ) async => Result<_Entity?, AppFailure>.ok(const _Entity('x'));

  @override
  void dispose() {}
}

// A concrete presenter the `presenter` emitter generates against
// [ZfaPresenter].
final class _EntityPresenter implements ZfaPresenter<_Entity, String> {
  const _EntityPresenter();

  @override
  String present(_Entity state) => state.id;
}

// A caller holds the controller by its [ZfaController] contract, never by the
// concrete type — the surface the emitter targets.
void drive(ZfaController<_Entity, _EntityIntent, _Entity> controller) {
  controller.dispose();
}

// Referenced so the emitted declarations are not flagged unused (the real
// generated file wires them into the feature's composition root).
Object wire() => <Object>[_EntityController(), const _EntityPresenter(), drive][2];
''');

      try {
        final result = Process.runSync('dart', <String>[
          'analyze',
          '--fatal-infos',
          '--packages',
          packageConfig,
          snippet.path,
        ]);

        final output = '${result.stdout}\n${result.stderr}';
        expect(
          result.exitCode,
          0,
          reason: 'expected a clean analyze, got:\n$output',
        );
        // Guard against the gate turning vacuous: a snippet that failed to name
        // the contract at all would also analyze clean. The emitted file must
        // reference both contract types.
        final source = snippet.readAsStringSync();
        expect(source, contains('ZfaController'));
        expect(source, contains('ZfaPresenter'));
      } finally {
        dir.deleteSync(recursive: true);
      }
    },
  );
}
