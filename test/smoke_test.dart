import 'package:test/test.dart';

// Import smoke test: the kernel library must compile and be importable.
// ignore: unused_import
import 'package:zuraffa_core/zuraffa_core.dart';

void main() {
  test('library imports cleanly', () {
    expect(true, isTrue);
  });
}
