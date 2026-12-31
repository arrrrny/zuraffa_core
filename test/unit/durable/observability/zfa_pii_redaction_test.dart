import 'dart:io';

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

    test('hoists the non-alphanumeric RegExp out of the per-call hot loop', () {
      // The fix hoists the pattern to a top-level final (next to
      // _bearerPattern/_jwtPattern/_emailPattern); _normalizeKey must then
      // contain no RegExp( construction of its own. On the unfixed tree this
      // fails: the body constructs RegExp(r'[^a-z0-9]') on every call.
      final lines = File('lib/src/durable/observability/zfa_pii_redaction.dart')
          .readAsStringSync()
          .split('\n');
      final start = lines.indexWhere(
        (line) => line.startsWith('String _normalizeKey('),
      );
      expect(start, greaterThanOrEqualTo(0), reason: '_normalizeKey not found');
      final body = <String>[];
      for (var index = start + 1; index < lines.length; index++) {
        final line = lines[index];
        if (line.isEmpty) continue; // blank separator after the body
        if (!line.startsWith(' ')) break; // next top-level declaration
        body.add(line);
      }
      expect(
        body.join('\n').contains('RegExp('),
        isFalse,
        reason:
            '_normalizeKey must not construct RegExp per call; '
            'hoist the pattern to a top-level final',
      );
    });

    test('normalization keeps digits and strips every separator class', () {
      // Pins the exact pattern the hoist carries: `[^a-z0-9]`. Dropping the
      // `0-9` range would make `tok3n` normalize to `token` (sensitive),
      // and a widened/dropped class would flip the separator cases.
      expect(policy.isSensitiveKey('tok3n'), isFalse);
      expect(policy.isSensitiveKey('X-API_KEY2'), isTrue);
      expect(policy.isSensitiveKey('pass.word'), isTrue);
    });

    test('scrubs Basic auth credentials in plain strings', () {
      final redacted = policy.redact(<String, Object?>{
        'note': 'Authorization: Basic dXNlcjpwYXNz',
        'padded': 'Basic dXNlcjpwYXNz=',
        'other': 'keep me',
      });

      expect(redacted['note'], 'Authorization: Basic $zfaRedactedMarker');
      expect(redacted['padded'], 'Basic $zfaRedactedMarker');
      expect(redacted['other'], 'keep me');
    });

    test('scrubs URL query secrets while keeping non-secret parameters', () {
      final redacted = policy.redact(<String, Object?>{
        'url':
            'https://x/y?api_key=abc&ok=1&access_token=xyz&token=t1'
            '&secret=s1&password=p1',
      });

      final url = redacted['url']! as String;
      expect(url, contains('api_key=$zfaRedactedMarker'));
      expect(url, contains('access_token=$zfaRedactedMarker'));
      expect(url, contains('token=$zfaRedactedMarker'));
      expect(url, contains('secret=$zfaRedactedMarker'));
      expect(url, contains('password=$zfaRedactedMarker'));
      expect(url, contains('ok=1'));
      expect(url, isNot(contains('abc')));
      expect(url, isNot(contains('xyz')));
      expect(url, isNot(contains('t1')));
      expect(url, isNot(contains('s1')));
      expect(url, isNot(contains('p1')));
    });

    test(
      'rejects a Basic credential left in a plain string via assertRedacted',
      () {
        expect(
          () => policy.assertRedacted(<String, Object?>{
            'note': 'Authorization: Basic dXNlcjpwYXNz',
          }),
          throwsA(
            isA<StateError>().having(
              (error) => error.message,
              'message',
              contains('/note'),
            ),
          ),
        );
      },
    );

    test(
      'collapses a cyclic map/list to the marker instead of StackOverflowError',
      () {
        final cyc = <String, Object?>{};
        cyc['self'] = cyc;
        final redacted = policy.redact(<String, Object?>{'root': cyc});
        // fail closed: the cycle collapses to the marker at the cycle edge and
        // the result is finite; the unfixed tree overflows the stack.
        expect(_containsValue(redacted, zfaRedactedMarker), isTrue);

        final cycList = <Object?>[];
        cycList.add(cycList);
        final redactedList = policy.redact(<String, Object?>{'root': cycList});
        expect(_containsValue(redactedList, zfaRedactedMarker), isTrue);
      },
    );

    test('assertRedacted throws StateError on a cyclic payload instead of StackOverflowError', () {
      final cyc = <String, Object?>{};
      cyc['self'] = cyc;
      expect(
        () => policy.assertRedacted(<String, Object?>{'root': cyc}),
        throwsA(isA<StateError>()),
      );

      final cycList = <Object?>[];
      cycList.add(cycList);
      expect(
        () => policy.assertRedacted(<String, Object?>{'root': cycList}),
        throwsA(isA<StateError>()),
      );
    });

    test('collapses nesting past maxDepth to the marker in redact', () {
      Object? deep = <String, Object?>{
        'sentinel': 'unique-non-sensitive-value',
      };
      for (var i = 0; i < 80; i++) {
        deep = <String, Object?>{'n': deep};
      }
      final redacted = policy.redact(<String, Object?>{'root': deep});
      // past maxDepth the subtree collapses to the marker, so the deep
      // non-sensitive sentinel does not survive; the unfixed tree walks all
      // 80 levels and leaves it in place.
      expect(
        _containsValue(redacted['root'], 'unique-non-sensitive-value'),
        isFalse,
      );
    });

    test('assertRedacted throws StateError when nesting exceeds maxDepth', () {
      Object? deep = <String, Object?>{'leaf': 'value'};
      for (var i = 0; i < 80; i++) {
        deep = <String, Object?>{'n': deep};
      }
      // no sensitive key: the unfixed tree walks it fully and passes; the
      // fixed tree must throw at maxDepth instead.
      expect(
        () => policy.assertRedacted(<String, Object?>{'root': deep}),
        throwsA(isA<StateError>()),
      );
    });

    test(
      'negative control: already-redacted credentials pass assertRedacted',
      () {
        final redacted = policy.redact(<String, Object?>{
          'note': 'Authorization: Basic dXNlcjpwYXNz',
          'url': 'https://x/y?token=abc&ok=1',
          'message': 'reach me at a@b.co',
          'bearer': 'Bearer eyJhbGciOiJIUzI1NiJ9.eyJzdWIiOiIxIn0.sig',
        });
        expect(() => policy.assertRedacted(redacted), returnsNormally);
      },
    );

    test('assertRedacted enforces a caller-supplied redactedFields set', () {
      // a declared field holding a non-marker value throws
      expect(
        () => policy.assertRedacted(
          <String, Object?>{'taxId': '123-456'},
          redactedFields: <String>{'taxId'},
        ),
        throwsA(
          isA<StateError>().having(
            (error) => error.message,
            'message',
            contains('/taxId'),
          ),
        ),
      );
      // ...and passes when it holds the marker
      expect(
        () => policy.assertRedacted(
          <String, Object?>{'taxId': zfaRedactedMarker},
          redactedFields: <String>{'taxId'},
        ),
        returnsNormally,
      );
      // an undeclared, non-sensitive key is still not enforced
      expect(
        () => policy.assertRedacted(
          <String, Object?>{'amount': 5},
          redactedFields: <String>{'taxId'},
        ),
        returnsNormally,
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

/// Whether [node] (a finite redacted tree) contains [target] by value, cycling
/// safely: a cycle collapses to the marker, so the walk terminates.
bool _containsValue(Object? node, Object? target) =>
    _walkContains(node, target, <Object>{});

bool _walkContains(Object? node, Object? target, Set<Object> active) {
  if (node == target) return true;
  if (node is Map) {
    if (!active.add(node)) return false;
    try {
      for (final v in node.values) {
        if (_walkContains(v, target, active)) return true;
      }
    } finally {
      active.remove(node);
    }
  } else if (node is List) {
    if (!active.add(node)) return false;
    try {
      for (final e in node) {
        if (_walkContains(e, target, active)) return true;
      }
    } finally {
      active.remove(node);
    }
  }
  return false;
}
