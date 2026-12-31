import 'dart:io';

import 'package:test/test.dart';
import 'package:zuraffa_core/zuraffa_core.dart';

/// zuraffa_core#827 — the default lease owner must be the stable
/// per-process identity `<host>-<pid>-<bootId>`, not a random
/// per-instantiation id, so the umbrella can eventually re-export
/// core's `ZuraffaBootstrap` as a single identity without regressing
/// the stable default.
void main() {
  group('ProcessIdempotencyOwnerProvider default owner (issue 827)', () {
    test('the default owner is <host>-<pid>-<bootId>, not a bare id', () {
      final ownerId = ProcessIdempotencyOwnerProvider().ownerId;
      expect(
        ownerId,
        matches(RegExp('^${RegExp.escape(Platform.localHostname)}-${pid}-.+\$')),
        reason: 'the default lease owner must carry the host and pid prefix '
            'and a boot id, got: $ownerId',
      );
      expect(ownerId, isNot('$pid'), reason: 'a bare pid is not the stable id');
    });

    test('the default owner is stable for the process across instantiations',
        () {
      final first = ProcessIdempotencyOwnerProvider().ownerId;
      final second = ProcessIdempotencyOwnerProvider().ownerId;
      expect(second, first,
          reason: 'the default owner must not change per instantiation');
    });

    test('an explicit ownerId still overrides the default', () {
      expect(ProcessIdempotencyOwnerProvider('fixed').ownerId, 'fixed');
    });
  });
}