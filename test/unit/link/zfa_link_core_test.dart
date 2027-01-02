import 'dart:async';

import 'package:test/test.dart';
import 'package:zuraffa_core/runtime.dart';

import '../store/fixtures.dart';

void main() {
  test(
    'InMemoryZfaLink is exported from runtime.dart and loops frames',
    () async {
      final link = InMemoryZfaLink<Product>(
        (wire) => ProductPatch(Map<String, Object?>.from(wire)),
      );
      final received = <Map<String, Object?>>[];
      final done = Completer<void>();
      final sub = link.patches.listen(
        (patch) => received.add(patch.toWire()),
        onDone: done.complete,
      );

      await link.send(ProductPatch(const <String, Object?>{'name': 'first'}));
      await link.send(ProductPatch(const <String, Object?>{'name': 'second'}));
      await link.close();
      await done.future;
      await sub.cancel();

      expect(received, const <Map<String, Object?>>[
        <String, Object?>{'name': 'first'},
        <String, Object?>{'name': 'second'},
      ]);
    },
  );
}
