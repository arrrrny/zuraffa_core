import 'package:test/test.dart';
import 'package:zuraffa_core/durable.dart';

/// ZFC-B3 (#152): the kernel's canonical JSON encoder and its digest are ONE
/// public pair, shared by the durable task id (`ZfaTask.taskId`) and the WAL
/// replay identity (`ZfaWalJournal.computeIntentDigest`).
///
/// A fix to one of the two hand-written copies used to fork replay identity:
/// the same payload could name one task id and one WAL digest. These are the
/// goldens — the digest is persisted into `ZfaWalRecordKey.recordId`, so its
/// width, alphabet and exact value are part of the on-disk format.
void main() {
  group('zfaCanonicalJson', () {
    test('sorts map keys so entry order is not identity', () {
      expect(
        zfaCanonicalJson(<String, Object?>{'b': 1, 'a': 2}),
        zfaCanonicalJson(<String, Object?>{'a': 2, 'b': 1}),
      );
      expect(
        zfaCanonicalJson(<String, Object?>{'b': 1, 'a': 2}),
        '{"a":2,"b":1}',
      );
    });

    test('sorts nested maps at every depth', () {
      expect(
        zfaCanonicalJson(<String, Object?>{
          'z': <String, Object?>{'y': 1, 'x': 2},
        }),
        '{"z":{"x":2,"y":1}}',
      );
    });

    test('preserves list order — a list is a sequence, not a set', () {
      expect(zfaCanonicalJson(<Object?>[2, 1]), '[2,1]');
      expect(zfaCanonicalJson(<Object?>[1, 2]), '[1,2]');
    });

    test('escapes string keys and values through jsonEncode', () {
      expect(
        zfaCanonicalJson(<String, Object?>{'a"b': 'c\nd'}),
        '{"a\\"b":"c\\nd"}',
      );
    });

    test('encodes every scalar kind as JSON', () {
      expect(zfaCanonicalJson(null), 'null');
      expect(zfaCanonicalJson(true), 'true');
      expect(zfaCanonicalJson(7), '7');
      expect(zfaCanonicalJson(1.5), '1.5');
      expect(zfaCanonicalJson('x'), '"x"');
    });

    test('stringifies a non-String map key, like the wire does', () {
      expect(zfaCanonicalJson(<Object?, Object?>{1: 'a'}), '{"1":"a"}');
    });

    test('a duplicate encoded key still encodes independently of order', () {
      // `1` and `'1'` both stringify to the key `"1"`, and `List.sort` is not
      // stable: the value tie-break is what keeps the output identical in
      // either insertion order.
      expect(
        zfaCanonicalJson(<Object?, Object?>{1: 'a', '1': 'b'}),
        zfaCanonicalJson(<Object?, Object?>{'1': 'b', 1: 'a'}),
      );
    });
  });

  group('zfaCanonicalDigest', () {
    test('is 16 lowercase hex characters', () {
      expect(zfaCanonicalDigest(<String, Object?>{}), '08f44b07b5901a25');
      expect(
        zfaCanonicalDigest(<String, Object?>{}),
        matches(RegExp(r'^[0-9a-f]{16}$')),
      );
    });

    test('golden: the digests already persisted into WAL recordIds', () {
      // These three values are what `ZfaWalJournal.computeIntentDigest` has
      // written into every `wal-<sequence>-<digest>` key since #114. They must
      // not move: a changed digest makes every existing journal unresolvable.
      expect(zfaCanonicalDigest(<String, Object?>{}), '08f44b07b5901a25');
      expect(zfaCanonicalDigest(<String, Object?>{'a': 1}), '9c3e82dd6fcae8b1');
      expect(zfaCanonicalDigest(<String, Object?>{'k': 0}), '521947ff0030ca3a');
    });

    test('is order-independent across map insertion order', () {
      expect(
        zfaCanonicalDigest(<String, Object?>{'a': 1, 'b': 2}),
        zfaCanonicalDigest(<String, Object?>{'b': 2, 'a': 1}),
      );
    });

    test('distinguishes payloads that differ only in a value', () {
      expect(
        zfaCanonicalDigest(<String, Object?>{'a': 1}),
        isNot(zfaCanonicalDigest(<String, Object?>{'a': 2})),
      );
    });

    test('pads a digest whose leading nibbles are zero', () {
      // A digest whose FNV product wraps to a small value would lose its
      // leading zeros under a bare `toRadixString(16)`, collapsing the width
      // contract every recordId depends on. `{}` is the payload that hits the
      // branch: its digest (`08f44b07b5901a25`) starts with a zero nibble.
      expect(zfaCanonicalDigest(<String, Object?>{}), startsWith('0'));
      expect(zfaCanonicalDigest(<String, Object?>{}), hasLength(16));
    });
  });

  group('the single source, consumed by both identities', () {
    test('ZfaTask.taskId is the canonical encoding of the identity', () {
      final task = ZfaTask<Map<String, Object?>, Map<String, Object?>>(
        name: 'settle',
        version: 3,
        input: <String, Object?>{
          'b': 1,
          'a': <String, Object?>{'y': 2, 'x': 3},
        },
        extractIdentity: (input) => input,
        encodeInitialInput: (input) => input,
        decodeFinalOutput: (wire) => wire,
        phases: const <ZfaTaskPhase<Object?, Object?>>[],
      );
      expect(
        task.taskId,
        'settle@v3#${zfaCanonicalJson(<String, Object?>{
          'a': <String, Object?>{'x': 3, 'y': 2},
          'b': 1,
        })}',
      );
      expect(task.taskId, 'settle@v3#{"a":{"x":3,"y":2},"b":1}');
    });

    test('ZfaWalJournal.computeIntentDigest is zfaCanonicalDigest', () {
      final payload = <String, Object?>{
        'b': <Object?>[1, 2],
        'a': <String, Object?>{'n': true},
      };
      expect(
        ZfaWalJournal.computeIntentDigest(payload),
        zfaCanonicalDigest(payload),
      );
    });
  });
}
