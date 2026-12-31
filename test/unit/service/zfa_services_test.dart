import 'dart:async';

import 'package:test/test.dart';
import 'package:zuraffa_core/zuraffa_core.dart';

/// ZFC-020 — the Layer 3 self-host service vocabulary (the `Service -> Provider`
/// interfaces the Layer 2 factories consume).
///
/// The contracts are pure interfaces: a Layer 2 factory codes against them and a
/// host supplies the concrete provider. These tests pin the method shapes by
/// implementing each contract with a fake and exercising every member, so a
/// signature change is a deliberate edit here.
void main() {
  group('ClockService', () {
    test('now() and sleep() are the contract surface', () async {
      final clock = _FakeClock();
      expect(clock.now(), _epoch);
      await clock.sleep(const Duration(milliseconds: 1));
      expect(clock.slept, const Duration(milliseconds: 1));
    });
  });

  group('RandomIdService', () {
    test('nextId() is the contract surface', () {
      final ids = _FakeRandomId();
      expect(ids.nextId(), 'id-0');
      expect(ids.nextId(), 'id-1');
    });
  });

  group('CryptoHashService', () {
    test('sha256(bytes) is the contract surface', () {
      final hash = _FakeCryptoHash();
      expect(hash.sha256(<int>[1, 2, 3]), 'deadbeef');
      expect(hash.lastInput, <int>[1, 2, 3]);
    });
  });

  group('I18nService', () {
    test('the localization contract surface', () async {
      final i18n = _FakeI18n();
      expect(i18n.activeLocale, 'tr-TR');
      expect(i18n.defaultLocale, 'en');
      expect(i18n.t('greeting', <String, Object?>{'name': 'Ada'}), 'hi Ada');
      expect(i18n.lastKey, 'greeting');
      expect(i18n.lastParams, <String, Object?>{'name': 'Ada'});

      expect(i18n.fallbackChain, <String>['tr-TR', 'tr', 'en']);
      expect(i18n.resolve('greeting'), 'merhaba');
      expect(i18n.resolve('missing'), isNull);

      expect(
        i18n.plural('items', 2, <String, Object?>{'name': 'Ada'}),
        '2 items for Ada',
      );
      expect(i18n.pluralCount, 2);

      final updates = i18n.overlayUpdates;
      final applied = i18n.applyOverlay(<String, String>{'greeting': 'selam'});
      await expectLater(updates, emits(<String, String>{'greeting': 'selam'}));
      await applied;
      expect(i18n.catalog['greeting'], 'selam');
    });

    test('fallbackChainFor derives the deterministic BCP-47 chain', () {
      expect(
        I18nService.fallbackChainFor('zh-Hant-TW', defaultLocale: 'en'),
        <String>['zh-Hant-TW', 'zh-Hant', 'zh-TW', 'zh', 'en'],
      );
      expect(
        I18nService.fallbackChainFor('sr-Latn', defaultLocale: 'en'),
        <String>['sr-Latn', 'sr', 'en'],
      );
      expect(
        I18nService.fallbackChainFor('tr-TR', defaultLocale: 'en'),
        <String>['tr-TR', 'tr', 'en'],
      );
      expect(I18nService.fallbackChainFor('tr', defaultLocale: 'en'), <String>[
        'tr',
        'en',
      ]);
      expect(
        I18nService.fallbackChainFor('es-419', defaultLocale: 'en'),
        <String>['es-419', 'es', 'en'],
      );
    });

    test('fallbackChainFor collapses duplicates and skips absent steps', () {
      // The default already ends the chain: it is not repeated.
      expect(I18nService.fallbackChainFor('en', defaultLocale: 'en'), <String>[
        'en',
      ]);
      expect(
        I18nService.fallbackChainFor('en-US', defaultLocale: 'en'),
        <String>['en-US', 'en'],
      );
      // No default: the chain stops at the language.
      expect(I18nService.fallbackChainFor('zh-Hant-TW'), <String>[
        'zh-Hant-TW',
        'zh-Hant',
        'zh-TW',
        'zh',
      ]);
      // An empty locale yields only the default.
      expect(I18nService.fallbackChainFor(''), isEmpty);
      expect(I18nService.fallbackChainFor('', defaultLocale: 'en'), <String>[
        'en',
      ]);
    });

    test('fallbackChainFor drops extensions and variants after the prefix', () {
      // `u` is a singleton extension: nothing after it may become a region.
      expect(
        I18nService.fallbackChainFor('en-u-TR', defaultLocale: 'en'),
        <String>['en'],
      );
      expect(
        I18nService.fallbackChainFor('de-DE-1996', defaultLocale: 'en'),
        <String>['de-DE', 'de', 'en'],
      );
      // A leading empty language is not a language.
      expect(I18nService.fallbackChainFor('-TR', defaultLocale: 'en'), <String>[
        'en',
      ]);
    });

    test('fallbackChainFor reads script and region in either order', () {
      expect(
        I18nService.fallbackChainFor('zh-TW-Hant', defaultLocale: 'en'),
        <String>['zh-Hant-TW', 'zh-Hant', 'zh-TW', 'zh', 'en'],
      );
    });

    test('fallbackChainFor keeps the language-script step', () {
      // CLDR drops the region before the script: `zh-Hant` is the parent of
      // `zh-Hant-TW`, so a Traditional Chinese region never falls straight
      // from `zh-TW` to Simplified `zh`.
      expect(
        I18nService.fallbackChainFor('zh-Hant-TW', defaultLocale: 'en'),
        <String>['zh-Hant-TW', 'zh-Hant', 'zh-TW', 'zh', 'en'],
      );
      expect(
        I18nService.fallbackChainFor('zh-Hant-HK', defaultLocale: 'en'),
        <String>['zh-Hant-HK', 'zh-Hant', 'zh-HK', 'zh', 'en'],
      );
      expect(
        I18nService.fallbackChainFor('sr-Latn-RS', defaultLocale: 'en'),
        <String>['sr-Latn-RS', 'sr-Latn', 'sr-RS', 'sr', 'en'],
      );
    });

    test('fallbackChainFor normalizes underscore tags and subtag casing', () {
      expect(
        I18nService.fallbackChainFor('en_TR', defaultLocale: 'en_US'),
        <String>['en-TR', 'en', 'en-US'],
      );
      expect(
        I18nService.fallbackChainFor('zh_Hant_TW', defaultLocale: 'en'),
        <String>['zh-Hant-TW', 'zh-Hant', 'zh-TW', 'zh', 'en'],
      );
      expect(
        I18nService.fallbackChainFor('es_419', defaultLocale: 'en'),
        <String>['es-419', 'es', 'en'],
      );
      expect(I18nService.fallbackChainFor('ZH-hant-tw'), <String>[
        'zh-Hant-TW',
        'zh-Hant',
        'zh-TW',
        'zh',
      ]);
      // The default locale is normalized too, and a duplicate still collapses.
      expect(
        I18nService.fallbackChainFor('tr', defaultLocale: 'EN_us'),
        <String>['tr', 'en-US'],
      );
    });

    test('normalizeLocaleTag canonicalizes separators and subtag casing', () {
      expect(I18nService.normalizeLocaleTag('en_us'), 'en-US');
      expect(I18nService.normalizeLocaleTag('zh_hant_tw'), 'zh-Hant-TW');
      expect(I18nService.normalizeLocaleTag('ZH-HANT-TW'), 'zh-Hant-TW');
      expect(I18nService.normalizeLocaleTag('ES-419'), 'es-419');
      // An empty middle segment is dropped; a leading one means "no language".
      expect(I18nService.normalizeLocaleTag('en__US'), 'en-US');
      expect(I18nService.normalizeLocaleTag('-TR'), '-TR');
      expect(I18nService.normalizeLocaleTag('tr'), 'tr');
      expect(I18nService.normalizeLocaleTag(''), '');
    });

    test(
      'normalizeLocaleTag preserves extension and private-use subtag casing',
      () {
        // A one-letter subtag after the language is a singleton extension key
        // (`-u-`, `-t-`) or the private-use marker (`-x-`). Once seen, every
        // following subtag is extension/private-use content and is lower-cased:
        // `ca` is not a region and `test` is not a script.
        expect(
          I18nService.normalizeLocaleTag('en-u-ca-gregory'),
          'en-u-ca-gregory',
        );
        expect(I18nService.normalizeLocaleTag('en-x-test'), 'en-x-test');
        expect(
          I18nService.normalizeLocaleTag('en-US-u-nu-latn'),
          'en-US-u-nu-latn',
        );
        // A four-digit variant is not a singleton and keeps its region casing.
        expect(I18nService.normalizeLocaleTag('de-de-1996'), 'de-DE-1996');
        // Ordinary script/region casing is untouched by the singleton rule.
        expect(I18nService.normalizeLocaleTag('zh-Hant-TW'), 'zh-Hant-TW');
        expect(I18nService.normalizeLocaleTag('en-US'), 'en-US');
      },
    );

    test('pluralCategoryFor resolves the major language families', () {
      const cases = <(String, num, String)>[
        // Arabic: zero / one / two / few / many / other.
        ('ar', 0, 'zero'),
        ('ar', 1, 'one'),
        ('ar', 2, 'two'),
        ('ar', 3, 'few'),
        ('ar', 10, 'few'),
        ('ar', 11, 'many'),
        ('ar', 99, 'many'),
        ('ar', 100, 'other'),
        ('ar', 103, 'few'),
        // Hebrew: one / two / many (multiples of ten above ten) / other.
        ('he', 1, 'one'),
        ('he', 2, 'two'),
        ('he', 20, 'many'),
        ('he', 10, 'other'),
        ('he', 21, 'other'),
        ('he', 3, 'other'),
        ('he', 1.5, 'other'),
        // East Slavic (Russian, Ukrainian, Belarusian) and the South Slavic
        // languages whose integer rules are identical.
        ('ru', 1, 'one'),
        ('ru', 21, 'one'),
        ('ru', 2, 'few'),
        ('ru', 4, 'few'),
        ('ru', 22, 'few'),
        ('ru', 11, 'many'),
        ('ru', 12, 'many'),
        ('ru', 5, 'many'),
        ('ru', 25, 'many'),
        ('ru', 0, 'many'),
        ('ru', 111, 'many'),
        ('ru', 1.5, 'other'),
        // The absolute value is what CLDR classifies, and a whole double is
        // an integer count.
        ('ru', -2, 'few'),
        ('ru', 2.0, 'few'),
        ('uk', 1, 'one'),
        ('uk', 3, 'few'),
        ('uk', 7, 'many'),
        ('be', 2, 'few'),
        ('sr', 1, 'one'),
        ('sr', 2, 'few'),
        ('sr', 4, 'few'),
        ('sr', 5, 'other'),
        ('sr', 12, 'other'),
        ('sr', 13, 'other'),
        ('sr', 14, 'other'),
        ('sr', 1.5, 'other'),
        ('hr', 3, 'few'),
        ('bs', 11, 'other'),
        // Polish: one / few / many / other.
        ('pl', 1, 'one'),
        ('pl', 2, 'few'),
        ('pl', 4, 'few'),
        ('pl', 22, 'few'),
        ('pl', 12, 'many'),
        ('pl', 5, 'many'),
        ('pl', 0, 'many'),
        ('pl', 112, 'many'),
        ('pl', 1.5, 'other'),
        // Czech and Slovak: one / few / many (fractions) / other.
        ('cs', 1, 'one'),
        ('cs', 3, 'few'),
        ('cs', 4, 'few'),
        ('cs', 5, 'other'),
        ('cs', 1.5, 'many'),
        ('sk', 2, 'few'),
        // Slovenian: one / two / few / other.
        ('sl', 1, 'one'),
        ('sl', 101, 'one'),
        ('sl', 2, 'two'),
        ('sl', 102, 'two'),
        ('sl', 3, 'few'),
        ('sl', 4, 'few'),
        ('sl', 104, 'few'),
        ('sl', 5, 'other'),
        ('sl', 1.5, 'few'),
        // Baltic: Lithuanian and Latvian.
        ('lt', 1, 'one'),
        ('lt', 21, 'one'),
        ('lt', 2, 'few'),
        ('lt', 9, 'few'),
        ('lt', 11, 'other'),
        ('lt', 19, 'other'),
        ('lt', 10, 'other'),
        ('lt', 1.5, 'many'),
        ('lv', 0, 'zero'),
        ('lv', 10, 'zero'),
        ('lv', 11, 'zero'),
        ('lv', 12, 'zero'),
        ('lv', 19, 'zero'),
        ('lv', 1, 'one'),
        ('lv', 21, 'one'),
        ('lv', 2, 'other'),
        // Celtic: Irish and Welsh.
        ('ga', 1, 'one'),
        ('ga', 2, 'two'),
        ('ga', 3, 'few'),
        ('ga', 6, 'few'),
        ('ga', 7, 'many'),
        ('ga', 10, 'many'),
        ('ga', 11, 'other'),
        ('cy', 0, 'zero'),
        ('cy', 1, 'one'),
        ('cy', 2, 'two'),
        ('cy', 3, 'few'),
        ('cy', 6, 'many'),
        ('cy', 4, 'other'),
        // Romance: French, Romanian, Spanish and Portuguese (both variants).
        ('fr', 0, 'one'),
        ('fr', 1, 'one'),
        ('fr', 1.5, 'one'),
        ('fr', 2, 'other'),
        ('fr', 1000000, 'many'),
        ('fr', 2000000, 'many'),
        ('fr', 1000000.5, 'other'),
        ('ro', 1, 'one'),
        ('ro', 0, 'few'),
        ('ro', 2, 'few'),
        ('ro', 19, 'few'),
        ('ro', 1.5, 'few'),
        ('ro', 101, 'other'),
        ('ro', 120, 'other'),
        ('es', 1, 'one'),
        ('es', 2, 'other'),
        ('es', 0, 'other'),
        ('es', 1000000, 'many'),
        ('es', 1000000.5, 'other'),
        ('pt', 0, 'one'),
        ('pt', 1, 'one'),
        ('pt', 2, 'other'),
        ('pt', 1000000, 'many'),
        ('pt_PT', 0, 'other'),
        ('pt_PT', 1, 'one'),
        ('pt_PT', 1000000, 'many'),
        // CJK: a single "other" category.
        ('zh', 1, 'other'),
        ('zh_Hant_TW', 1, 'other'),
        ('ja', 1, 'other'),
        ('ko', 1, 'other'),
        ('th', 1, 'other'),
        ('vi', 1, 'other'),
        ('id', 1, 'other'),
        ('ms', 1, 'other'),
        // Turkic: one only for exactly one.
        ('tr', 1, 'one'),
        ('tr', 2, 'other'),
        ('az', 1, 'one'),
        ('kk', 1, 'one'),
        ('uz', 1, 'one'),
        // Hindi-Urdu.
        ('hi', 0, 'one'),
        ('hi', 1, 'one'),
        ('hi', 2, 'other'),
        // The one/other default (English and the unlisted languages).
        ('en', 1, 'one'),
        ('en', -1, 'one'),
        ('en', 2, 'other'),
        ('en', 1.5, 'other'),
        // A fractional count in exponent notation expands to its plain
        // decimal form before the fraction digits are read.
        ('en', 5e-7, 'other'),
        ('en', 1.5e-10, 'other'),
        // A non-finite count is never one/two/few/many.
        ('en', double.nan, 'other'),
        ('en', double.infinity, 'other'),
        ('en', double.negativeInfinity, 'other'),
        ('de', 1, 'one'),
      ];
      for (final (String locale, num count, String expected) in cases) {
        expect(
          I18nService.pluralCategoryFor(locale, count),
          expected,
          reason: '$locale $count',
        );
      }
    });

    test('pluralCategoryFor keeps fractions out of integer ranges', () {
      const cases = <(String, num, String)>[
        // Arabic: the 3-10 / 11-99 rules are integer ranges.
        ('ar', 1.5, 'other'),
        ('ar', 3.5, 'other'),
        ('ar', 11.5, 'other'),
        ('ar', 103.5, 'other'),
        // Latvian: zero (0 mod 10, 11-19 mod 100) and one are integers.
        ('lv', 1.5, 'other'),
        ('lv', 3.5, 'other'),
        ('lv', 11.5, 'other'),
        ('lv', 103.5, 'other'),
        // Lithuanian: a visible fraction is `many`.
        ('lt', 1.5, 'many'),
        ('lt', 3.5, 'many'),
        ('lt', 11.5, 'many'),
        ('lt', 103.5, 'many'),
        // Irish and Welsh: no integer category matches a fraction.
        ('ga', 1.5, 'other'),
        ('ga', 3.5, 'other'),
        ('ga', 11.5, 'other'),
        ('ga', 103.5, 'other'),
        ('cy', 1.5, 'other'),
        ('cy', 3.5, 'other'),
        ('cy', 11.5, 'other'),
        ('cy', 103.5, 'other'),
        // Romanian: every fraction is `few`.
        ('ro', 1.5, 'few'),
        ('ro', 3.5, 'few'),
        ('ro', 11.5, 'few'),
        ('ro', 103.5, 'few'),
      ];
      for (final (String locale, num count, String expected) in cases) {
        expect(
          I18nService.pluralCategoryFor(locale, count),
          expected,
          reason: '$locale $count',
        );
      }
    });

    test('pluralCategoryFor treats huge whole doubles and minInt64 as exact integers', () {
      // 2^53 is the first whole double past the integer-exact range and
      // 2^63-1 the largest int64; everything past that only BigInt arithmetic
      // can classify, and minInt64 overflows .abs(). Each value is a whole
      // number (v = f = 0), so the category follows its residues.
      const minInt64 = -9223372036854775807 - 1;
      final cases = <(String, num, String)>[
        // int64 boundaries.
        ('ru', 9007199254740992.0, 'few'), // 2^53: whole, mod100 = 92
        ('ru', 9223372036854775807, 'many'), // maxInt64: whole, mod100 = 7
        // Above int64: huge whole doubles.
        ('ru', 1e19, 'many'), // 10^19, mod100 = 0
        ('ru', 1e21, 'many'), // 10^21, mod100 = 0
        ('pl', 1e21, 'many'), // mod10 = 0
        ('ar', 1e21, 'other'), // mod100 = 0
        ('fr', 1e21, 'many'), // whole million -> many
        ('es', 1e21, 'many'),
        ('he', 1e21, 'many'), // multiple of ten above ten
        ('lv', 1e21, 'zero'), // ends in 0
        ('sl', 1e21, 'other'),
        ('lt', 1e21, 'other'),
        ('cs', 1e21, 'other'),
        ('tr', 1e21, 'other'),
        ('hi', 1e21, 'other'),
        ('en', 1e19, 'other'),
        ('en', 1e21, 'other'),
        // minInt64: 2^63, mod100 = 8.
        ('ru', minInt64, 'many'), // mod10 = 8, not 2-4
        ('ar', minInt64, 'few'), // mod100 = 8 -> 3-10
        ('fr', minInt64, 'other'), // not a whole million, not 0/1
        ('es', minInt64, 'other'),
        ('he', minInt64, 'other'), // mod10 = 8, not a multiple of ten
        ('lv', minInt64, 'other'), // ends in 8
      ];
      for (final (String locale, num count, String expected) in cases) {
        expect(
          I18nService.pluralCategoryFor(locale, count),
          expected,
          reason: '$locale $count',
        );
      }
    });
  });

  group('SessionService', () {
    test('read / write / clear are the contract surface', () {
      final session = _FakeSession();
      session.write('theme', 'dark');
      expect(session.read('theme'), 'dark');
      expect(session.read('missing'), isNull);
      session.clear();
      expect(session.read('theme'), isNull);
    });
  });

  group('SecureCredentialService', () {
    test('read / write / delete are the async contract surface', () async {
      final credentials = _FakeSecureCredentials();
      expect((await credentials.read('token')).valueOrNull, isNull);
      expect((await credentials.write('token', 'secret')).isOk, isTrue);
      expect((await credentials.read('token')).valueOrNull, 'secret');
      expect((await credentials.delete('token')).isOk, isTrue);
      expect((await credentials.read('token')).valueOrNull, isNull);
      expect(
        (await credentials.delete('token')).isOk,
        isTrue,
        reason: 'deleting an absent key is a no-op success',
      );
    });
  });

  group('IdempotencyOwnerService', () {
    test('ownerId is the contract surface', () {
      final owner = _FakeIdempotencyOwner();
      expect(owner.ownerId, 'host-1-boot');
    });
  });

  group('SchedulerService', () {
    test('schedule / tick are the contract surface', () async {
      final scheduler = _FakeScheduler();
      var fired = 0;
      final cancellation = scheduler.schedule(
        const Duration(milliseconds: 5),
        () => fired++,
      );
      expect(cancellation, isA<ZfaCancellation>());
      scheduler.elapse(const Duration(milliseconds: 4));
      expect(fired, 0, reason: 'the delay has not elapsed yet');
      scheduler.elapse(const Duration(milliseconds: 1));
      expect(fired, 1);
      scheduler.elapse(const Duration(milliseconds: 5));
      expect(fired, 1, reason: 'a scheduled callback fires once');

      final cancelled = scheduler.schedule(
        const Duration(milliseconds: 1),
        () => fired++,
      );
      cancelled.cancel();
      scheduler.elapse(const Duration(milliseconds: 1));
      expect(fired, 1, reason: 'a cancelled schedule never fires');

      var lateFired = 0;
      final late = scheduler.schedule(
        const Duration(milliseconds: 5),
        () => lateFired++,
      );
      scheduler.elapse(const Duration(milliseconds: 1));
      expect(
        lateFired,
        0,
        reason: 'the delay is relative to the schedule time, not to t=0',
      );
      scheduler.elapse(const Duration(milliseconds: 4));
      expect(lateFired, 1);
      late.cancel();

      expect(
        await scheduler.tick(const Duration(milliseconds: 1)).first,
        _epoch,
      );
    });
  });

  group('TelemetrySinkService', () {
    test('record / flush are the contract surface', () async {
      final sink = _FakeTelemetrySink();
      final record = TelemetryRecord.fromTrusted(
        name: 'http.request',
        timestamp: _epoch,
        severity: TelemetrySeverity.info,
        attributes: <String, Object?>{'status': 200},
        traceId: 'trace-1',
      );
      sink.record(record);
      expect(sink.recorded, <TelemetryRecord>[record]);

      final live = ZfaContext.root();
      expect((await sink.flush(context: live)).isOk, isTrue);
      expect(sink.lastContext, same(live));

      final cancelled = ZfaContext.root(
        cancellation: CancellationToken()..cancel(),
      );
      expect((await sink.flush(context: cancelled)).isErr, isTrue);
      expect(sink.lastContext, same(cancelled));
    });
  });

  group('KeyValueStore', () {
    test('read / write / watch are the contract surface', () async {
      final store = _FakeKeyValueStore();
      final missing = await store.read('missing');
      expect(missing.isOk, isTrue);
      expect(missing.valueOrNull, isNull);

      final written = await store.write('theme', 'dark');
      expect(written.isOk, isTrue);
      expect((await store.read('theme')).valueOrNull, 'dark');
      final theme = store.watch('theme');
      expect(theme.value, 'dark');
      expect(identical(store.watch('theme'), theme), isTrue);

      final locale = store.watch('locale');
      expect(identical(locale, theme), isFalse);
      await store.write('locale', 'en');
      expect(locale.value, 'en');
      expect(
        theme.value,
        'dark',
        reason: 'a write to one key does not signal another key',
      );
    });
  });

  group('RemovableKeyValueStore', () {
    test(
      'delete removes a present key and is a no-op Ok when absent',
      () async {
        final store = _FakeRemovableKeyValueStore();
        await store.write('theme', 'dark');

        final deleted = await store.delete('theme');
        // Result<void, ...> has no payload to unwrap: assert the Ok and the
        // absence of an error (the #719 lesson: valueOrNull on a void result
        // is void, not a value).
        expect(deleted.isOk, isTrue);
        expect(deleted.errorOrNull, isNull);
        expect((await store.read('theme')).valueOrNull, isNull);

        final again = await store.delete('theme');
        expect(
          again.isOk,
          isTrue,
          reason: 'deleting an absent key is a no-op Ok',
        );
        expect((await store.read('theme')).valueOrNull, isNull);
      },
    );

    test('keys() returns every stored key as an unmodifiable snapshot', () async {
      final store = _FakeRemovableKeyValueStore();
      await store.write('theme', 'dark');
      await store.write('locale', 'en');

      final keys = (await store.keys()).valueOrNull!;
      expect(keys, containsAll(<String>['theme', 'locale']));
      // Unmodifiable: the snapshot cannot be mutated through the returned list.
      expect(() => keys.add('injected'), throwsUnsupportedError);
      expect(() => keys.clear(), throwsUnsupportedError);

      // Snapshot: a later write does not leak into the previously returned
      // list, and a fresh keys() observes it.
      await store.write('later', 1);
      expect(keys, isNot(contains('later')));
      expect((await store.keys()).valueOrNull, contains('later'));
    });

    test('it extends KeyValueStore: read/write/watch stay available through the base', () async {
      final store = _FakeRemovableKeyValueStore();
      await store.write('theme', 'dark');

      final asKeyValueStore = store as KeyValueStore;
      expect((await asKeyValueStore.read('theme')).valueOrNull, 'dark');
      expect(asKeyValueStore.watch('theme').value, 'dark');
      // delete via the removable sub-interface, then read through the base.
      final deleted = await store.delete('theme');
      // Result<void, ...> has no payload: assert Ok and no error (#719).
      expect(deleted.isOk, isTrue);
      expect(deleted.errorOrNull, isNull);
      expect((await asKeyValueStore.read('theme')).valueOrNull, isNull);
    });
  });

  group('KeyValueStore negative control', () {
    test(
      'a KeyValueStore-only implementer compiles and passes unchanged',
      () async {
        final store = _KeyValueStoreOnlyFake();
        final written = await store.write('k', 'v');
        // Result<void, ...> has no payload: assert Ok and no error (#719).
        expect(written.isOk, isTrue);
        expect(written.errorOrNull, isNull);
        expect((await store.read('k')).valueOrNull, 'v');

        // The new interface is opt-in: an existing KeyValueStore implementer
        // stays a KeyValueStore and is not forced to implement delete/keys.
        expect(store is RemovableKeyValueStore, isFalse);
      },
    );
  });
}

