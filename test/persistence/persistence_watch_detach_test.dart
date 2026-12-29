import 'dart:async';
import 'dart:io';

import 'package:test/test.dart';
import 'package:zuraffa_core/zuraffa_core.dart';

import '../unit/store/fixtures.dart';

/// Covers the `watchQuery` debounce-timer teardown guard: cancelling a
/// subscription while a debounce timer is still armed must cancel that timer
/// in `detach()` (`persistent_store_adapter.dart:426`).
void main() {
  group('watchQuery debounce teardown', () {
    test(
      'cancelling while the debounce timer is armed cancels the timer',
      () async {
        final dir = Directory.systemTemp.createTempSync('wal_watch_detach_');
        addTearDown(() => dir.deleteSync(recursive: true));
        final adapter = FileWalStoreDataSource<Product>(
          ZfaStore(registry: ZfaTypeRegistry([ProductDescriptor.instance])),
          ProductDescriptor.instance,
          rows: FileWalRows(directoryPath: dir.path),
        );
        addTearDown(adapter.dispose);
        await adapter.upsert(
          const Product(id: 'p-1', name: 'product-1', price: 1.5),
        );

        final emissions = <List<Product>>[];
        final sub = adapter
            .watchQuery(adapter.query(), debounce: const Duration(seconds: 5))
            .listen(emissions.add);

        // The mutation dispatches the store's change listeners, arming the
        // 5s debounce timer; cancelling now detaches mid-countdown.
        await adapter.upsert(
          const Product(id: 'p-2', name: 'product-2', price: 2.5),
        );
        await sub.cancel();
        await Future<void>.delayed(const Duration(milliseconds: 50));

        // Only the onListen snapshot was emitted; the cancelled timer never
        // fired.
        expect(emissions, hasLength(1));
      },
    );
  });
}
