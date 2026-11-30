import 'package:test/test.dart';
import 'package:zuraffa_core/zuraffa_core.dart';
import 'package:zorphy_annotation/zorphy_annotation.dart';

import 'fixtures.dart';

void main() {
  group('ZfaTypeRegistry', () {
    test('starts empty', () {
      final registry = ZfaTypeRegistry();
      expect(registry.typeNames, isEmpty);
      expect(registry.contains('Product'), isFalse);
      expect(registry.find('Product'), isNull);
    });

    test('seeds from an initial iterable keyed by typeName', () {
      final registry = ZfaTypeRegistry(<ZorphyEntityDescriptor>[
        ProductDescriptor.instance,
      ]);
      expect(registry.typeNames, <String>['Product']);
      expect(registry.contains('Product'), isTrue);
      expect(registry.find('Product'), same(ProductDescriptor.instance));
    });

    test('register adds a descriptor resolvable by name', () {
      final registry = ZfaTypeRegistry();
      registry.register(ProductDescriptor.instance);
      expect(registry.find('Product'), same(ProductDescriptor.instance));
      expect(registry.typeNames, <String>['Product']);
    });

    test('register replaces a descriptor already under the same name', () {
      final registry = ZfaTypeRegistry(<ZorphyEntityDescriptor>[
        ProductDescriptor.instance,
      ]);
      const replacement = ProductDescriptor();
      registry.register(replacement);
      expect(registry.find('Product'), same(replacement));
      expect(registry.typeNames, <String>['Product']);
    });

    test('require returns the descriptor when present', () {
      final registry = ZfaTypeRegistry(<ZorphyEntityDescriptor>[
        ProductDescriptor.instance,
      ]);
      expect(registry.require('Product'), same(ProductDescriptor.instance));
    });

    test('require throws a typed notFound failure when absent', () {
      final registry = ZfaTypeRegistry();
      expect(
        () => registry.require('Missing'),
        throwsA(
          isA<AppFailure>()
              .having((f) => f.code, 'code', 'registry.missing')
              .having((f) => f.message, 'message', contains('Missing')),
        ),
      );
    });

    test('typeNames is an unmodifiable snapshot', () {
      final registry = ZfaTypeRegistry(<ZorphyEntityDescriptor>[
        ProductDescriptor.instance,
      ]);
      expect(() => registry.typeNames.add('X'), throwsUnsupportedError);
    });
  });
}