final _epoch = DateTime.fromMillisecondsSinceEpoch(0);

final class _FakeClock implements ClockService {
  Duration? slept;

  @override
  DateTime now() => _epoch;

  @override
  Future<void> sleep(Duration duration) async => slept = duration;
}

final class _FakeRandomId implements RandomIdService {
  int _n = 0;

  @override
  String nextId() => 'id-${_n++}';
}

final class _FakeCryptoHash implements CryptoHashService {
  List<int>? lastInput;

  @override
  String sha256(List<int> bytes) {
    lastInput = bytes;
    return 'deadbeef';
  }
}

final class _FakeI18n implements I18nService {
  final Map<String, String> catalog = <String, String>{'greeting': 'merhaba'};
  final StreamController<Map<String, String>> _overlays =
      StreamController<Map<String, String>>();

  String? lastKey;
  Map<String, Object?>? lastParams;
  num? pluralCount;

  @override
  String get activeLocale => 'tr-TR';

  @override
  String get defaultLocale => 'en';

  @override
  List<String> get fallbackChain => <String>[activeLocale, 'tr', defaultLocale];

  @override
  String t(String key, [Map<String, Object?>? params]) {
    lastKey = key;
    lastParams = params;
    return 'hi ${params?['name']}';
  }

  @override
  String? resolve(String key) => catalog[key];

