import 'package:test/test.dart';
import 'package:zuraffa_core/zuraffa_core.dart';

void main() {
  group('zfaUntracked', () {
    test('returns the body value', () {
      expect(zfaUntracked(() => 42), 42);
    });

    test('suspends tracking for the body', () {
      final owner = Object();
      final signal = ZfaSignal<int>(owner, 1);
      var runs = 0;
      final computed = ZfaComputed<int>(owner, () {
        runs++;
        return zfaUntracked(() => signal.value);
      });
      expect(computed.value, 1);
      signal.value = 2;
      expect(
        computed.value,
        1,
        reason: 'an untracked read is not a dependency',
      );
      expect(runs, 1);
    });

    test('restores the enclosing observer even when the body throws', () {
      final owner = Object();
      final signal = ZfaSignal<int>(owner, 1);
      var runs = 0;
      final computed = ZfaComputed<int>(owner, () {
        runs++;
        expect(
          () => zfaUntracked<int>(() => throw StateError('boom')),
          throwsStateError,
        );
        return signal.value;
      });
      expect(computed.value, 1);
      signal.value = 2;
      expect(
        computed.value,
        2,
        reason: 'the tracked read after the throw still subscribes',
      );
      expect(runs, 2);
    });
  });
}
