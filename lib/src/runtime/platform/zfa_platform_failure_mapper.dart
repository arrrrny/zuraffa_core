/// The deterministic platform-error taxonomy: one mapper from raw
/// platform/channel/missing-plugin/native errors to the typed
/// `AppFailure`/`Result` vocabulary (zuraffa_core#362).
///
/// A platform boundary is where foreign error shapes arrive: Flutter's
/// `PlatformException` and `MissingPluginException`, FFI's argument and state
/// errors, WASM traps. None of them may cross the boundary as a raw exception
/// (AGENTS.md rule 4), and the kernel cannot import any of them (the
/// dependency floor forbids Flutter, and `dart:ffi` types carry no common
/// supertype). So classification is by EXACT runtime type name, the same
/// identity `zfaTransportErrorTypeNames` uses for transport errors.
library;

import 'dart:async';

import 'package:meta/meta.dart';

import '../context/zfa_context.dart';
import '../failure/app_failure.dart';
import '../failure/result.dart';

/// The [AppFailure.code] a missing platform implementation maps to.
///
/// A `MissingPluginException` means the federated implementation was never
/// registered for this OS, so the failure is a not-found one: retrying the
/// same call cannot succeed until `registerWith()` runs.
const String zfaPlatformMissingPluginCode = 'platform_missing_plugin';

/// The [AppFailure.code] a platform-channel error maps to.
///
/// A `PlatformException` is the OS side answering with an error: the channel
/// is there and the call failed, which is an unexpected (non-retryable)
/// failure until the platform's own code says otherwise.
const String zfaPlatformChannelErrorCode = 'platform_channel_error';

/// The [AppFailure.code] an unrecognized native/FFI/WASM error maps to.
const String zfaPlatformNativeErrorCode = 'platform_native_error';

/// Runtime type names that identify a missing platform implementation.
///
/// Flutter spells it `MissingPluginException`; the `...Error` spelling is the
/// same defect from a newer host. Matched exactly, like the transport set.
const Set<String> _missingPluginTypeNames = <String>{
  'MissingPluginException',
  'MissingPluginError',
};

/// Runtime type names that identify an OS-side channel error.
const Set<String> _channelErrorTypeNames = <String>{
  'PlatformException',
  'PlatformError',
};

/// Maps any error a platform/FFI/WASM call can throw to a typed [AppFailure].
///
/// The mapping is total and deterministic:
/// - an existing [AppFailure] is returned unchanged (idempotent);
/// - a [ZfaContextAbortedException] unwraps to its typed failure, so a
///   cooperative cancel stays a cancel;
/// - a [TimeoutException] becomes a retryable [TimeoutFailure];
/// - a missing-plugin error ([_missingPluginTypeNames]) becomes a
///   [NotFoundFailure] carrying [zfaPlatformMissingPluginCode];
/// - a channel error ([_channelErrorTypeNames]) becomes an
///   [UnexpectedFailure] carrying [zfaPlatformChannelErrorCode];
/// - anything else (FFI argument/state errors, WASM traps) becomes an
///   [UnexpectedFailure] carrying [zfaPlatformNativeErrorCode].
///
/// There is no path that rethrows: the mapper's answer is always an [Err].
@immutable
final class ZfaPlatformFailureMapper {
  /// Creates the mapper. It is stateless, so a single `const` instance is the
  /// canonical one.
  const ZfaPlatformFailureMapper();

  /// The typed failure for [error], wrapped in an [Err].
  Result<T, AppFailure> map<T>(Object error) {
    if (error is AppFailure) return Result.err(error);
    if (error is ZfaContextAbortedException) return Result.err(error.failure);
    if (error is TimeoutException) {
      return Result.err(AppFailure.timeout(message: error.toString()));
    }
    final typeName = error.runtimeType.toString();
    if (_missingPluginTypeNames.contains(typeName)) {
      return Result.err(
        AppFailure.notFound(
          message: error.toString(),
          code: zfaPlatformMissingPluginCode,
        ),
      );
    }
    if (_channelErrorTypeNames.contains(typeName)) {
      return Result.err(
        AppFailure.unexpected(
          message: error.toString(),
          code: zfaPlatformChannelErrorCode,
        ),
      );
    }
    return Result.err(
      AppFailure.unexpected(
        message: error.toString(),
        code: zfaPlatformNativeErrorCode,
      ),
    );
  }
}