  @override
  String plural(String key, num count, [Map<String, Object?>? params]) {
    pluralCount = count;
    return '$count items for ${params?['name']}';
  }

  @override
  Future<void> applyOverlay(Map<String, String> messages) async {
    catalog.addAll(messages);
    _overlays.add(messages);
  }

  @override
  Stream<Map<String, String>> get overlayUpdates => _overlays.stream;
}

final class _FakeSession implements SessionService {
  final Map<String, Object?> _data = <String, Object?>{};

  @override
  Object? read(String key) => _data[key];

  @override
  void write(String key, Object? value) => _data[key] = value;

  @override
  void clear() => _data.clear();
}

final class _FakeSecureCredentials implements SecureCredentialService {
  final Map<String, String> _secrets = <String, String>{};

  @override
  Future<Result<String?, AppFailure>> read(String key) async =>
      Result<String?, AppFailure>.ok(_secrets[key]);

  @override
  Future<Result<void, AppFailure>> write(String key, String secret) async {
    _secrets[key] = secret;
    return Result<void, AppFailure>.ok(null);
  }

  @override
  Future<Result<void, AppFailure>> delete(String key) async {
    _secrets.remove(key);
    return Result<void, AppFailure>.ok(null);
  }
}

final class _FakeIdempotencyOwner implements IdempotencyOwnerService {
  @override
  String get ownerId => 'host-1-boot';
}

