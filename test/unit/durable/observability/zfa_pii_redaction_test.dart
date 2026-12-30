import 'package:test/test.dart';
import 'package:zuraffa_core/durable.dart';

void main() {
  group('ZfaPiiRedactionPolicy', () {
    const policy = ZfaPiiRedactionPolicy();

    test('redacts sensitive keys regardless of case or separators', () {
      final redacted = policy.redact(<String, Object?>{
        'Authorization': 'Bearer live-token',
        'x-api-key': 'key-123',
        'refresh_token': 'refresh-123',
        'userEmail': 'person@example.com',
        'amount': 42,
        'sku': 'sku-1',
      });

      expect(redacted['Authorization'], zfaRedactedMarker);
      expect(redacted['x-api-key'], zfaRedactedMarker);
      expect(redacted['refresh_token'], zfaRedactedMarker);
      expect(redacted['userEmail'], zfaRedactedMarker);
      expect(redacted['amount'], 42);
      expect(redacted['sku'], 'sku-1');
    });

    test('redacts nested maps and list elements', () {
      final redacted = policy.redact(<String, Object?>{
        'payload': <String, Object?>{'password': 'hunter2', 'safe': 'kept'},
        'items': <Object?>[
          <String, Object?>{'cardNumber': '4111111111111111', 'sku': 's1'},
          'plain',
        ],
      });

      final payload = redacted['payload']! as Map<String, Object?>;
      expect(payload['password'], zfaRedactedMarker);
      expect(payload['safe'], 'kept');
      final items = redacted['items']! as List<Object?>;
      expect(
        (items[0]! as Map<String, Object?>)['cardNumber'],
        zfaRedactedMarker,
      );
      expect((items[0]! as Map<String, Object?>)['sku'], 's1');
      expect(items[1], 'plain');
    });

    test('redacts an explicitly declared field name', () {
      final redacted = policy.redact(
        <String, Object?>{'account': '123-456', 'balance': 10},
        redactedFields: <String>{'account'},
      );

      expect(redacted['account'], zfaRedactedMarker);
      expect(redacted['balance'], 10);
    });

    test('withRedactedFields returns a new policy and leaves the old one', () {
      final typed = policy.withRedactedFields('ChargeIntent', <String>{
        'amount',
      });

      expect(typed.redactedFieldsFor('ChargeIntent'), <String>{'amount'});
      expect(policy.redactedFieldsFor('ChargeIntent'), isEmpty);
      expect(
        typed.redact(<String, Object?>{
          'amount': 5,
        }, redactedFields: typed.redactedFieldsFor('ChargeIntent'))['amount'],
        zfaRedactedMarker,
      );
    });

    test('a custom fragment set replaces the defaults', () {
      const custom = ZfaPiiRedactionPolicy(
        sensitiveKeyFragments: <String>{'shipping'},
      );

      expect(custom.isSensitiveKey('shippingAddress'), isTrue);
      expect(custom.isSensitiveKey('token'), isFalse);
    });

    test('default fragments cover the documented families', () {
      for (final key in <String>[
        'token',
        'secret',
        'password',
        'cookie',
        'credential',
        'apiKey',
        'privateKey',
        'email',
        'phone',
        'iban',
        'cardNumber',
        'ssn',
        'passport',
        'session',
      ]) {
        expect(policy.isSensitiveKey(key), isTrue, reason: key);
      }
      expect(policy.isSensitiveKey('amount'), isFalse);
      expect(policy.isSensitiveKey('traceId'), isFalse);
    });

    test('scrubs token, jwt and email shapes inside ordinary strings', () {
      final redacted = policy.redact(<String, Object?>{
        'message':
            'sent Bearer abc.def to person@example.com with '
            'eyJhbGciOiJIUzI1NiJ9.eyJzdWIiOiIxIn0.signature',
      });

      final message = redacted['message']! as String;
      expect(message, contains('Bearer $zfaRedactedMarker'));
      expect(message, contains(zfaRedactedMarker));
      expect(message, isNot(contains('abc.def')));
      expect(message, isNot(contains('person@example.com')));
      expect(
        message,
        isNot(contains('eyJhbGciOiJIUzI1NiJ9.eyJzdWIiOiIxIn0.signature')),
      );
    });

    test('scrubs every character class of the credential shapes', () {
      final redacted = policy.redact(<String, Object?>{
        'note': 'Bearer AQq5/-',
        'detail': 'eyJab-cd.ef5-g.hiQ5-j',
        'contact': 'Q5+.z-9@Q5-ex.example.Qz',
        'contactExtra': 'Q5+.z&9@Q5-ex.example.Qz',
      });

      expect(redacted['note'], 'Bearer $zfaRedactedMarker');
      expect(redacted['detail'], zfaRedactedMarker);
      expect(redacted['contact'], zfaRedactedMarker);
      expect(redacted['contactExtra'], 'Q5+.z&$zfaRedactedMarker');
    });

    test('normalizes separators out of keys before matching', () {
      expect(policy.isSensitiveKey('to+ken'), isTrue);
      expect(policy.isSensitiveKey('X_API_KEY'), isTrue);
    });

    test('leaves non-string scalars and null untouched', () {
      final redacted = policy.redact(<String, Object?>{
        'count': 3,
        'ratio': 0.5,
        'enabled': true,
        'missing': null,
      });

      expect(redacted, <String, Object?>{
        'count': 3,
        'ratio': 0.5,
        'enabled': true,
        'missing': null,
      });
    });

    test('assertRedacted accepts a redacted payload', () {
      final redacted = policy.redact(<String, Object?>{
        'token': 'abc',
        'nested': <String, Object?>{'password': 'p'},
        'items': <Object?>[
          <String, Object?>{'secret': 's'},
        ],
        'message': 'reach me at a@b.co',
      });

      expect(() => policy.assertRedacted(redacted), returnsNormally);
      expect(() => policy.assertRedacted(<String, Object?>{}), returnsNormally);
    });

    test('assertRedacted names an unredacted sensitive key', () {
      expect(
        () => policy.assertRedacted(<String, Object?>{'token': 'abc'}),
        throwsA(
          isA<StateError>().having(
            (error) => error.message,
            'message',
            contains('/token'),
          ),
        ),
      );
    });

    test('assertRedacted walks nested maps and lists', () {
      expect(
        () => policy.assertRedacted(<String, Object?>{
          'nested': <String, Object?>{'password': 'p'},
        }),
        throwsA(
          isA<StateError>().having(
            (error) => error.message,
            'message',
            contains('/nested/password'),
          ),
        ),
      );
      expect(
        () => policy.assertRedacted(<String, Object?>{
          'items': <Object?>[
            <String, Object?>{'secret': 's'},
          ],
        }),
        throwsA(
          isA<StateError>().having(
            (error) => error.message,
            'message',
            contains('/items/0/secret'),
          ),
        ),
      );
    });

    test('assertRedacted honours redactedFields inside lists', () {
      // A declared-but-non-sensitive key inside a list must still be held to
      // the redactedFields standard through the List branch of _assertValue.
      // (The review snippet's 'customSecret' is sensitive by the default
      // 'secret' fragment, so it would not kill the mutant; 'customField'
      // carries no sensitive fragment and does.)
      expect(
        () => policy.assertRedacted(
          <String, Object?>{
            'items': <Object?>[
              {'customField': 'x'},
            ],
          },
          redactedFields: <String>{'customField'},
        ),
        throwsA(
          isA<StateError>().having(
            (error) => error.message,
            'message',
            contains('/items/0/customField'),
          ),
        ),
      );
    });

    test('assertRedacted rejects a sensitive value left in a plain string', () {
      expect(
        () => policy.assertRedacted(<String, Object?>{
          'message': 'Bearer abc.def',
        }),
        throwsA(
          isA<StateError>().having(
            (error) => error.message,
            'message',
            contains('/message'),
          ),
        ),
      );
    });

    test('assertRedacted rejects a jwt left in a plain string', () {
      expect(
        () => policy.assertRedacted(<String, Object?>{
          'message': 'eyJab-cd.ef5-g.hiQ5-j',
        }),
        throwsA(
          isA<StateError>().having(
            (error) => error.message,
            'message',
            contains('credential-shaped value at /message'),
          ),
        ),
      );
    });

    test('assertRedacted honours a caller-supplied path prefix', () {
      expect(
        () => policy.assertRedacted(<String, Object?>{
          'token': 'abc',
        }, path: '/bundle'),
        throwsA(
          isA<StateError>().having(
            (error) => error.message,
            'message',
            contains('/bundle/token'),
          ),
        ),
      );
    });

    test('assertRedacted honours a caller-supplied redactedFields', () {
      // A field the caller declared redacted but did not redact is a
      // violation, exactly like a sensitive key.
      expect(
        () => policy.assertRedacted(
          <String, Object?>{'customSecret': 'x'},
          redactedFields: <String>{'customSecret'},
        ),
        throwsA(
          isA<StateError>().having(
            (error) => error.message,
            'message',
            contains('/customSecret'),
          ),
        ),
      );
      // An undeclared, non-sensitive key still passes.
      expect(
        () => policy.assertRedacted(
          <String, Object?>{'amount': 1},
          redactedFields: <String>{'customSecret'},
        ),
        returnsNormally,
      );
    });

    test('assertRedacted escapes RFC 6901 pointer tokens in keys', () {
      // A declared field whose key carries `~`/`/` formats as `/a~1b~0c`.
      expect(
        () => policy.assertRedacted(
          <String, Object?>{'a/b~c': 'x'},
          redactedFields: <String>{'a/b~c'},
        ),
        throwsA(
          isA<StateError>().having(
            (error) => error.message,
            'message',
            contains('/a~1b~0c'),
          ),
        ),
      );
      // A sensitive key with `~`/`/` escapes even without redactedFields.
      expect(
        () => policy.assertRedacted(<String, Object?>{'x/y~token': 'x'}),
        throwsA(
          isA<StateError>().having(
            (error) => error.message,
            'message',
            contains('/x~1y~0token'),
          ),
        ),
      );
      // Nested keys escape too.
      expect(
        () => policy.assertRedacted(
          <String, Object?>{
            'nested': <String, Object?>{'a/b~c': 'x'},
          },
          redactedFields: <String>{'a/b~c'},
        ),
        throwsA(
          isA<StateError>().having(
            (error) => error.message,
            'message',
            contains('/nested/a~1b~0c'),
          ),
        ),
      );
    });
  });
}
