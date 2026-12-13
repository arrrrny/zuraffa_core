import 'package:zorphy_annotation/zorphy_annotation.dart';

import 'package:zuraffa_core/runtime.dart';

part 'async_slice.zorphy.dart';

/// A generic value codec: how to render a [T] as wire JSON and how to read one
/// back at a trust boundary.
///
/// [AsyncSlice]'s wire form is generic over the slice's element type, so it
/// cannot know how to encode a `T` on its own — the caller supplies a [ZfaCodec]
/// for the element type and the slice codec delegates the carried `data` /
/// `staleData` to it.
@immutable
final class ZfaCodec<T> {
  /// Renders [value] as its wire JSON form.
  final Object? Function(T value) encode;

  /// Decodes [raw] at the trust boundary, never leaking a raw [TypeError].
  final ZorphyBoundaryResult<T> Function(Object? raw) decode;

  const ZfaCodec({required this.encode, required this.decode});
}

/// A closed async data slice (ZFC-010): the lifecycle of one piece of a
/// feature's state.
///
/// The four variants are [AsyncSliceIdle] (nothing requested yet),
/// [AsyncSliceLoading] (a load is in flight), [AsyncSliceReady] (carrying the
/// loaded [AsyncSliceReady.data], with [AsyncSliceReady.isRefreshing] marking a
/// background refresh that still shows the current data), and
/// [AsyncSliceFailed] (carrying the typed [AppFailure] plus an optional
/// [AsyncSliceFailed.staleData] — the last good value, if any).
///
/// [AsyncSlice] is `sealed`, so a `switch` over it is exhaustive with no
/// default arm. The leaves are built through the generated redirecting
/// factories (`AsyncSlice.idle()`, `AsyncSlice.ready(data: …)`, …).
///
/// [Result.toAsyncSlice] never produces [AsyncSliceIdle] or [AsyncSliceLoading];
/// those exist for the async data-loading states that surround a [Result].
@ZorphyUnion()
@immutable
abstract class $AsyncSlice<T> {
  /// A slice that has not been requested yet.
  factory $AsyncSlice.idle() = $AsyncSliceIdle<T>;

  /// A slice whose load is in flight.
  factory $AsyncSlice.loading() = $AsyncSliceLoading<T>;

  /// A slice carrying the loaded [data].
  factory $AsyncSlice.ready({required T data, required bool isRefreshing}) =
      $AsyncSliceReady<T>;

  /// A slice carrying the [failure] that produced it, plus optional [staleData].
  factory $AsyncSlice.failed({required AppFailure failure, T? staleData}) =
      $AsyncSliceFailed<T>;
}

/// The [AsyncSlice] leaf that has not been requested yet.
@ZorphyValue()
@immutable
class $AsyncSliceIdle<T> implements $AsyncSlice<T> {
  const $AsyncSliceIdle();
}

/// The [AsyncSlice] leaf whose load is in flight.
@ZorphyValue()
@immutable
class $AsyncSliceLoading<T> implements $AsyncSlice<T> {
  const $AsyncSliceLoading();
}

/// The [AsyncSlice] leaf carrying the loaded [data].
@ZorphyValue()
@immutable
class $AsyncSliceReady<T> implements $AsyncSlice<T> {
  final T data;
  final bool isRefreshing;

  const $AsyncSliceReady({required this.data, this.isRefreshing = false});
}

/// The [AsyncSlice] leaf carrying the [failure] and optional [staleData].
@ZorphyValue()
@immutable
class $AsyncSliceFailed<T> implements $AsyncSlice<T> {
  final AppFailure failure;
  final T? staleData;

  const $AsyncSliceFailed({required this.failure, this.staleData});
}

/// Renders this slice as wire JSON, delegating the carried element values to
/// [codec].
///
/// Named `toWireWith`, not `toWire`: zorphy 3.7.0's archetype base declares an
/// instance `toWire`, and an instance member always wins over an extension
/// member of the same name — the generated no-argument encode cannot carry the
/// element codec this one needs, so the codec-aware surface keeps its own name.
/// The generated `toWire` stays available for the base-typed interface call,
/// but it is codec-free: it only encodes primitive payloads of non-failed
/// slices. A failed slice writes its live `AppFailure` object instead of the
/// failure's wire map (so it is not decodable by [asyncSliceFromWire]), and a
/// non-primitive `data` / `staleData` throws `ArgumentError`; use this method
/// for the wire contract. The union-field encode is tracked upstream as
/// arrrrny/zorphy#1039.
extension AsyncSliceWire<T> on AsyncSlice<T> {
  Map<String, Object?> toWireWith({
    required ZfaCodec<T> codec,
    int depth = 0,
    int maxDepth = 64,
  }) {
    if (depth > maxDepth) {
      throw StateError(
        'max_depth_exceeded: depth $depth > maxDepth $maxDepth while encoding AsyncSlice',
      );
    }
    final slice = this;
    switch (slice) {
      case AsyncSliceIdle<T>():
        return <String, Object?>{'kind': 'async_slice_idle'};
      case AsyncSliceLoading<T>():
        return <String, Object?>{'kind': 'async_slice_loading'};
      case AsyncSliceReady<T>(:final data, :final isRefreshing):
        return <String, Object?>{
          'kind': 'async_slice_ready',
          'data': codec.encode(data),
          'isRefreshing': isRefreshing,
        };
      case AsyncSliceFailed<T>(:final failure, :final staleData):
        final map = <String, Object?>{
          'kind': 'async_slice_failed',
          'failure': failure.toWire(depth: depth + 1, maxDepth: maxDepth),
        };
        if (staleData != null) {
          map['staleData'] = codec.encode(staleData);
        }
        return map;
    }
  }
}