/// A manual scheduler: time only moves through [elapse], so the test is
/// deterministic and never waits on a real timer.
final class _FakeScheduler implements SchedulerService {
  final List<(Duration, void Function(), CancellationToken)> _pending =
      <(Duration, void Function(), CancellationToken)>[];
  Duration _elapsed = Duration.zero;

  @override
  ZfaCancellation schedule(Duration delay, void Function() fire) {
    final token = CancellationToken();
    // Due at `now + delay`: a callback scheduled after the clock advanced
    // must not fire on the next elapse just because `delay <= elapsed`.
    _pending.add((_elapsed + delay, fire, token));
    return token;
  }

  /// Advances the fake clock by [by], firing every due, uncancelled callback.
  void elapse(Duration by) {
    _elapsed += by;
    for (final (dueAt, fire, token) in List.of(_pending)) {
      if (!token.isCancelled && dueAt <= _elapsed) {
        _pending.remove((dueAt, fire, token));
        fire();
      }
    }
  }

  @override
  Stream<DateTime> tick(Duration period) => Stream<DateTime>.value(_epoch);
}

final class _FakeTelemetrySink implements TelemetrySinkService {
  final List<TelemetryRecord> recorded = <TelemetryRecord>[];
  ZfaContext? lastContext;

  @override
  void record(TelemetryRecord record) => recorded.add(record);

