import 'dart:io';

import 'package:test/test.dart';
import 'package:zuraffa_core/zuraffa_core.dart';

/// Targeted coverage for the ZuraffaBootstrap lifecycle branches the existing
/// durable tests leave (#605): a non-null `reactionIntentCodec` builds the
/// reaction dead letter (lifecycle.dart line 135), and a durable-storage
/// creation failure runs the catch that closes storage and returns Err
/// (lines 106-108).
class _TrivialIntentCodec implements ZfaReactionIntentCodec {
  @override
  String intentName(Object? intent) => 'TestIntent';

  @override
  Map<String, Object?> encode(Object? intent) => <String, Object?>{'v': intent};

  @override
  Object? decode(String intentName, Map<String, Object?> wire) => wire['v'];
}

void main() {
  late Directory dir;
  setUp(() async {
    dir = await Directory.systemTemp.createTemp('zuraffa_core_lc_');
    addTearDown(() => dir.delete(recursive: true));
  });

  test(
    'bootstrap with a non-null reactionIntentCodec builds the dead letter '
    '(lifecycle.dart:135)',
    () async {
      final result = await ZuraffaBootstrap.run(
        descriptors: const <ZorphyEntityDescriptor>[],
        persistence: FileWalPersistenceDescriptor(directoryPath: dir.path),
        reactionIntentCodec: _TrivialIntentCodec(),
      );
      expect(
        result.isOk,
        isTrue,
        reason:
            'bootstrap with a reaction codec must succeed; got '
            '${result.isErr ? result.errorOrNull?.message : 'Ok'}',
      );
      await result.valueOrNull!.dispose();
    },
  );

  test(
    'bootstrap returns Err and closes storage when durable creation fails '
    '(lifecycle.dart:106-108)',
    () async {
      // Point the JSONL persistence at a regular file (not a directory) so the
      // facade's open throws, exercising the creation catch.
      final notADir = File('${dir.path}/not_a_dir');
      await notADir.create();
      final result = await ZuraffaBootstrap.run(
        descriptors: const <ZorphyEntityDescriptor>[],
        persistence: FileWalPersistenceDescriptor(directoryPath: notADir.path),
      );
      expect(
        result.isErr,
        isTrue,
        reason: 'a doomed storage open must surface as a typed Err',
      );
    },
  );
}