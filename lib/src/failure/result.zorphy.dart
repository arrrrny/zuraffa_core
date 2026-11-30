part of 'result.dart';

// ignore_for_file: UNNECESSARY_CAST
// ignore_for_file: type=lint
final class _ZorphyCopyWithSentinel {
  const _ZorphyCopyWithSentinel();
}

const Object _sentinel = _ZorphyCopyWithSentinel();
bool _zorphyCopyWithIdentical(Object? a, Object? b) {
  return identical(a, b);
}

sealed class AsyncSlice<T> implements ZorphyUnionBase {
  const AsyncSlice();

  const factory AsyncSlice.ready({required T value}) = SliceReady.fromTrusted;

  const factory AsyncSlice.failed({required AppFailure failure, T? staleData}) =
      SliceFailed.fromTrusted;
}

final class SliceReady<T> extends AsyncSlice<T> implements ZorphyUnionBase {
  const SliceReady.fromTrusted({required this.value});

  final T value;

  SliceReadyCopyWith<T> get copyWith => _SliceReadyCopyWith<T>(this);

  @override
  bool operator ==(Object other) {
    if (identical(this, other)) return true;
    return other is SliceReady &&
        ZorphyCollections.equals(this.value, other.value);
  }

  @override
  int get hashCode => Object.hashAll([ZorphyCollections.hash(value)]);

  @override
  String toString() => 'SliceReady(value: $value)';
}

abstract interface class SliceReadyCopyWith<T> {
  SliceReady<T> call({T? value});
}

final class _SliceReadyCopyWith<T> implements SliceReadyCopyWith<T> {
  const _SliceReadyCopyWith(this._value);

  final SliceReady<T> _value;

  @override
  SliceReady<T> call({Object? value}) {
    _value;
    return SliceReady<T>.fromTrusted(
      value: value == null ? _value.value : value as T,
    );
  }
}

final class SliceFailed<T> extends AsyncSlice<T> implements ZorphyUnionBase {
  const SliceFailed.fromTrusted({required this.failure, this.staleData});

  final AppFailure failure;

  final T? staleData;

  SliceFailedCopyWith<T> get copyWith => _SliceFailedCopyWith<T>(this);

  @override
  bool operator ==(Object other) {
    if (identical(this, other)) return true;
    return other is SliceFailed &&
        this.failure == other.failure &&
        ZorphyCollections.equals(this.staleData, other.staleData);
  }

  @override
  int get hashCode =>
      Object.hashAll([failure, ZorphyCollections.hash(staleData)]);

  @override
  String toString() => 'SliceFailed(failure: $failure, staleData: $staleData)';
}

abstract interface class SliceFailedCopyWith<T> {
  SliceFailed<T> call({AppFailure? failure, T? staleData});
}

final class _SliceFailedCopyWith<T> implements SliceFailedCopyWith<T> {
  const _SliceFailedCopyWith(this._value);

  final SliceFailed<T> _value;

  @override
  SliceFailed<T> call({Object? failure, Object? staleData = _sentinel}) {
    _value;
    return SliceFailed<T>.fromTrusted(
      failure: failure == null ? _value.failure : failure as AppFailure,
      staleData: _zorphyCopyWithIdentical(staleData, _sentinel)
          ? _value.staleData
          : staleData as T?,
    );
  }
}

final class SliceLoading<T> extends AsyncSlice<T> implements ZorphyValueBase {
  const SliceLoading.fromTrusted();

  const SliceLoading();

  SliceLoadingCopyWith<T> get copyWith => _SliceLoadingCopyWith<T>(this);

  @override
  bool operator ==(Object other) {
    if (identical(this, other)) return true;
    return other is SliceLoading;
  }

  @override
  int get hashCode => runtimeType.hashCode;

  @override
  String toString() => 'SliceLoading';
}

abstract interface class SliceLoadingCopyWith<T> {
  SliceLoading<T> call();
}

final class _SliceLoadingCopyWith<T> implements SliceLoadingCopyWith<T> {
  const _SliceLoadingCopyWith(this._value);

  final SliceLoading<T> _value;

  @override
  SliceLoading<T> call() {
    _value;
    return SliceLoading<T>.fromTrusted();
  }
}


extension AsyncSliceWhenE<T> on AsyncSlice<T> {
  TResult when<TResult>({
    required TResult Function(SliceReady<T>) sliceReady,
    required TResult Function(SliceFailed<T>) sliceFailed,
    required TResult Function(SliceLoading<T>) sliceLoading,
  }) {
    return switch (this) {
      SliceReady<T> value => sliceReady(value),
      SliceFailed<T> value => sliceFailed(value),
      SliceLoading<T> value => sliceLoading(value),
    };
  }

  TResult maybeWhen<TResult>({
    TResult Function(SliceReady<T>)? sliceReady,
    TResult Function(SliceFailed<T>)? sliceFailed,
    TResult Function(SliceLoading<T>)? sliceLoading,
    required TResult Function() orElse,
  }) {
    final self = this;
    if (self is SliceReady<T>) {
      final callback = sliceReady;
      return callback == null ? orElse() : callback(self);
    }
    if (self is SliceFailed<T>) {
      final callback = sliceFailed;
      return callback == null ? orElse() : callback(self);
    }
    if (self is SliceLoading<T>) {
      final callback = sliceLoading;
      return callback == null ? orElse() : callback(self);
    }
    return orElse();
  }
}


extension SliceReadyMorphing<T> on SliceReady<T> {
  SliceFailed<T> changeToSliceFailed({
    required AppFailure failure,
    T? staleData,
  }) {
    return SliceFailed<T>.fromTrusted(failure: failure, staleData: staleData);
  }

  SliceLoading<T> changeToSliceLoading() {
    return SliceLoading<T>.fromTrusted();
  }
}

extension SliceFailedMorphing<T> on SliceFailed<T> {
  SliceReady<T> changeToSliceReady({required T value}) {
    return SliceReady<T>.fromTrusted(value: value);
  }

  SliceLoading<T> changeToSliceLoading() {
    return SliceLoading<T>.fromTrusted();
  }
}

extension SliceLoadingMorphing<T> on SliceLoading<T> {
  SliceReady<T> changeToSliceReady({required T value}) {
    return SliceReady<T>.fromTrusted(value: value);
  }

  SliceFailed<T> changeToSliceFailed({
    required AppFailure failure,
    T? staleData,
  }) {
    return SliceFailed<T>.fromTrusted(failure: failure, staleData: staleData);
  }
}