/// Decodes a wire map back into an [AsyncSlice], delegating the carried element
/// values to [codec]. Never leaks a raw [TypeError]/[CastError]: a malformed
/// payload answers a [BoundaryErr] naming the offending field.
ZorphyBoundaryResult<AsyncSlice<T>> asyncSliceFromWire<T>(
  Map<String, Object?> raw, {
  required ZfaCodec<T> codec,
  int depth = 0,
  int maxDepth = 64,
}) {
  if (depth > maxDepth) {
    return BoundaryErr<AsyncSlice<T>>(
      targetType: 'AsyncSlice',
      violations: <FieldViolation>[
        FieldViolation(
          path: '',
          expected: 'depth <= $maxDepth',
          actual: 'depth $depth',
          code: 'max_depth_exceeded',
        ),
      ],
    );
  }
  final kind = raw['kind'];
  switch (kind) {
    case 'async_slice_idle':
      return BoundaryOk<AsyncSlice<T>>(AsyncSlice<T>.idle());
    case 'async_slice_loading':
      return BoundaryOk<AsyncSlice<T>>(AsyncSlice<T>.loading());
    case 'async_slice_ready':
      final decoded = codec.decode(raw['data']);
      if (decoded is BoundaryErr<T>) {
        return BoundaryErr<AsyncSlice<T>>(
          targetType: 'AsyncSlice',
          violations: decoded.violations,
        );
      }
      final rawIsRefreshing = raw['isRefreshing'];
      if (rawIsRefreshing != null && rawIsRefreshing is! bool) {
        return BoundaryErr<AsyncSlice<T>>(
          targetType: 'AsyncSlice',
          violations: <FieldViolation>[
            FieldViolation(
              path: '/isRefreshing',
              expected: 'bool',
              actual: rawIsRefreshing.runtimeType.toString(),
            ),
          ],
        );
      }
      final isRefreshing = rawIsRefreshing as bool? ?? false;
      return BoundaryOk<AsyncSlice<T>>(
        AsyncSlice<T>.ready(
          data: (decoded as BoundaryOk<T>).value,
          isRefreshing: isRefreshing,
        ),
      );
    case 'async_slice_failed':
      final rawFailure = raw['failure'];
      if (rawFailure is! Map<String, Object?>) {
        return BoundaryErr<AsyncSlice<T>>(
          targetType: 'AsyncSlice',
          violations: <FieldViolation>[
            FieldViolation(
              path: '/failure',
              expected: 'object',
              actual: rawFailure.runtimeType.toString(),
            ),
          ],
        );
      }
      final failure = appFailureFromWireChecked(
        rawFailure,
        depth: depth + 1,
        maxDepth: maxDepth,
      );
      if (failure is BoundaryErr<AppFailure>) {
        return BoundaryErr<AsyncSlice<T>>(
          targetType: 'AsyncSlice',
          violations: failure.violations,
        );
      }
      T? stale;
      final rawStale = raw['staleData'];
      if (rawStale != null) {
        final decodedStale = codec.decode(rawStale);
        if (decodedStale is BoundaryErr<T>) {
          return BoundaryErr<AsyncSlice<T>>(
            targetType: 'AsyncSlice',
            violations: decodedStale.violations,
          );
        }
        stale = (decodedStale as BoundaryOk<T>).value;
      }
      return BoundaryOk<AsyncSlice<T>>(
        AsyncSlice<T>.failed(
          failure: (failure as BoundaryOk<AppFailure>).value,
          staleData: stale,
        ),
      );
    default:
      return BoundaryErr<AsyncSlice<T>>(
        targetType: 'AsyncSlice',
        violations: <FieldViolation>[
          FieldViolation(
            path: '/kind',
            expected: 'String (one of: async_slice_idle, async_slice_loading, async_slice_ready, async_slice_failed)',
            actual: kind.runtimeType.toString(),
          ),
        ],
      );
  }
}