  @override
  Future<Result<void, AppFailure>> flush({required ZfaContext context}) async {
    lastContext = context;
    final failure = context.abortFailure;
    return failure == null
        ? Result<void, AppFailure>.ok(null)
        : Result<void, AppFailure>.err(failure);
  }
}

final class _FakeKeyValueStore implements KeyValueStore {
  final Map<String, Object?> _data = <String, Object?>{};
  final Map<String, ZfaSignal<Object?>> _watched =
      <String, ZfaSignal<Object?>>{};

  @override
  Future<Result<Object?, AppFailure>> read(String key) async =>
      Result<Object?, AppFailure>.ok(_data[key]);

  @override
  Future<Result<void, AppFailure>> write(String key, Object? value) async {
    _data[key] = value;
    _watched.putIfAbsent(key, () => ZfaSignal<Object?>(this, value)).value =
        value;
    return Result<void, AppFailure>.ok(null);
  }

  @override
  ZfaSignal<Object?> watch(String key) =>
      _watched.putIfAbsent(key, () => ZfaSignal<Object?>(this, _data[key]));
}

/// A test double implementing the optional [RemovableKeyValueStore] extension:
/// delete removes a key (a no-op Ok when absent) and keys() returns an
/// unmodifiable snapshot of the currently stored keys.
final class _FakeRemovableKeyValueStore implements RemovableKeyValueStore {
  final Map<String, Object?> _data = <String, Object?>{};
  final Map<String, ZfaSignal<Object?>> _watched =
      <String, ZfaSignal<Object?>>{};

