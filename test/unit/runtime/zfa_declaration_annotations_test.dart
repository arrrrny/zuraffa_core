import 'package:test/test.dart';
import 'package:zuraffa_core/zuraffa_core.dart';

/// Contract for the durable-task declaration decorators (issue #216).
///
/// `zuraffa_codegen`'s declared-durable-task emitter reads these annotations
/// from a consumer library and emits the phase list, the identity extraction
/// and the fan-out children from them. They are const-constructible like
/// [ZfaRoute] (a Dart annotation must be a const invocation), so the exact
/// call shapes the emitter writes are pinned here.
void main() {
  group('ZfaDurableTask', () {
    test('declares name, version and identity as a const value', () {
      const task = ZfaDurableTask(name: 'RefreshListings', version: 1);
      expect(task.name, 'RefreshListings');
      expect(task.version, 1);
      expect(task.identity, isEmpty);

      // The shape the emitter writes for the downstream zuraffa_codegen#232
      // example: `identity: [#sellerId, #configVersion]`.
      const emitted = ZfaDurableTask(
        name: 'RefreshListings',
        version: 2,
        identity: <Symbol>[#sellerId, #configVersion],
      );
      expect(emitted.name, 'RefreshListings');
      expect(emitted.version, 2);
      expect(emitted.identity, <Symbol>[#sellerId, #configVersion]);
    });

    test('declares per-task codec hooks as const arguments', () {
      const task = ZfaDurableTask(
        name: 'Scrape',
        version: 1,
        decodeInitialInput: 'decodeIntent',
        encodeInitialInput: 'encodeIntent',
        decodeFinalOutput: 'decodeReceipt',
      );
      expect(task.decodeInitialInput, 'decodeIntent');
      expect(task.encodeInitialInput, 'encodeIntent');
      expect(task.decodeFinalOutput, 'decodeReceipt');

      // Omitting the hooks leaves them null: a task without a codec seam
      // keeps the emitter's default wire shape.
      const plain = ZfaDurableTask(name: 'RefreshListings', version: 1);
      expect(plain.decodeInitialInput, isNull);
      expect(plain.encodeInitialInput, isNull);
      expect(plain.decodeFinalOutput, isNull);

      // The method form (`#symbol`) the emitter resolves through a receiver,
      // with the two-parameter final-output decode the reader expects.
      const methodTask = ZfaDurableTask(
        name: 'ScrapeAndProject',
        version: 3,
        identity: <Symbol>[#id],
        decodeInitialInput: #decodeInitialInput,
        encodeInitialInput: #encodeInitialInput,
        decodeFinalOutput: #decodeFinalOutput,
      );
      expect(methodTask.decodeInitialInput, #decodeInitialInput);
      expect(methodTask.encodeInitialInput, #encodeInitialInput);
      expect(methodTask.decodeFinalOutput, #decodeFinalOutput);
    });

    test('is canonicalized as a const and shares the identity default', () {
      const a = ZfaDurableTask(name: 'T', version: 1);
      const b = ZfaDurableTask(name: 'T', version: 1);
      expect(identical(a, b), isTrue);
      const explicitEmpty = ZfaDurableTask(
        name: 'U',
        version: 1,
        identity: <Symbol>[],
      );
      expect(a.identity, same(explicitEmpty.identity));
    });

    test('declares phaseWrapper as an optional const argument', () {
      const task = ZfaDurableTask(
        name: 'ScrapePage',
        version: 4,
        identity: <Symbol>[#target, #refreshKey],
        phaseWrapper: 'trackPhase',
      );
      expect(task.phaseWrapper, 'trackPhase');

      // Omitting phaseWrapper keeps the previous declaration shape unchanged.
      const unwrapped = ZfaDurableTask(name: 'RefreshListings', version: 1);
      expect(unwrapped.phaseWrapper, isNull);

      // The annotation call shape the zuraffa_codegen #1763 emitter accepts
      // compiles as an actual annotation on a declaration.
      expect(_ScrapePageDurableTask, isNotNull);
    });
  });

  group('ZfaPhase', () {
    test(
      'declares name, memoized, compensate and children as a const value',
      () {
        const phase = ZfaPhase(name: 'fetch');
        expect(phase.name, 'fetch');
        expect(phase.memoized, isFalse);
        expect(phase.compensate, isNull);
        expect(phase.children, isEmpty);

        // The shape the emitter writes for a compensated, fan-out phase.
        const emitted = ZfaPhase(
          name: 'publish',
          memoized: true,
          compensate: #undoPublish,
          children: <Symbol>[#childTasks],
        );
        expect(emitted.name, 'publish');
        expect(emitted.memoized, isTrue);
        expect(emitted.compensate, #undoPublish);
        expect(emitted.children, <Symbol>[#childTasks]);
      },
    );

    test('is canonicalized as a const and shares the children default', () {
      const a = ZfaPhase(name: 'P');
      const b = ZfaPhase(name: 'P');
      expect(identical(a, b), isTrue);
      const explicitEmpty = ZfaPhase(name: 'Q', children: <Symbol>[]);
      expect(a.children, same(explicitEmpty.children));
    });

    test('declares concurrency and partialFailures with their defaults', () {
      const phase = ZfaPhase(name: 'fetch');
      expect(phase.concurrency, 1);
      expect(phase.partialFailures, isFalse);

      // The defaults are exactly 1 and false: the const canonicalization
      // proves an explicit default equals the omitted one.
      const explicitDefaults = ZfaPhase(
        name: 'fetch',
        concurrency: 1,
        partialFailures: false,
      );
      expect(identical(phase, explicitDefaults), isTrue);

      // The shape the emitter writes for a bounded, partial-tolerant fan-out
      // phase (zuraffa_codegen#1400): both arguments are read, not ignored.
      const emitted = ZfaPhase(
        name: 'fanOut',
        concurrency: 4,
        partialFailures: true,
      );
      expect(emitted.concurrency, 4);
      expect(emitted.partialFailures, isTrue);
    });

    test('declares per-phase codec hooks as const arguments', () {
      const phase = ZfaPhase(
        name: 'fetch',
        decodeInput: 'decodeIntent',
        encodeInput: 'encodeIntent',
        decodeOutput: 'decodeReceipt',
        encodeOutput: 'encodeReceipt',
      );
      expect(phase.decodeInput, 'decodeIntent');
      expect(phase.encodeInput, 'encodeIntent');
      expect(phase.decodeOutput, 'decodeReceipt');
      expect(phase.encodeOutput, 'encodeReceipt');

      // Omitting the hooks leaves them null: a phase without a codec seam
      // keeps the emitter's default wire shape.
      const plain = ZfaPhase(name: 'fetch');
      expect(plain.decodeInput, isNull);
      expect(plain.encodeInput, isNull);
      expect(plain.decodeOutput, isNull);
      expect(plain.encodeOutput, isNull);

      // The method form (`#symbol`) the emitter resolves through a receiver.
      const methodPhase = ZfaPhase(
        name: 'project',
        decodeInput: #decodeProjectInput,
        encodeInput: #encodeProjectInput,
        decodeOutput: #decodeProjectOutput,
        encodeOutput: #encodeProjectOutput,
      );
      expect(methodPhase.decodeInput, #decodeProjectInput);
      expect(methodPhase.encodeInput, #encodeProjectInput);
      expect(methodPhase.decodeOutput, #decodeProjectOutput);
      expect(methodPhase.encodeOutput, #encodeProjectOutput);
    });
  });
}

@ZfaDurableTask(
  name: 'ScrapePage',
  version: 4,
  identity: <Symbol>[#target, #refreshKey],
  phaseWrapper: 'trackPhase',
)
final class _ScrapePageDurableTask {}
