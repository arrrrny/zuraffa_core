import 'package:logging/logging.dart';
import 'package:test/test.dart';
import 'package:zuraffa_core/zuraffa_core.dart';
import 'package:zorphy_annotation/zorphy_annotation.dart';

/// ZFC-017 ledger row 5 — the kill set that lets `app_failure.zorphy.dart`
/// enter `mutation-scope.xml`.
///
/// This is the largest single mutation surface in the kernel (753 of the 1400
/// mutants the rule set finds). The union's eleven variants share one generated
/// shape, so the pins are driven from a table. Every assertion below is a value
/// a consumer of `AppFailure` may depend on — the wire key set, the JSON-Pointer
/// of each field, the boundary-violation text, the mock-seeder constants, the
/// `copyWith` sentinel semantics — which is what kills the mutants instead of
/// excluding them.
const Map<String, String> _variants = <String, String>{
  'network_failure': 'NetworkFailure',
  'rate_limit_failure': 'RateLimitFailure',
  'timeout_failure': 'TimeoutFailure',
  'boundary_violation_failure': 'BoundaryViolationFailure',
  'cancelled_failure': 'CancelledFailure',
  'interrupted_failure': 'InterruptedFailure',
  'conflict_failure': 'ConflictFailure',
  'not_found_failure': 'NotFoundFailure',
  'policy_denied_failure': 'PolicyDeniedFailure',
  'unauthenticated_failure': 'UnauthenticatedFailure',
  'storage_failure': 'StorageFailure',
  'unexpected_failure': 'UnexpectedFailure',
  'sync_cursor_rejected_failure': 'SyncCursorRejectedFailure',
  'composite_abort_failure': 'CompositeAbortFailure',
};

/// The extra REQUIRED wire fields a variant declares beyond the two every
/// leaf carries (`message`, `isRetryable`), mapped to the wire value the
/// canonical payload uses and the `expected` text the boundary reports.
///
/// This is the single place the matrix learns a variant's extra required
/// fields: the boundary (missing/wrong-type), strict-mode and wire-shape rows
/// all derive from it, so a variant added to the union lands here or the
/// matrix fails — never silently drifts (AGENTS.md rule 6).
const Map<String, Map<String, Object?>> _extraRequired =
    <String, Map<String, Object?>>{
      'boundary_violation_failure': <String, Object?>{
        'violations': <Object?>[],
      },
      'composite_abort_failure': <String, Object?>{
        'failures': <Object?>[],
        'attemptedCompensations': 0,
      },
    };

/// The `expected` text the boundary reports for each extra required field.
const Map<String, String> _extraRequiredExpected = <String, String>{
  'violations': 'List<Object?>',
  'failures': 'List<Object?>',
  'attemptedCompensations': 'int',
};

/// The `isRetryable` each variant declares as its constructor default in
/// `app_failure.dart`.
///
/// `isRetryable` is therefore NOT a required wire field: zorphy >= 3.6.2 keeps
/// a declared constructor default through the boundary — `fromTrusted` and the
/// wire decode both answer it when the payload omits the key (zorphy
/// #1018/#1022, "declared constructor defaults survive the boundary"). Before
/// that fix the emitter ignored the default and reported the field required,
/// which is what this matrix used to pin. The value below is asserted both ways
/// below (omitted -> this default; present -> the wire value wins).
const Map<String, bool> _declaredRetryable = <String, bool>{
  'network_failure': true,
  'rate_limit_failure': true,
  'timeout_failure': true,
  'boundary_violation_failure': false,
  'cancelled_failure': false,
  'interrupted_failure': true,
  'conflict_failure': true,
  'not_found_failure': false,
  'policy_denied_failure': false,
  'unauthenticated_failure': false,
  'storage_failure': true,
  'unexpected_failure': false,
  'sync_cursor_rejected_failure': false,
  'composite_abort_failure': false,
};

/// Builds the variant named by [tag]. `boundary_violation_failure` is the only
/// one carrying a `violations` payload, and it is the only non-const leaf.
AppFailure _build(
  String tag, {
  required String message,
  bool retry = false,
  String? traceId,
  String? code,
  List<FieldViolation> violations = const <FieldViolation>[],
}) => switch (tag) {
  'network_failure' => NetworkFailure.fromTrusted(
    message: message,
    traceId: traceId,
    isRetryable: retry,
    code: code,
  ),
  'rate_limit_failure' => RateLimitFailure.fromTrusted(
    message: message,
    traceId: traceId,
    isRetryable: retry,
    code: code,
  ),
  'timeout_failure' => TimeoutFailure.fromTrusted(
    message: message,
    traceId: traceId,
    isRetryable: retry,
    code: code,
  ),
  'boundary_violation_failure' => BoundaryViolationFailure.fromTrusted(
    message: message,
    violations: violations,
    traceId: traceId,
    isRetryable: retry,
    code: code,
  ),
  'cancelled_failure' => CancelledFailure.fromTrusted(
    message: message,
    traceId: traceId,
    isRetryable: retry,
    code: code,
  ),
  'interrupted_failure' => InterruptedFailure.fromTrusted(
    message: message,
    traceId: traceId,
    isRetryable: retry,
    code: code,
  ),
  'conflict_failure' => ConflictFailure.fromTrusted(
    message: message,
    traceId: traceId,
    isRetryable: retry,
    code: code,
  ),
  'not_found_failure' => NotFoundFailure.fromTrusted(
    message: message,
    traceId: traceId,
    isRetryable: retry,
    code: code,
  ),
  'policy_denied_failure' => PolicyDeniedFailure.fromTrusted(
    message: message,
    traceId: traceId,
    isRetryable: retry,
    code: code,
  ),
  'unauthenticated_failure' => UnauthenticatedFailure.fromTrusted(
    message: message,
    traceId: traceId,
    isRetryable: retry,
    code: code,
  ),
  'storage_failure' => StorageFailure.fromTrusted(
    message: message,
    traceId: traceId,
    isRetryable: retry,
    code: code,
  ),
  'composite_abort_failure' => CompositeAbortFailure.fromTrusted(
    message: message,
    traceId: traceId,
    isRetryable: retry,
    code: code,
    failures: const <AppFailure>[],
    attemptedCompensations: 0,
  ),
  'unexpected_failure' => UnexpectedFailure.fromTrusted(
    message: message,
    traceId: traceId,
    isRetryable: retry,
    code: code,
  ),
  'sync_cursor_rejected_failure' => SyncCursorRejectedFailure.fromTrusted(
    message: message,
    traceId: traceId,
    isRetryable: retry,
    code: code,
  ),
  _ => throw StateError('unknown AppFailure variant tag: $tag'),
};

/// The wire form of the canonical payload: `kind` + the two required scalars,
/// with the optional keys present only when set, and `violations` for the
/// variant that declares it.
Map<String, Object?> _wire(String tag, {String? traceId, String? code}) => {
  'kind': tag,
  'message': 'm',
  'isRetryable': false,
  'traceId': ?traceId,
  'code': ?code,
  ...?_extraRequired[tag],
};