  @override
  Future<Result<Object?, AppFailure>> read(String key) async =>
      Result<Object?, AppFailure>.ok(_data[key]);

  @override
  Future<Result<void, AppFailure>> write(String key, Object? value) async {
    _data[key] = value;
    _watched.putIfAbsent(key, () => ZfaSignal<Object?>(this, value)).value =
        value;
    return Result<void, AppFailure>.ok(null);
  }

  @override
  ZfaSignal<Object?> watch(String key) =>
      _watched.putIfAbsent(key, () => ZfaSignal<Object?>(this, _data[key]));

  @override
  Future<Result<void, AppFailure>> delete(String key) async {
    _data.remove(key);
    return Result<void, AppFailure>.ok(null);
  }

  @override
  Future<Result<List<String>, AppFailure>> keys() async =>
      Result<List<String>, AppFailure>.ok(
        List<String>.unmodifiable(_data.keys.toList(growable: false)),
      );
}

/// The negative control: implements [KeyValueStore] only — the pre-existing
/// shape must keep compiling and passing without the new methods.
final class _KeyValueStoreOnlyFake implements KeyValueStore {
  final Map<String, Object?> _data = <String, Object?>{};
  final Map<String, ZfaSignal<Object?>> _watched =
      <String, ZfaSignal<Object?>>{};

  @override
  Future<Result<Object?, AppFailure>> read(String key) async =>
      Result<Object?, AppFailure>.ok(_data[key]);

  @override
  Future<Result<void, AppFailure>> write(String key, Object? value) async {
    _data[key] = value;
    _watched.putIfAbsent(key, () => ZfaSignal<Object?>(this, value)).value =
        value;
    return Result<void, AppFailure>.ok(null);
  }

  @override
  ZfaSignal<Object?> watch(String key) =>
      _watched.putIfAbsent(key, () => ZfaSignal<Object?>(this, _data[key]));
}
