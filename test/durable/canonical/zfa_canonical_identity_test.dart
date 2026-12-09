import 'dart:isolate';

import 'package:test/test.dart';
import 'package:zuraffa_core/durable.dart';

/// The identity contract the durable substrate rests on (zuraffa_core#152):
/// one encoder, one digest, and the same answer on every isolate.
///
/// `ZfaTask.taskId` and `ZfaWalRecord.recordId` are persisted. Both were once
/// built from a private copy of the same encoder in two files, so a fix that
/// landed in one forked replay identity. The cross-checks here are what make a
/// second copy a test failure instead of a silent divergence.

/// Builds the id the runner persists for [identity].
String taskIdFor(Map<String, Object?> identity) {
  final task = ZfaTask<Map<String, Object?>, Map<String, Object?>>(
    name: 'order',
    version: 7,
    input: identity,
    extractIdentity: (input) => input,
    encodeInitialInput: (input) => input,
    decodeFinalOutput: (wire) => wire,
    phases: const <ZfaTaskPhase<Object?, Object?>>[],
  );
  return task.taskId;
}

/// The same id, computed in a fresh isolate: proves the identity is a value
/// function and not read off `Object.hashCode`, which Dart randomizes per
/// isolate.
Future<String> taskIdInFreshIsolate(Map<String, Object?> identity) =>
    Isolate.run(() => taskIdFor(identity));

void main() {
  final identity = <String, Object?>{
    'orderId': 'A-1',
    'lines': <Object?>[
      <String, Object?>{'sku': 's1', 'qty': 2},
    ],
    'version': 3,
  };

  group('the canonical encoder is the single source of the task id', () {
    test('a task id is name, version, and the canonical identity map', () {
      expect(taskIdFor(identity), 'order@v7#${zfaCanonicalJson(identity)}');
    });

    test(
      'a task id is stable across isolates (no hashCode in the identity)',
      () async {
        final here = taskIdFor(identity);
        final there = await taskIdInFreshIsolate(identity);
        expect(there, here);
        expect(there, contains('#{"lines":'));
      },
    );

    test('key insertion order does not move the task id', () {
      final reordered = <String, Object?>{
        'version': 3,
        'lines': <Object?>[
          <String, Object?>{'qty': 2, 'sku': 's1'},
        ],
        'orderId': 'A-1',
      };
      expect(taskIdFor(reordered), taskIdFor(identity));
    });

    test('a different identity value does move the task id', () {
      final other = <String, Object?>{...identity, 'orderId': 'A-2'};
      expect(taskIdFor(other), isNot(taskIdFor(identity)));
    });
  });

  group('the canonical encoder is the single source of the WAL digest', () {
    test('the journal digest delegates to the shared canonical digest', () {
      expect(
        ZfaWalJournal.computeIntentDigest(identity),
        zfaCanonicalDigest(identity),
      );
      expect(
        ZfaWalJournal.computeIntentDigest(const <String, Object?>{}),
        '08f44b07b5901a25',
      );
    });

    test('the digest is stable across isolates', () async {
      final there = await Isolate.run(() => zfaCanonicalDigest(identity));
      expect(there, zfaCanonicalDigest(identity));
    });
  });

  group('num handling is explicit and pinned', () {
    test('an int and the equal double are different identities', () {
      // `jsonEncode(1)` is `1` and `jsonEncode(1.0)` is `1.0`, so a count that
      // flips between int and double (Dart's JSON decoder normalizes `1` to an
      // int and `1.0` to a double, and some platforms normalize further) moves
      // the digest. The rule is on the identity map's producer: counts,
      // versions and quantities carry ints; doubles belong only to a price or
      // another fractional domain value.
      expect(zfaCanonicalJson(1), '1');
      expect(zfaCanonicalJson(1.0), '1.0');
      expect(zfaCanonicalDigest(1), isNot(zfaCanonicalDigest(1.0)));
    });

    test('negative zero keeps its sign and zero is a different identity', () {
      expect(zfaCanonicalJson(-0.0), '-0.0');
      expect(zfaCanonicalJson(0.0), '0.0');
      expect(zfaCanonicalDigest(-0.0), isNot(zfaCanonicalDigest(0.0)));
    });

    test('a non-finite number is refused instead of encoded as a token', () {
      // JSON has no NaN/Infinity: a silent `NaN` token would persist an
      // identity no reader can decode back.
      expect(
        () => zfaCanonicalJson(double.nan),
        throwsA(isA<FormatException>()),
      );
      expect(
        () => zfaCanonicalJson(double.infinity),
        throwsA(isA<FormatException>()),
      );
      expect(
        () => zfaCanonicalDigest(double.negativeInfinity),
        throwsA(isA<FormatException>()),
      );
    });

    test('the refusal names the value, the reason and the remedy', () {
      // The message is what an operator reads when a producer feeds a computed
      // double into an identity map, so it is asserted verbatim: a message that
      // silently loses its remedy is a missing fix, not a cosmetic change.
      expect(
        () => zfaCanonicalJson(double.nan),
        throwsA(
          isA<FormatException>().having(
            (failure) => failure.message,
            'message',
            'zfaCanonicalJson cannot encode a non-finite number (NaN): JSON has '
                'no NaN or Infinity literal, so the identity it would persist could '
                'never be decoded back. Use null, or omit the field, for "unknown".',
          ),
        ),
      );
    });
  });

  group('map key handling is explicit and pinned', () {
    test('a non-String key is encoded by its toString()', () {
      // The documented rule: a map key is stringified, so an int key 1 and the
      // String key '1' are the SAME JSON key...
      expect(zfaCanonicalJson(<Object?, Object?>{1: 'a'}), '{"1":"a"}');
      // ...and a key with no collision keeps its own encoded form.
      expect(zfaCanonicalJson(<Object?, Object?>{2: 'b'}), '{"2":"b"}');
    });

    test('two keys that stringify to one JSON key are refused', () {
      // `{1: 'a', '1': 'b'}` would emit `{"1":"a","1":"b"}`: a duplicate key no
      // JSON reader can decode back, and the sort ties so the order (and the
      // digest) depends on insertion order. An identity no reader could
      // decode back is refused, not persisted.
      expect(
        () => zfaCanonicalJson(<Object?, Object?>{1: 'a', '1': 'b'}),
        throwsA(isA<FormatException>()),
      );
      expect(
        () => zfaCanonicalJson(<Object?, Object?>{'1': 'b', 1: 'a'}),
        throwsA(isA<FormatException>()),
      );
      expect(
        () => zfaCanonicalDigest(<Object?, Object?>{1: 'a', '1': 'b'}),
        throwsA(isA<FormatException>()),
      );
    });
  });
}