/// Calls the leaf's generated `copyWith`. `AppFailure` itself declares no
/// `copyWith`, so a table-driven test has to name each leaf; an omitted
/// argument means "keep the current value" (`message == null ? … : …`), which
/// is exactly the polarity a set-a-field assertion never exercises.
AppFailure _copyWith(
  String type,
  AppFailure value, {
  String? message,
  bool? isRetryable,
}) => switch (type) {
  'NetworkFailure' => (value as NetworkFailure).copyWith(
    message: message,
    isRetryable: isRetryable,
  ),
  'RateLimitFailure' => (value as RateLimitFailure).copyWith(
    message: message,
    isRetryable: isRetryable,
  ),
  'TimeoutFailure' => (value as TimeoutFailure).copyWith(
    message: message,
    isRetryable: isRetryable,
  ),
  'BoundaryViolationFailure' => (value as BoundaryViolationFailure).copyWith(
    message: message,
    isRetryable: isRetryable,
  ),
  'CancelledFailure' => (value as CancelledFailure).copyWith(
    message: message,
    isRetryable: isRetryable,
  ),
  'InterruptedFailure' => (value as InterruptedFailure).copyWith(
    message: message,
    isRetryable: isRetryable,
  ),
  'ConflictFailure' => (value as ConflictFailure).copyWith(
    message: message,
    isRetryable: isRetryable,
  ),
  'NotFoundFailure' => (value as NotFoundFailure).copyWith(
    message: message,
    isRetryable: isRetryable,
  ),
  'PolicyDeniedFailure' => (value as PolicyDeniedFailure).copyWith(
    message: message,
    isRetryable: isRetryable,
  ),
  'UnauthenticatedFailure' => (value as UnauthenticatedFailure).copyWith(
    message: message,
    isRetryable: isRetryable,
  ),
  'StorageFailure' => (value as StorageFailure).copyWith(
    message: message,
    isRetryable: isRetryable,
  ),
  'CompositeAbortFailure' => (value as CompositeAbortFailure).copyWith(
    message: message,
    isRetryable: isRetryable,
  ),
  'UnexpectedFailure' => (value as UnexpectedFailure).copyWith(
    message: message,
    isRetryable: isRetryable,
  ),
  'SyncCursorRejectedFailure' => (value as SyncCursorRejectedFailure).copyWith(
    message: message,
    isRetryable: isRetryable,
  ),
  _ => throw StateError('unknown AppFailure leaf type: $type'),
};

