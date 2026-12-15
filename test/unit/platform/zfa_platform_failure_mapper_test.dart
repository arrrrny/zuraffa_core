import 'dart:async';

import 'package:test/test.dart';
import 'package:zuraffa_core/runtime.dart';

final class MissingPluginException implements Exception {
  @override
  String toString() => 'MissingPluginException(no implementation registered)';
}

final class PlatformException implements Exception {
  const PlatformException(this.code);

  final String code;

  @override
  String toString() => 'PlatformException($code)';
}

void main() {
  const mapper = ZfaPlatformFailureMapper();

  group('ZfaPlatformFailureMapper', () {
    test('passes an AppFailure through unchanged', () {
      final failure = AppFailure.conflict(message: 'conflict');
      final result = mapper.map<void>(failure);
      expect(result.errorOrNull, same(failure));
    });

    test('unwraps a context abort to its typed failure', () {
      final context = ZfaContext.root();
      context.cancellation.cancel();
      final failure = context.abortFailure!;
      final result = mapper.map<void>(ZfaContextAbortedException(failure));
      expect(result.errorOrNull, same(failure));
      expect(result.errorOrNull, isA<CancelledFailure>());
    });

    test('maps a timeout to a retryable TimeoutFailure', () {
      final result = mapper.map<void>(TimeoutException('slow'));
      expect(result.errorOrNull, isA<TimeoutFailure>());
      expect(result.errorOrNull!.isRetryable, isTrue);
    });

    test('maps a missing-plugin error to a NotFoundFailure', () {
      final result = mapper.map<void>(MissingPluginException());
      expect(result.errorOrNull, isA<NotFoundFailure>());
      expect(result.errorOrNull!.code, zfaPlatformMissingPluginCode);
    });

    test('maps a channel error to an UnexpectedFailure', () {
      final result = mapper.map<void>(const PlatformException('unavailable'));
      expect(result.errorOrNull, isA<UnexpectedFailure>());
      expect(result.errorOrNull!.code, zfaPlatformChannelErrorCode);
    });

    test('maps an unrecognized native error to an UnexpectedFailure', () {
      final result = mapper.map<void>(StateError('ffi misuse'));
      expect(result.errorOrNull, isA<UnexpectedFailure>());
      expect(result.errorOrNull!.code, zfaPlatformNativeErrorCode);
      expect(result.errorOrNull!.message, contains('ffi misuse'));
    });
  });
}
