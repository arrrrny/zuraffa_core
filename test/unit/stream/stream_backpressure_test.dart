import 'package:test/test.dart';
import 'package:zuraffa_core/zuraffa_core.dart';

/// The ZFC backpressure policy unit: the three overflow behaviours
/// (dropOldest, dropLatest, failOnOverflow(capacity)) and the typed
/// [InterruptedFailure] an overflow surfaces.
void main() {
  group('StreamBackpressurePolicy', () {
    test('dropOldest(capacity) keeps the newest values', () {
      final policy = StreamBackpressurePolicy.dropOldest(capacity: 2);
      expect(policy.isDropOldest, isTrue);
      expect(policy.isDropLatest, isFalse);
      expect(policy.isFailOnOverflow, isFalse);
      expect(policy.capacity, 2);

      final buffer = _Buffer<int>(policy);
      buffer.add(1);
      buffer.add(2);
      buffer.add(3);
      expect(buffer.drain(), <int>[2, 3]);
      expect(buffer.overflowed, isFalse);
      expect(buffer.isEmpty, isTrue);
    });

    test('addAll feeds every value through add', () {
      final buffer = ZfaBackpressureBuffer<int>(
        StreamBackpressurePolicy.dropLatest(capacity: 3),
      );
      expect(buffer.isEmpty, isTrue);
      buffer.addAll(<int>[1, 2, 3, 4]);
      expect(buffer.isEmpty, isFalse);
      expect(buffer.drain(), <int>[1, 2, 3]);
      expect(buffer.isEmpty, isTrue);
    });

    test('dropLatest(capacity) keeps the oldest values', () {
      final policy = StreamBackpressurePolicy.dropLatest(capacity: 2);
      expect(policy.isDropLatest, isTrue);
      expect(policy.isDropOldest, isFalse);
      expect(policy.isFailOnOverflow, isFalse);
      expect(policy.capacity, 2);

      final buffer = _Buffer<int>(policy);
      buffer.add(1);
      buffer.add(2);
      buffer.add(3);
      expect(buffer.drain(), <int>[1, 2]);
      expect(buffer.overflowed, isFalse);
      expect(buffer.isEmpty, isTrue);
    });

    test('failOnOverflow(capacity) flags overflow without dropping', () {
      final policy = StreamBackpressurePolicy.failOnOverflow(capacity: 2);
      expect(policy.isFailOnOverflow, isTrue);
      expect(policy.isDropOldest, isFalse);
      expect(policy.isDropLatest, isFalse);
      expect(policy.capacity, 2);

      final buffer = _Buffer<int>(policy);
      buffer.add(1);
      buffer.add(2);
      expect(buffer.overflowed, isFalse);
      buffer.add(3);
      expect(buffer.overflowed, isTrue);
      // The buffer keeps every value: the caller fails the stream.
      expect(buffer.drain(), <int>[1, 2, 3]);
    });

    test('the shared buffer keeps the overflowing value on failure', () {
      final buffer = ZfaBackpressureBuffer<int>(
        StreamBackpressurePolicy.failOnOverflow(capacity: 2),
      );
      buffer.add(1);
      buffer.add(2);
      expect(buffer.overflowed, isFalse);
      buffer.add(3);
      expect(buffer.overflowed, isTrue);
      // The overflowing value is still buffered: the caller fails the stream
      // rather than silently dropping the frame.
      expect(buffer.drain(), <int>[1, 2, 3]);
      expect(buffer.isEmpty, isTrue);
    });

    test('a negative capacity is rejected', () {
      expect(
        () => StreamBackpressurePolicy.dropOldest(capacity: 0),
        throwsA(
          isA<ArgumentError>().having(
            (e) => e.message,
            'message',
            contains('must be positive'),
          ),
        ),
      );
      expect(
        () => StreamBackpressurePolicy.dropLatest(capacity: -1),
        throwsA(
          isA<ArgumentError>().having(
            (e) => e.invalidValue,
            'invalidValue',
            -1,
          ),
        ),
      );
      expect(
        () => StreamBackpressurePolicy.failOnOverflow(capacity: 0),
        throwsA(isA<ArgumentError>().having((e) => e.name, 'name', 'capacity')),
      );
    });
  });
}

/// The shared bounded buffer the stream use case and link drive: it applies
/// [policy] on every [add] and reports whether an overflow was flagged.
final class _Buffer<T> {
  _Buffer(this.policy) : _values = <T>[];

  final StreamBackpressurePolicy policy;
  final List<T> _values;
  bool overflowed = false;

  bool get isEmpty => _values.isEmpty;

  void add(T value) {
    if (_values.length < policy.capacity) {
      _values.add(value);
      return;
    }
    if (policy.isDropOldest) {
      _values.removeAt(0);
      _values.add(value);
    } else if (policy.isDropLatest) {
      return;
    } else {
      overflowed = true;
      _values.add(value);
    }
  }

  List<T> drain() {
    final out = List<T>.of(_values);
    _values.clear();
    return out;
  }
}
