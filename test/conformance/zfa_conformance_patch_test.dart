import 'package:test/test.dart';
import 'package:zuraffa_core/testing.dart';
import 'package:zorphy_annotation/zorphy_annotation.dart';

import 'support.dart';

/// `ZfaConformancePatch` is the patch the shared outbox suite queues. Its
/// wire map and composition are exercised by the suite itself; these tests pin
/// the remaining [ZorphyPatch] members it must implement.
void main() {
  group('ZfaConformancePatch', () {
    test('reports emptiness from its change map', () {
      const empty = ZfaConformancePatch<Doc, String>(<String, Object?>{});
      const populated = ZfaConformancePatch<Doc, String>(<String, Object?>{
        'title': 'A',
      });
      expect(empty.isEmpty, isTrue);
      expect(empty.isNotEmpty, isFalse);
      expect(populated.isEmpty, isFalse);
      expect(populated.isNotEmpty, isTrue);
    });

    test('apply returns its target unchanged', () {
      const doc = Doc(id: 'doc-1', title: 'A');
      const patch = ZfaConformancePatch<Doc, String>(<String, Object?>{
        'title': 'B',
      });
      expect(patch.apply(doc), same(doc));
    });

    test('invert yields an empty patch', () {
      const doc = Doc(id: 'doc-1', title: 'A');
      const patch = ZfaConformancePatch<Doc, String>(<String, Object?>{
        'title': 'B',
      });
      expect(patch.invert(doc).isEmpty, isTrue);
    });
  });
}