void main() {
  List<FieldViolation> violationsOf(ZorphyBoundaryResult<Object?> result) =>
      (result as BoundaryErr<Object?>).violations;

  group('discriminator dispatch', () {
    test('an unknown discriminator reports /kind with the full enum text', () {
      final v = violationsOf(AppFailure.fromWire({'kind': 'nope'}));
      expect(v, hasLength(1));
      expect(v.single.path, '/kind');
      expect(
        v.single.expected,
        'String (one of: network_failure, rate_limit_failure, '
        'timeout_failure, boundary_violation_failure, cancelled_failure, '
        'composite_abort_failure, conflict_failure, '
        'not_found_failure, policy_denied_failure, unauthenticated_failure, '
        'storage_failure, unexpected_failure, sync_cursor_rejected_failure, '
        'interrupted_failure)',
      );
      expect(v.single.actual, 'String ("nope")');
    });

    test('a missing discriminator describes null', () {
      final v = violationsOf(AppFailure.fromWire(<String, Object?>{}));
      expect(v.single.path, '/kind');
      expect(v.single.actual, 'null');
    });

    test('a non-string discriminator keeps its runtime type', () {
      final v = violationsOf(AppFailure.fromWire({'kind': 7}));
      expect(v.single.actual, 'int ("7")');
    });

    test('an over-long discriminator is clipped at 60 characters', () {
      final v = violationsOf(AppFailure.fromWire({'kind': 'y' * 70}));
      expect(v.single.actual, 'String ("${'y' * 60}…")');
    });

    for (final tag in _variants.keys) {
      test('$tag decodes through the union', () {
        final result = AppFailure.fromWire(_wire(tag));
        expect(result.isOk, isTrue, reason: '$tag must decode');
        expect(result.valueOrNull, _build(tag, message: 'm'));
      });
    }
  });

  group('required fields are enforced at the boundary', () {
    for (final tag in _variants.keys) {
      final extra = _extraRequired[tag] ?? const <String, Object?>{};

      test('$tag missing its required fields reports every pointer', () {
        final v = violationsOf(AppFailure.fromWire({'kind': tag}));
        // `isRetryable` is deliberately absent from this set: every variant
        // declares it as a constructor default, so the wire decode answers the
        // default instead of violating (see `_declaredRetryable`).
        expect(v.map((f) => f.path).toSet(), {
          '/message',
          for (final field in extra.keys) '/$field',
        }, reason: '$tag requires message (+ its own extras)');
        expect(v.map((f) => f.expected).toSet(), {
          'String',
          for (final field in extra.keys) _extraRequiredExpected[field]!,
        });
        expect(v.map((f) => f.actual).toSet(), {'null'});
      });

      test('$tag omitting isRetryable decodes to its declared default', () {
        final result = AppFailure.fromWire(<String, Object?>{
          'kind': tag,
          'message': 'm',
          ...extra,
        });
        expect(result.isOk, isTrue, reason: '$tag must decode without it');
        expect(
          result.valueOrNull!.isRetryable,
          _declaredRetryable[tag],
          reason: '$tag declares isRetryable = ${_declaredRetryable[tag]}',
        );
      });

      test('$tag wrong field types report the typed expectations', () {
        final v = violationsOf(
          AppFailure.fromWire(<String, Object?>{
            'kind': tag,
            'message': 5,
            'isRetryable': 'yes',
            'traceId': 6,
            'code': 7,
            // The variant's extra required fields are present but valid, so
            // only the four deliberately-wrong fields are reported.
            ...extra,
          }),
        );
        expect(v, hasLength(4));
        final byPath = {for (final f in v) f.path: f};
        expect(byPath['/message']!.expected, 'String');
        expect(byPath['/message']!.actual, 'int ("5")');
        expect(byPath['/isRetryable']!.expected, 'bool');
        expect(byPath['/isRetryable']!.actual, 'String ("yes")');
        expect(byPath['/traceId']!.expected, 'String');
        expect(byPath['/traceId']!.actual, 'int ("6")');
        expect(byPath['/code']!.expected, 'String');
        expect(byPath['/code']!.actual, 'int ("7")');
      });
    }

    test('a violations payload of the wrong type reports /violations', () {
      final v = violationsOf(
        AppFailure.fromWire(<String, Object?>{
          'kind': 'boundary_violation_failure',
          'message': 'm',
          'isRetryable': false,
          'violations': 'nope',
        }),
      );
      expect(v.single.path, '/violations');
      expect(v.single.expected, 'List<Object?>');
      expect(v.single.actual, 'String ("nope")');
    });

    test('a malformed nested violation uses the bracket pointer', () {
      final v = violationsOf(
        AppFailure.fromWire(<String, Object?>{
          'kind': 'boundary_violation_failure',
          'message': 'm',
          'isRetryable': false,
          'violations': <Object?>[
            {'path': 1, 'expected': 'e', 'actual': 'a'},
          ],
        }),
      );
      expect(v.map((f) => f.path), contains('/violations[0]'));
    });
  });

  group('strict mode', () {
    for (final tag in _variants.keys) {
      test('$tag strict rejects an undeclared key under its pointer', () {
        final v = violationsOf(
          AppFailure.fromWire(<String, Object?>{
            ..._wire(tag),
            'surprise': 1,
          }, mode: ZorphyWireMode.strict),
        );
        expect(v.single.path, '/surprise');
        expect(v.single.expected, 'a declared field');
        expect(v.single.actual, 'unknown key');
        expect(v.single.code, 'unknown_field');
      });

      test('$tag strict accepts its declared field set', () {
        expect(
          AppFailure.fromWire(
            _wire(tag, traceId: 't', code: 'c'),
            mode: ZorphyWireMode.strict,
          ).isOk,
          isTrue,
        );
      });

      test('$tag tolerant mode ignores an undeclared key', () {
        expect(
          AppFailure.fromWire(<String, Object?>{..._wire(tag), 'x': 1}).isOk,
          isTrue,
        );
      });
    }

    test('a key needing JSON-Pointer escaping is tokenised', () {
      final v = violationsOf(
        AppFailure.fromWire(<String, Object?>{
          ..._wire('network_failure'),
          'a/b': 1,
        }, mode: ZorphyWireMode.strict),
      );
      expect(v.single.path, '/a~1b');
    });
  });

  // 3.0.2's regenerated leaves read `raw['schemaVersion']` (absent => 1),
  // raise `/schemaVersion` for a non-int or a value > the current version, and
  // strip the key before the strict unknown-key scan. The existing
  // `schemaVersion` tests only drive `ZfaStore.decode`, so without this group
  // the new field-kind behavior is unpinned on the boundary-codec path (AGENTS
  // rule 6) and the `persistedVersion < 1` no-op branch is never entered.
  group('schemaVersion envelope', () {
    for (final tag in _variants.keys) {
      test('$tag absent schemaVersion => 1, decodes', () {
        expect(AppFailure.fromWire(_wire(tag)).isOk, isTrue, reason: tag);
      });

      test('$tag non-int schemaVersion reports /schemaVersion', () {
        final v = violationsOf(
          AppFailure.fromWire(<String, Object?>{
            ..._wire(tag),
            'schemaVersion': '1',
          }),
        );
        expect(v.single.path, '/schemaVersion', reason: tag);
        expect(v.single.expected, 'int', reason: tag);
      });

      test('$tag schemaVersion > current reports int <= 1', () {
        final v = violationsOf(
          AppFailure.fromWire(<String, Object?>{
            ..._wire(tag),
            'schemaVersion': 2,
          }),
        );
        expect(v.single.path, '/schemaVersion', reason: tag);
        expect(v.single.expected, 'int <= 1', reason: tag);
      });

      test('$tag schemaVersion < 1 is a no-op and decodes', () {
        expect(
          AppFailure.fromWire(<String, Object?>{
            ..._wire(tag),
            'schemaVersion': 0,
          }).isOk,
          isTrue,
          reason: tag,
        );
      });

      test('$tag strict strips schemaVersion: 1, not unknown', () {
        expect(
          AppFailure.fromWire(<String, Object?>{
            ..._wire(tag),
            'schemaVersion': 1,
          }, mode: ZorphyWireMode.strict).isOk,
          isTrue,
          reason: tag,
        );
      });
    }
  });

  // The union forwards `mode` / `depth` / `maxDepth` explicitly, so a leaf's own
  // parameter defaults are only observable when the leaf is entered directly.
  // Without these, `int maxDepth = 64` -> `-64` in each leaf's `fromWire`
  // survives the sweep even though the union is fully covered.
  group('identity, description and dispatch', () {
    for (final entry in _variants.entries) {
      final type = entry.value;

      test('$type equality compares every field', () {
        final base = _build(entry.key, message: 'm', retry: false);
        expect(base, _build(entry.key, message: 'm', retry: false));
        expect(
          base.hashCode,
          _build(entry.key, message: 'm', retry: false).hashCode,
        );
        // One field at a time: a dropped conjunct in the generated `==`, or a
        // field removed from the hashCode list, must break exactly here.
        expect(base, isNot(_build(entry.key, message: 'other', retry: false)));
        expect(
          base.hashCode,
          isNot(_build(entry.key, message: 'other', retry: false).hashCode),
        );
        expect(base, isNot(_build(entry.key, message: 'm', retry: true)));
        expect(
          base.hashCode,
          isNot(_build(entry.key, message: 'm', retry: true).hashCode),
        );
        expect(
          base,
          isNot(_build(entry.key, message: 'm', retry: false, traceId: 't')),
        );
        expect(
          base,
          isNot(_build(entry.key, message: 'm', retry: false, code: 'c')),
        );
      });

      test(
        '$type is not equal to a different variant with the same fields',
        () {
          final mine = _build(entry.key, message: 'm');
          final otherTag = entry.key == 'network_failure'
              ? 'timeout_failure'
              : 'network_failure';
          expect(mine, isNot(_build(otherTag, message: 'm')));
        },
      );

      test('$type toString names the type and each field', () {
        expect(
          _build(entry.key, message: 'm', traceId: 't', code: 'c').toString(),
          startsWith(
            '$type(message: m, traceId: t, isRetryable: false, code: c',
          ),
        );
      });

      test('$type dispatches through when and maybeWhen', () {
        final value = _build(entry.key, message: 'm');
        final label = value.when(
          networkFailure: (_) => 'network_failure',
          rateLimitFailure: (_) => 'rate_limit_failure',
          timeoutFailure: (_) => 'timeout_failure',
          boundaryViolationFailure: (_) => 'boundary_violation_failure',
          cancelledFailure: (_) => 'cancelled_failure',
          interruptedFailure: (_) => 'interrupted_failure',
          conflictFailure: (_) => 'conflict_failure',
          notFoundFailure: (_) => 'not_found_failure',
          policyDeniedFailure: (_) => 'policy_denied_failure',
          unauthenticatedFailure: (_) => 'unauthenticated_failure',
          storageFailure: (_) => 'storage_failure',
          unexpectedFailure: (_) => 'unexpected_failure',
          syncCursorRejectedFailure: (_) => 'sync_cursor_rejected_failure',
          compositeAbortFailure: (_) => 'composite_abort_failure',
        );
        expect(label, entry.key);
        final fallback = value.maybeWhen(
          orElse: () => 'unhandled',
          networkFailure: (_) => 'network_failure',
          rateLimitFailure: (_) => 'rate_limit_failure',
          timeoutFailure: (_) => 'timeout_failure',
          boundaryViolationFailure: (_) => 'boundary_violation_failure',
          cancelledFailure: (_) => 'cancelled_failure',
          interruptedFailure: (_) => 'interrupted_failure',
          conflictFailure: (_) => 'conflict_failure',
          notFoundFailure: (_) => 'not_found_failure',
          policyDeniedFailure: (_) => 'policy_denied_failure',
          unauthenticatedFailure: (_) => 'unauthenticated_failure',
          storageFailure: (_) => 'storage_failure',
          unexpectedFailure: (_) => 'unexpected_failure',
          syncCursorRejectedFailure: (_) => 'sync_cursor_rejected_failure',
          compositeAbortFailure: (_) => 'composite_abort_failure',
        );
        expect(fallback, entry.key);
      });

      test('$type json round-trips through toJson/fromJson', () {
        final original = _build(entry.key, message: 'json', retry: true);
        final back = switch (type) {
          'NetworkFailure' => NetworkFailure.fromJson(original.toJson()),
          'RateLimitFailure' => RateLimitFailure.fromJson(original.toJson()),
          'TimeoutFailure' => TimeoutFailure.fromJson(original.toJson()),
          'BoundaryViolationFailure' => BoundaryViolationFailure.fromJson(
            original.toJson(),
          ),
          'CancelledFailure' => CancelledFailure.fromJson(original.toJson()),
          'InterruptedFailure' => InterruptedFailure.fromJson(
            original.toJson(),
          ),
          'ConflictFailure' => ConflictFailure.fromJson(original.toJson()),
          'NotFoundFailure' => NotFoundFailure.fromJson(original.toJson()),
          'PolicyDeniedFailure' => PolicyDeniedFailure.fromJson(
            original.toJson(),
          ),
          'UnauthenticatedFailure' => UnauthenticatedFailure.fromJson(
            original.toJson(),
          ),
          'StorageFailure' => StorageFailure.fromJson(original.toJson()),
          'CompositeAbortFailure' => CompositeAbortFailure.fromJson(
            original.toJson(),
          ),
          'UnexpectedFailure' => UnexpectedFailure.fromJson(original.toJson()),
          'SyncCursorRejectedFailure' => SyncCursorRejectedFailure.fromJson(
            original.toJson(),
          ),
          _ => throw StateError('unknown leaf type: $type'),
        };
        expect(back.valueOrNull, original);
      });
    }
  });

  group('leaf entry points', () {
    ZorphyBoundaryResult<Object?> leafFromWire(
      String type,
      Map<String, Object?> wire, {
      ZorphyWireMode mode = ZorphyWireMode.tolerant,
      int? depth,
    }) => switch (type) {
      'NetworkFailure' => NetworkFailure.fromWire(
        wire,
        mode: mode,
        depth: depth ?? 0,
      ),
      'RateLimitFailure' => RateLimitFailure.fromWire(
        wire,
        mode: mode,
        depth: depth ?? 0,
      ),
      'TimeoutFailure' => TimeoutFailure.fromWire(
        wire,
        mode: mode,
        depth: depth ?? 0,
      ),
      'BoundaryViolationFailure' => BoundaryViolationFailure.fromWire(
        wire,
        mode: mode,
        depth: depth ?? 0,
      ),
      'CancelledFailure' => CancelledFailure.fromWire(
        wire,
        mode: mode,
        depth: depth ?? 0,
      ),
      'InterruptedFailure' => InterruptedFailure.fromWire(
        wire,
        mode: mode,
        depth: depth ?? 0,
      ),
      'ConflictFailure' => ConflictFailure.fromWire(
        wire,
        mode: mode,
        depth: depth ?? 0,
      ),
      'NotFoundFailure' => NotFoundFailure.fromWire(
        wire,
        mode: mode,
        depth: depth ?? 0,
      ),
      'PolicyDeniedFailure' => PolicyDeniedFailure.fromWire(
        wire,
        mode: mode,
        depth: depth ?? 0,
      ),
      'UnauthenticatedFailure' => UnauthenticatedFailure.fromWire(
        wire,
        mode: mode,
        depth: depth ?? 0,
      ),
      'StorageFailure' => StorageFailure.fromWire(
        wire,
        mode: mode,
        depth: depth ?? 0,
      ),
      'CompositeAbortFailure' => CompositeAbortFailure.fromWire(
        wire,
        mode: mode,
        depth: depth ?? 0,
      ),
      'UnexpectedFailure' => UnexpectedFailure.fromWire(
        wire,
        mode: mode,
        depth: depth ?? 0,
      ),
      'SyncCursorRejectedFailure' => SyncCursorRejectedFailure.fromWire(
        wire,
        mode: mode,
        depth: depth ?? 0,
      ),
      _ => throw StateError('unknown leaf type: $type'),
    };

    for (final entry in _variants.entries) {
      test('${entry.value}.fromWire decodes its own kind', () {
        final result = leafFromWire(entry.value, _wire(entry.key));
        expect(result.isOk, isTrue, reason: entry.key);
        expect(result.valueOrNull, _build(entry.key, message: 'm'));
      });

      test('${entry.value}.fromWire rejects an undeclared key itself', () {
        final v = violationsOf(
          leafFromWire(entry.value, <String, Object?>{
            ..._wire(entry.key),
            'surprise': 1,
          }, mode: ZorphyWireMode.strict),
        );
        expect(v.single.path, '/surprise', reason: entry.key);
        expect(v.single.code, 'unknown_field', reason: entry.key);
      });

      test('${entry.value}.fromWire guards depth at its own boundary', () {
        expect(
          leafFromWire(entry.value, _wire(entry.key), depth: 64).isOk,
          isTrue,
          reason: entry.key,
        );
        final v = violationsOf(
          leafFromWire(entry.value, _wire(entry.key), depth: 65),
        );
        expect(v.single.code, 'max_depth_exceeded', reason: entry.key);
      });
    }
  });

  group('depth guard', () {
    for (final tag in _variants.keys) {
      test('$tag fromWire refuses depth beyond maxDepth', () {
        final v = violationsOf(
          AppFailure.fromWire(_wire(tag), depth: 65, maxDepth: 64),
        );
        expect(v.single.path, '');
        expect(v.single.expected, 'depth <= 64');
        expect(v.single.actual, 'depth 65');
        expect(v.single.code, 'max_depth_exceeded');
      });

      test('$tag toWire throws the guarded message', () {
        final failure = _build(tag, message: 'm');
        expect(
          () => failure.toWire(depth: 65),
          throwsA(
            isA<StateError>().having(
              (e) => e.message,
              'message',
              contains(
                'max_depth_exceeded: depth 65 > maxDepth 64 while encoding '
                '${_variants[tag]}',
              ),
            ),
          ),
        );
        expect(() => failure.toWire(depth: 64), returnsNormally);
      });
    }

    test('the default maxDepth is 64', () {
      expect(
        AppFailure.fromWire(_wire('network_failure'), depth: 64).isOk,
        isTrue,
      );
      expect(
        AppFailure.fromWire(_wire('network_failure'), depth: 65).isOk,
        isFalse,
      );
    });
  });

  group('wire shape', () {
    for (final tag in _variants.keys) {
      test('$tag omits absent optionals and keeps the rest', () {
        expect(_build(tag, message: 'm').toWire(), _wire(tag));
        expect(
          _build(tag, message: 'm', traceId: 't', code: 'c').toWire(),
          _wire(tag, traceId: 't', code: 'c'),
        );
      });

      test('$tag survives a wire round-trip', () {
        final original = _build(
          tag,
          message: 'round',
          retry: true,
          traceId: 'trace',
          code: 'CODE',
        );
        expect(AppFailure.fromWire(original.toWire()).valueOrNull, original);
      });
    }

    test('retryable survives the round-trip in both polarities', () {
      final wire = NetworkFailure.fromTrusted(message: 'm', isRetryable: true);
      expect(wire.toWire()['isRetryable'], isTrue);
      expect(
        AppFailure.fromWire(wire.toWire()).valueOrNull,
        isA<NetworkFailure>().having(
          (f) => f.isRetryable,
          'isRetryable',
          isTrue,
        ),
      );
    });

    test('rate-limit extras survive the round-trip', () {
      final original = RateLimitFailure.fromTrusted(
        message: 'm',
        isRetryable: true,
        retryAfter: const Duration(seconds: 30),
        scope: 'api.github.com',
      );
      final wire = original.toWire();
      expect(wire['retryAfter'], const Duration(seconds: 30).inMicroseconds);
      expect(wire['scope'], 'api.github.com');
      expect(AppFailure.fromWire(wire).valueOrNull, original);
    });

    test('nested violations round-trip through the union', () {
      final inner = FieldViolation(
        path: '/x',
        expected: 'e',
        actual: 'a',
        code: 'c',
      );
      final original = BoundaryViolationFailure.fromTrusted(
        message: 'm',
        violations: <FieldViolation>[inner],
        isRetryable: true,
      );
      expect(original.toWire()['violations'], isA<List<Object?>>());
      expect(AppFailure.fromWire(original.toWire()).valueOrNull, original);
    });
  });

  group('pointer resolution', () {
    test('the union resolves exactly the shared field pointers', () {
      expect(AppFailure.resolvePath('/message')?.path, '/message');
      expect(AppFailure.resolvePath('/traceId')?.path, '/traceId');
      expect(AppFailure.resolvePath('/isRetryable')?.path, '/isRetryable');
      expect(AppFailure.resolvePath('/code')?.path, '/code');
      expect(AppFailure.resolvePath('/violations')?.path, '/violations');
      expect(AppFailure.resolvePath('/requestId')?.path, '/requestId');
      expect(AppFailure.resolvePath('/partialOutput')?.path, '/partialOutput');
      expect(AppFailure.resolvePath('/failures')?.path, '/failures');
      expect(
        AppFailure.resolvePath('/attemptedCompensations')?.path,
        '/attemptedCompensations',
      );
      expect(AppFailure.resolvePath('/kind'), isNull);
      expect(AppFailure.resolvePath('message'), isNull);
      expect(AppFailure.resolvePath(''), isNull);
    });

    test('the message lens reads and writes through the union', () {
      final lens = AppFailure.resolvePath('/message')!;
      final network = NetworkFailure.fromTrusted(
        message: 'old',
        isRetryable: false,
      );
      expect(lens.get(network), 'old');
      expect(
        lens.set(network, 'new'),
        NetworkFailure.fromTrusted(message: 'new', isRetryable: false),
      );
    });

    test('the isRetryable lens flips only that field', () {
      final lens = AppFailure.resolvePath('/isRetryable')!;
      final network = NetworkFailure.fromTrusted(
        message: 'm',
        isRetryable: false,
        code: 'c',
      );
      expect(lens.get(network), isFalse);
      expect(
        lens.set(network, true),
        NetworkFailure.fromTrusted(message: 'm', isRetryable: true, code: 'c'),
      );
    });

    test('the traceId and code lenses read null and write independently', () {
      final trace = AppFailure.resolvePath('/traceId')!;
      final code = AppFailure.resolvePath('/code')!;
      final bare = NetworkFailure.fromTrusted(message: 'm', isRetryable: false);
      expect(trace.get(bare), isNull);
      expect(code.get(bare), isNull);
      expect(trace.set(bare, 't').code, isNull);
      expect(code.set(bare, 'c').traceId, isNull);
    });

    test('the violations lens reads the payload of its own variant', () {
      final lens = AppFailure.resolvePath('/violations')!;
      final withViolations = BoundaryViolationFailure.fromTrusted(
        message: 'm',
        violations: <FieldViolation>[
          FieldViolation(path: '/x', expected: 'e', actual: 'a'),
        ],
        isRetryable: false,
      );
      expect(lens.get(withViolations), hasLength(1));
      expect(
        lens.get(NetworkFailure.fromTrusted(message: 'm', isRetryable: false)),
        isNull,
      );
    });

    test('the variant-scoped lenses read and write their own payload', () {
      final requestId = AppFailure.resolvePath('/requestId')!;
      final partialOutput = AppFailure.resolvePath('/partialOutput')!;
      final failures = AppFailure.resolvePath('/failures')!;
      final compensations = AppFailure.resolvePath('/attemptedCompensations')!;
      final interrupted = InterruptedFailure.fromTrusted(
        message: 'm',
        isRetryable: false,
        requestId: 'r',
        partialOutput: <String, Object?>{'k': 1},
      );
      final composite = CompositeAbortFailure.fromTrusted(
        message: 'm',
        isRetryable: false,
        failures: <AppFailure>[
          NetworkFailure.fromTrusted(message: 'inner', isRetryable: false),
        ],
        attemptedCompensations: 2,
      );
      final network = NetworkFailure.fromTrusted(
        message: 'm',
        isRetryable: false,
      );

      expect(requestId.get(interrupted), 'r');
      expect(
        (requestId.set(interrupted, 'r2') as InterruptedFailure).requestId,
        'r2',
      );
      expect(partialOutput.get(interrupted), <String, Object?>{'k': 1});
      expect(
        (partialOutput.set(interrupted, <String, Object?>{
          'k': 2,
        }) as InterruptedFailure).partialOutput,
        <String, Object?>{'k': 2},
      );
      expect(failures.get(composite), hasLength(1));
      expect(
        (failures.set(
          composite,
          <AppFailure>[],
        ) as CompositeAbortFailure).failures,
        isEmpty,
      );
      expect(compensations.get(composite), 2);
      expect(
        (compensations.set(
          composite,
          5,
        ) as CompositeAbortFailure).attemptedCompensations,
        5,
      );

      // A variant without the field reads null and is left untouched.
      expect(requestId.get(network), isNull);
      expect(partialOutput.get(network), isNull);
      expect(failures.get(network), isNull);
      expect(compensations.get(network), isNull);
      expect(identical(requestId.set(network, 'x'), network), isTrue);
      expect(identical(partialOutput.set(network, const {}), network), isTrue);
      expect(identical(failures.set(network, const []), network), isTrue);
      expect(identical(compensations.set(network, 1), network), isTrue);
    });

    test('each leaf resolves only the pointers it declares', () {
      final resolve = <String, ZorphyLens<Object?, Object?>? Function(String)>{
        'NetworkFailure': NetworkFailure.resolvePath,
        'TimeoutFailure': TimeoutFailure.resolvePath,
        'BoundaryViolationFailure': BoundaryViolationFailure.resolvePath,
        'CancelledFailure': CancelledFailure.resolvePath,
        'InterruptedFailure': InterruptedFailure.resolvePath,
        'ConflictFailure': ConflictFailure.resolvePath,
        'NotFoundFailure': NotFoundFailure.resolvePath,
        'PolicyDeniedFailure': PolicyDeniedFailure.resolvePath,
        'StorageFailure': StorageFailure.resolvePath,
        'SyncCursorRejectedFailure': SyncCursorRejectedFailure.resolvePath,
        'CompositeAbortFailure': CompositeAbortFailure.resolvePath,
        'UnexpectedFailure': UnexpectedFailure.resolvePath,
      };
      for (final entry in resolve.entries) {
        final fn = entry.value;
        expect(fn('/message')!.path, '/message', reason: entry.key);
        expect(fn('/traceId')!.path, '/traceId', reason: entry.key);
        expect(fn('/isRetryable')!.path, '/isRetryable', reason: entry.key);
        expect(fn('/code')!.path, '/code', reason: entry.key);
        expect(
          fn('/violations')?.path,
          entry.key == 'BoundaryViolationFailure' ? '/violations' : isNull,
          reason: entry.key,
        );
        expect(
          fn('/requestId')?.path,
          entry.key == 'InterruptedFailure' ? '/requestId' : isNull,
          reason: entry.key,
        );
        expect(
          fn('/partialOutput')?.path,
          entry.key == 'InterruptedFailure' ? '/partialOutput' : isNull,
          reason: entry.key,
        );
        expect(
          fn('/failures')?.path,
          entry.key == 'CompositeAbortFailure' ? '/failures' : isNull,
          reason: entry.key,
        );
        expect(
          fn('/attemptedCompensations')?.path,
          entry.key == 'CompositeAbortFailure'
              ? '/attemptedCompensations'
              : isNull,
          reason: entry.key,
        );
        expect(fn('/nope'), isNull, reason: entry.key);
      }
    });
  });

  group('typed lenses and field descriptors', () {
    test('each lens carries its own JSON-Pointer path', () {
      expect(NetworkFailure.lenses.message.path, '/message');
      expect(NetworkFailure.lenses.traceId.path, '/traceId');
      expect(NetworkFailure.lenses.isRetryable.path, '/isRetryable');
      expect(NetworkFailure.lenses.code.path, '/code');
      expect(BoundaryViolationFailure.lenses.violations.path, '/violations');
      expect(TimeoutFailure.lenses.message.path, '/message');
      expect(UnexpectedFailure.lenses.code.path, '/code');
      final read = NetworkFailure.lenses.message.get(
        NetworkFailure.fromTrusted(message: 'read', isRetryable: false),
      );
      expect(read, 'read');
    });

    test('field descriptors agree on name, jsonKey and pointer', () {
      final all = <String, List<ZorphyField<Object?, Object?>>>{
        'NetworkFailure': NetworkFailureFields.all,
        'RateLimitFailure': RateLimitFailureFields.all,
        'TimeoutFailure': TimeoutFailureFields.all,
        'BoundaryViolationFailure': BoundaryViolationFailureFields.all,
        'CancelledFailure': CancelledFailureFields.all,
        'InterruptedFailure': InterruptedFailureFields.all,
        'ConflictFailure': ConflictFailureFields.all,
        'NotFoundFailure': NotFoundFailureFields.all,
        'PolicyDeniedFailure': PolicyDeniedFailureFields.all,
        'UnauthenticatedFailure': UnauthenticatedFailureFields.all,
        'StorageFailure': StorageFailureFields.all,
        'CompositeAbortFailure': CompositeAbortFailureFields.all,
        'SyncCursorRejectedFailure': SyncCursorRejectedFailureFields.all,
        'UnexpectedFailure': UnexpectedFailureFields.all,
      };
      for (final entry in all.entries) {
        final tag = _variants.entries
            .firstWhere((e) => e.value == entry.key)
            .key;
        // Every field a leaf declares beyond the shared four, in declaration
        // order (required and optional alike).
        const leafExtras = <String, List<String>>{
          'network_failure': <String>[
            'statusCode',
            'retryAfter',
            'requestUri',
            'reason',
            'vendorCode',
          ],
          'rate_limit_failure': <String>['retryAfter', 'scope'],
          'unauthenticated_failure': <String>['provider', 'renewalHint'],
          'boundary_violation_failure': <String>['violations'],
          'interrupted_failure': <String>['requestId', 'partialOutput'],
          'composite_abort_failure': <String>[
            'failures',
            'attemptedCompensations',
          ],
        };
        expect(entry.value.map((f) => f.pointer).toSet(), {
          '/message',
          '/traceId',
          '/isRetryable',
          '/code',
          for (final field in leafExtras[tag] ?? const <String>[]) '/$field',
        }, reason: '${entry.key} exposes every declared pointer');
        for (final field in entry.value) {
          expect(field.pointer, '/${field.name}', reason: entry.key);
          expect(field.jsonKey, field.name, reason: entry.key);
        }
      }
    });

    test('the violations field is unique to BoundaryViolationFailure', () {
      expect(
        BoundaryViolationFailureFields.all.map((f) => f.pointer),
        contains('/violations'),
      );
      expect(
        NetworkFailureFields.all.map((f) => f.pointer),
        isNot(contains('/violations')),
      );
    });
  });

  // A lens `path` is a JSON-Pointer string, so `'/message'` -> `'*message'`
  // (`builtin.arith.div`) is invisible unless every leaf's own lens is read:
  // the union's `resolvePath` map and a sample of leaves do not cover them.
  group('leaf lens pointers', () {
    test('every leaf lens carries its own JSON-Pointer path', () {
      final shared = <String>['/message', '/traceId', '/isRetryable', '/code'];
      final cases = <String, List<String>>{
        'NetworkFailure': [
          NetworkFailure.lenses.message.path,
          NetworkFailure.lenses.traceId.path,
          NetworkFailure.lenses.isRetryable.path,
          NetworkFailure.lenses.code.path,
          NetworkFailure.lenses.statusCode.path,
          NetworkFailure.lenses.retryAfter.path,
          NetworkFailure.lenses.requestUri.path,
          NetworkFailure.lenses.reason.path,
          NetworkFailure.lenses.vendorCode.path,
        ],
        'RateLimitFailure': [
          RateLimitFailure.lenses.message.path,
          RateLimitFailure.lenses.traceId.path,
          RateLimitFailure.lenses.isRetryable.path,
          RateLimitFailure.lenses.code.path,
          RateLimitFailure.lenses.retryAfter.path,
          RateLimitFailure.lenses.scope.path,
        ],
        'TimeoutFailure': [
          TimeoutFailure.lenses.message.path,
          TimeoutFailure.lenses.traceId.path,
          TimeoutFailure.lenses.isRetryable.path,
          TimeoutFailure.lenses.code.path,
        ],
        'BoundaryViolationFailure': [
          BoundaryViolationFailure.lenses.message.path,
          BoundaryViolationFailure.lenses.traceId.path,
          BoundaryViolationFailure.lenses.isRetryable.path,
          BoundaryViolationFailure.lenses.code.path,
          BoundaryViolationFailure.lenses.violations.path,
        ],
        'CancelledFailure': [
          CancelledFailure.lenses.message.path,
          CancelledFailure.lenses.traceId.path,
          CancelledFailure.lenses.isRetryable.path,
          CancelledFailure.lenses.code.path,
        ],
        'InterruptedFailure': [
          InterruptedFailure.lenses.message.path,
          InterruptedFailure.lenses.traceId.path,
          InterruptedFailure.lenses.isRetryable.path,
          InterruptedFailure.lenses.code.path,
          InterruptedFailure.lenses.requestId.path,
          InterruptedFailure.lenses.partialOutput.path,
        ],
        'ConflictFailure': [
          ConflictFailure.lenses.message.path,
          ConflictFailure.lenses.traceId.path,
          ConflictFailure.lenses.isRetryable.path,
          ConflictFailure.lenses.code.path,
        ],
        'NotFoundFailure': [
          NotFoundFailure.lenses.message.path,
          NotFoundFailure.lenses.traceId.path,
          NotFoundFailure.lenses.isRetryable.path,
          NotFoundFailure.lenses.code.path,
        ],
        'PolicyDeniedFailure': [
          PolicyDeniedFailure.lenses.message.path,
          PolicyDeniedFailure.lenses.traceId.path,
          PolicyDeniedFailure.lenses.isRetryable.path,
          PolicyDeniedFailure.lenses.code.path,
        ],
        'UnauthenticatedFailure': [
          UnauthenticatedFailure.lenses.message.path,
          UnauthenticatedFailure.lenses.traceId.path,
          UnauthenticatedFailure.lenses.isRetryable.path,
          UnauthenticatedFailure.lenses.code.path,
          UnauthenticatedFailure.lenses.provider.path,
          UnauthenticatedFailure.lenses.renewalHint.path,
        ],
        'StorageFailure': [
          StorageFailure.lenses.message.path,
          StorageFailure.lenses.traceId.path,
          StorageFailure.lenses.isRetryable.path,
          StorageFailure.lenses.code.path,
        ],
        'CompositeAbortFailure': [
          CompositeAbortFailure.lenses.message.path,
          CompositeAbortFailure.lenses.traceId.path,
          CompositeAbortFailure.lenses.isRetryable.path,
          CompositeAbortFailure.lenses.code.path,
          CompositeAbortFailure.lenses.failures.path,
          CompositeAbortFailure.lenses.attemptedCompensations.path,
        ],
        'UnexpectedFailure': [
          UnexpectedFailure.lenses.message.path,
          UnexpectedFailure.lenses.traceId.path,
          UnexpectedFailure.lenses.isRetryable.path,
          UnexpectedFailure.lenses.code.path,
        ],
        'SyncCursorRejectedFailure': [
          SyncCursorRejectedFailure.lenses.message.path,
          SyncCursorRejectedFailure.lenses.traceId.path,
          SyncCursorRejectedFailure.lenses.isRetryable.path,
          SyncCursorRejectedFailure.lenses.code.path,
        ],
      };
      for (final entry in cases.entries) {
        expect(entry.value.take(4).toList(), shared, reason: entry.key);
        expect(entry.value, switch (entry.key) {
          'NetworkFailure' => [
            ...shared,
            '/statusCode',
            '/retryAfter',
            '/requestUri',
            '/reason',
            '/vendorCode',
          ],
          'RateLimitFailure' => [...shared, '/retryAfter', '/scope'],
          'UnauthenticatedFailure' => [...shared, '/provider', '/renewalHint'],
          'BoundaryViolationFailure' => [...shared, '/violations'],
          'InterruptedFailure' => [...shared, '/requestId', '/partialOutput'],
          'CompositeAbortFailure' => [
            ...shared,
            '/failures',
            '/attemptedCompensations',
          ],
          _ => shared,
        }, reason: entry.key);
      }
    });
  });

  // `partialOutput` (a map) and `failures` (a list of union values) are the
  // only collection-typed fields on the union, so they alone reach the map/list
  // decode arms, the deep-equality call and the recursive depth propagation.
  group('nested payloads and composite recursion', () {
    test(
      'an interrupted wire decodes requestId and partialOutput verbatim',
      () {
        final result = InterruptedFailure.fromWire(<String, Object?>{
          'kind': 'interrupted_failure',
          'message': 'm',
          'isRetryable': false,
          'requestId': 'req-1',
          'partialOutput': <String, Object?>{
            'n': 1,
            'nested': <String, Object?>{'deep': true},
            'absent': null,
          },
        });
        final value = result.valueOrNull!;
        expect(value.requestId, 'req-1');
        expect(value.partialOutput, hasLength(3));
        expect(value.partialOutput!['n'], 1);
        expect(value.partialOutput!['nested'], <String, Object?>{'deep': true});
        expect(
          value.partialOutput!.containsKey('absent'),
          isTrue,
          reason: 'a null element keeps its key',
        );
        expect(value.partialOutput!['absent'], isNull);
      },
    );

    test('a mistyped requestId and a non-map partialOutput report their '
        'pointers', () {
      final v = violationsOf(
        InterruptedFailure.fromWire(<String, Object?>{
          'kind': 'interrupted_failure',
          'message': 'm',
          'isRetryable': false,
          'requestId': 7,
          'partialOutput': <Object?>[1, 2],
        }),
      );
      final byPath = {for (final f in v) f.path: f};
      expect(byPath['/requestId']!.expected, 'String');
      expect(byPath['/requestId']!.actual, 'int ("7")');
      expect(byPath['/partialOutput']!.expected, 'Map<String, Object?>');
      expect(byPath['/partialOutput']!.actual, 'List<Object?> ("[1, 2]")');
    });

    test('a partialOutput key needing escaping round-trips', () {
      final value = InterruptedFailure.fromWire(<String, Object?>{
        'kind': 'interrupted_failure',
        'message': 'm',
        'isRetryable': false,
        'partialOutput': <String, Object?>{'a/b': 1, '~c': 2},
      }).valueOrNull!;
      expect(value.partialOutput, <String, Object?>{'a/b': 1, '~c': 2});
      expect(value.toWire()['partialOutput'], <String, Object?>{
        'a/b': 1,
        '~c': 2,
      });
    });

    test('partialOutput compares by content, in both argument orders', () {
      InterruptedFailure build(Map<String, Object?> partialOutput) =>
          InterruptedFailure.fromTrusted(
            message: 'm',
            isRetryable: false,
            partialOutput: partialOutput,
          );
      final left = build(<String, Object?>{
        'n': 1,
        'nested': <String, Object?>{'deep': true},
      });
      final same = build(<String, Object?>{
        'n': 1,
        'nested': <String, Object?>{'deep': true},
      });
      final different = build(<String, Object?>{
        'n': 1,
        'nested': <String, Object?>{'deep': false},
      });
      expect(identical(left.partialOutput, same.partialOutput), isFalse);
      expect(left, same);
      expect(same, left);
      expect(left == same, isTrue);
      expect(left, isNot(different));
      expect(different, isNot(left));
      expect(left.hashCode, same.hashCode);
    });

    test('a composite keeps its decoded failures under bracket pointers', () {
      final wire = <String, Object?>{
        'kind': 'composite_abort_failure',
        'message': 'm',
        'isRetryable': false,
        'failures': <Object?>[
          <String, Object?>{
            'kind': 'network_failure',
            'message': 'inner',
            'isRetryable': true,
          },
        ],
        'attemptedCompensations': 3,
      };
      final value = CompositeAbortFailure.fromWire(wire).valueOrNull!;
      expect(value.failures, <AppFailure>[
        NetworkFailure.fromTrusted(message: 'inner', isRetryable: true),
      ]);
      expect(value.attemptedCompensations, 3);

      final v = violationsOf(
        CompositeAbortFailure.fromWire(<String, Object?>{
          ...wire,
          'failures': <Object?>[
            <String, Object?>{
              'kind': 'network_failure',
              'message': 1,
              'isRetryable': false,
            },
          ],
        }),
      );
      expect(v.map((f) => f.path), ['/failures[0]/message']);
      expect(v.single.expected, 'String');
    });

    test('a nested failure propagates the caller depth on decode', () {
      final wire = <String, Object?>{
        'kind': 'composite_abort_failure',
        'message': 'm',
        'isRetryable': false,
        'failures': <Object?>[
          <String, Object?>{
            'kind': 'network_failure',
            'message': 'inner',
            'isRetryable': false,
          },
        ],
        'attemptedCompensations': 0,
      };
      final v = violationsOf(AppFailure.fromWire(wire, maxDepth: 0));
      expect(v.single.path, '/failures[0]');
      expect(v.single.code, 'max_depth_exceeded');
      expect(v.single.expected, 'depth <= 0');
      expect(v.single.actual, 'depth 1');
      expect(
        AppFailure.fromWire(wire, maxDepth: 1).valueOrNull,
        isA<CompositeAbortFailure>(),
        reason: 'depth 1 is inside a maxDepth of 1',
      );
    });

    test('a nested failure propagates the caller depth on encode', () {
      final composite = CompositeAbortFailure.fromTrusted(
        message: 'm',
        isRetryable: false,
        failures: <AppFailure>[
          NetworkFailure.fromTrusted(message: 'inner', isRetryable: false),
        ],
        attemptedCompensations: 0,
      );
      expect(() => composite.toWire(maxDepth: 0), throwsA(isA<StateError>()));
      expect(
        composite.toWire(maxDepth: 1),
        containsPair('failures', isA<List<Object?>>()),
      );
      expect(
        CompositeAbortFailure.fromTrusted(
          message: 'm',
          isRetryable: false,
          failures: const <AppFailure>[],
          attemptedCompensations: 0,
        ).toWire(maxDepth: 0)['failures'],
        isEmpty,
        reason: 'an empty list never recurses',
      );
    });
  });

  group('copyWith sentinel', () {
    test('an explicit null clears nullable fields and keeps the rest', () {
      final original = NetworkFailure.fromTrusted(
        message: 'm',
        traceId: 't',
        isRetryable: true,
        code: 'c',
      );
      expect(original.copyWith(), original);
      expect(original.copyWith(message: 'm2').message, 'm2');
      // The generated `copyWith` defaults each NULLABLE parameter to a sentinel
      // so it can tell an omitted argument from an explicit null: passing null
      // clears traceId/code. The NON-NULLABLE parameters (message, isRetryable)
      // are compared with `== null`, so a null argument is read as "keep the
      // current value" rather than clearing anything.
      expect(original.copyWith(traceId: null).traceId, isNull);
      expect(original.copyWith(code: null).code, isNull);
      expect(original.copyWith(message: null).message, 'm');
      expect(original.copyWith(isRetryable: null).isRetryable, isTrue);
      expect(original.copyWith(isRetryable: false).isRetryable, isFalse);
    });

    test('violations replace independently of the scalar fields', () {
      final original = BoundaryViolationFailure.fromTrusted(
        message: 'm',
        violations: <FieldViolation>[
          FieldViolation(path: '/a', expected: 'e', actual: 'a'),
        ],
        isRetryable: false,
      );
      expect(original.copyWith().violations, hasLength(1));
      expect(
        original
            .copyWith(
              violations: <FieldViolation>[
                FieldViolation(path: '/b', expected: 'e', actual: 'a'),
                FieldViolation(path: '/c', expected: 'e', actual: 'a'),
              ],
            )
            .violations,
        hasLength(2),
      );
      expect(original.copyWith().message, 'm');
    });
  });

  group('mock seeder constants', () {
    test('each variant seeds its fields from the documented offsets', () {
      for (final tag in _variants.keys) {
        final single = switch (tag) {
          'network_failure' => NetworkFailureMockData.single(seed: 3),
          'rate_limit_failure' => RateLimitFailureMockData.single(seed: 3),
          'timeout_failure' => TimeoutFailureMockData.single(seed: 3),
          'boundary_violation_failure' =>
            BoundaryViolationFailureMockData.single(seed: 3),
          'cancelled_failure' => CancelledFailureMockData.single(seed: 3),
          'interrupted_failure' => InterruptedFailureMockData.single(seed: 3),
          'conflict_failure' => ConflictFailureMockData.single(seed: 3),
          'not_found_failure' => NotFoundFailureMockData.single(seed: 3),
          'policy_denied_failure' => PolicyDeniedFailureMockData.single(
            seed: 3,
          ),
          'unauthenticated_failure' => UnauthenticatedFailureMockData.single(
            seed: 3,
          ),
          'storage_failure' => StorageFailureMockData.single(seed: 3),
          'composite_abort_failure' => CompositeAbortFailureMockData.single(
            seed: 3,
          ),
          'unexpected_failure' => UnexpectedFailureMockData.single(seed: 3),
          'sync_cursor_rejected_failure' =>
            SyncCursorRejectedFailureMockData.single(seed: 3),
          _ => throw StateError('unknown variant tag: $tag'),
        };
        expect(single.message, 'message-3', reason: tag);
        expect(single.traceId, 'traceid-3', reason: tag);
        expect(single.code, 'code-3', reason: tag);
        expect(
          single is InterruptedFailure ? single.requestId : null,
          single is InterruptedFailure ? 'requestid-3' : isNull,
          reason: '$tag seeds requestId only on the interrupted variant',
        );
        // `(seed + 248) % 2 == 0` is the retryable rule; 3 + 248 is odd.
        expect(single.isRetryable, isFalse, reason: tag);
      }
      expect(
        NetworkFailureMockData.single(seed: 4).isRetryable,
        isTrue,
        reason: '4 + 248 is even, so the parity rule flips to retryable',
      );
      expect(
        InterruptedFailureMockData.single(seed: 3).partialOutput,
        isEmpty,
        reason: 'the interrupted seeder starts from an empty payload',
      );
      expect(
        CompositeAbortFailureMockData.single(seed: 3).attemptedCompensations,
        3 % 97 + 997,
        reason: 'the composite seeder folds the seed onto 997',
      );
      expect(
        CompositeAbortFailureMockData.single(seed: 100).attemptedCompensations,
        100 % 97 + 997,
        reason: 'the modulus wraps before the offset',
      );
    });

    test('the union mock rotates through all fourteen variants', () {
      final kinds = AppFailureMockData.list(count: 28)
          .map((f) => f.runtimeType)
          .toList();
      expect(kinds.take(14).toSet(), hasLength(14));
      expect(kinds.sublist(0, 14), kinds.sublist(14, 28));
    });

    test('list() defaults to ten entries and honours a count', () {
      expect(AppFailureMockData.list(), hasLength(10));
      expect(AppFailureMockData.list(count: 3), hasLength(3));
      expect(AppFailureMockData.list(count: 0), isEmpty);
      expect(NetworkFailureMockData.list(), hasLength(10));
      expect(BoundaryViolationFailureMockData.list(), hasLength(10));
      // Every leaf's own `list({int count = 10})` default, not just the two
      // above: a `10` -> `-10` mutant is only reachable from a no-argument
      // call, and `List.generate(-10, …)` throws rather than returning ten.
      for (final leaf in <int Function()>[
        () => TimeoutFailureMockData.list().length,
        () => CancelledFailureMockData.list().length,
        () => InterruptedFailureMockData.list().length,
        () => ConflictFailureMockData.list().length,
        () => NotFoundFailureMockData.list().length,
        () => PolicyDeniedFailureMockData.list().length,
        () => RateLimitFailureMockData.list().length,
        () => UnauthenticatedFailureMockData.list().length,
        () => StorageFailureMockData.list().length,
        () => UnexpectedFailureMockData.list().length,
        () => SyncCursorRejectedFailureMockData.list().length,
        () => CompositeAbortFailureMockData.list().length,
      ]) {
        expect(leaf(), 10);
      }
      expect(
        BoundaryViolationFailureMockData.single(seed: 0).violations,
        isEmpty,
      );
    });

    test('every mock value survives the wire and stays a valid failure', () {
      for (final failure in AppFailureMockData.list(count: 20)) {
        expect(AppFailure.fromWire(failure.toWire()).valueOrNull, failure);
        expect(failure.message, isNotEmpty);
      }
    });
  });

  // `Object.hashAll` combines its arguments in order, so the generated field
  // order is only observable against an explicitly built combination: an
  // equality assertion moves both sides together and cannot see a reordering.
  group('hashCode field order', () {
    // The fields every leaf hashes, in DECLARATION order, with the optional
    // ones marked so the canonical value below can supply `null`. Derived from
    // the same per-variant table the wire rows read, so a reordered field in
    // the generated part fails here instead of drifting.
    const collections = <String>{'violations', 'failures', 'partialOutput'};
    // The fields each leaf declares BEYOND the shared four, in declaration
    // order (required and optional alike), mirroring `app_failure.dart`.
    const leafExtras = <String, List<String>>{
      'network_failure': <String>[
        'statusCode',
        'retryAfter',
        'requestUri',
        'reason',
        'vendorCode',
      ],
      'rate_limit_failure': <String>['retryAfter', 'scope'],
      'unauthenticated_failure': <String>['provider', 'renewalHint'],
      'boundary_violation_failure': <String>['violations'],
      'interrupted_failure': <String>['requestId', 'partialOutput'],
      'composite_abort_failure': <String>['failures', 'attemptedCompensations'],
    };
    List<Object?> canonicalHashPayload(String tag) {
      final wire = _wire(tag);
      final names = <String>[
        'message',
        'traceId',
        'isRetryable',
        'code',
        ...leafExtras[tag] ?? const <String>[],
      ];
      // Mirror the generator exactly: a collection-typed field is ALWAYS
      // wrapped in `ZorphyCollections.hash(fieldValue)` — including when the
      // field is null (the helper hashes `null` itself) — while a scalar
      // optional field the wire omitted contributes `null` directly.
      Object? fieldValue(String name) =>
          wire.containsKey(name) ? wire[name] : null;
      return <Object?>[
        for (final name in names)
          if (collections.contains(name))
            ZorphyCollections.hash(fieldValue(name))
          else
            fieldValue(name),
      ];
    }

    for (final entry in _variants.entries) {
      test('${entry.value}.hashCode hashes the declared field order', () {
        expect(
          _build(entry.key, message: 'm').hashCode,
          Object.hashAll(canonicalHashPayload(entry.key)),
          reason: entry.key,
        );
      });
    }
  });

  // The generated `copyWith` reads "argument omitted" as "keep the current
  // value". Asserting only the supplied argument leaves the opposite polarity
  // (`==` -> `!=`) alive: it throws on the omitted argument instead of keeping
  // it, which no set-a-field assertion ever provokes.
  group('copyWith sentinel per leaf', () {
    for (final entry in _variants.entries) {
      test(
        '${entry.value}.copyWith keeps omitted fields, applies supplied',
        () {
          final base = _build(entry.key, message: 'm', retry: true);
          expect(_copyWith(entry.value, base), base, reason: entry.key);
          expect(
            _copyWith(entry.value, base, message: 'm2'),
            _build(entry.key, message: 'm2', retry: true),
            reason: entry.key,
          );
          expect(
            _copyWith(entry.value, base, isRetryable: false).isRetryable,
            isFalse,
            reason: entry.key,
          );
          expect(
            _copyWith(entry.value, base, message: null).message,
            'm',
            reason: entry.key,
          );
        },
      );
    }
  });

  // `AppFailure.from` is the kernel's only normalization point and the record
  // is the only place the raw error and its throw site survive, so deleting
  // the `_failureLog.warning(...)` call (`removeVoidCall2`) leaves every other
  // assertion in this suite green.
  group('normalization log', () {
    test(
      'a raw error is surfaced through a structured WARNING record',
      () async {
        final records = <LogRecord>[];
        final sub = Logger('zuraffa_core.failure').onRecord.listen(records.add);
        addTearDown(sub.cancel);

        final error = FormatException('bad');
        final trace = StackTrace.current;
        final failure = AppFailure.from(error, trace);
        await pumpEventQueue();

        expect(records, hasLength(1));
        expect(records.single.level, Level.WARNING);
        expect(
          records.single.message,
          'Normalizing a raw error into an AppFailure',
        );
        expect(records.single.error, same(error));
        expect(records.single.stackTrace, same(trace));
        expect(failure, isA<UnexpectedFailure>());
      },
    );

    test('an already-typed failure is returned without logging', () async {
      final records = <LogRecord>[];
      final sub = Logger('zuraffa_core.failure').onRecord.listen(records.add);
      addTearDown(sub.cancel);

      final typed = NetworkFailure.fromTrusted(
        message: 'm',
        isRetryable: false,
      );
      expect(AppFailure.from(typed), same(typed));
      await pumpEventQueue();

      expect(records, isEmpty);
    });
  });
}
