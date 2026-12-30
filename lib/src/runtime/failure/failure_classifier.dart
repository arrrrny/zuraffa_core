/// Composable, typed classification of raw errors into the failure
/// vocabulary.
///
/// The kernel's default normalization only recognizes what it can name
/// without importing a transport library (`SocketException`,
/// `ClientException`, `TimeoutException`). A transport package or a host
/// pipeline knows more about its own errors, so it registers a
/// [ZfaFailureClassifier] instead of the kernel growing a hardcoded
/// `runtimeType.toString()` branch per library.
///
/// [ZfaChainedFailureClassifier] composes them in order: the first non-`null`
/// answer wins, and a chain that answers `null` everywhere leaves the
/// kernel's default classification untouched.
///
/// This is host/boundary configuration. It is never a field on `ZfaContext`,
/// which stays pure per-request value state.
library;

import 'app_failure.dart';

/// The exact runtime type names the kernel recognizes as transport errors.
///
/// `SocketException` lives in `dart:io` (allowed only in the link tier) and
/// `package:http`'s `ClientException` is not a kernel dependency, so neither
/// can be named with an `is` check. The runtime type name is the one identity
/// both expose without an import, and this set is its single definition.
const Set<String> zfaTransportErrorTypeNames = <String>{
  'SocketException',
  'ClientException',
};

/// A composable classifier that maps a raw [error] to a typed failure.
///
/// [F] is the failure vocabulary the classifier builds: [AppFailure] at a host
/// boundary, or the `$`-prefixed spec type inside the generator-input
/// declaration. A classifier answers `null` for "not mine" so a
/// [ZfaChainedFailureClassifier] can try the next one; it never throws for an
/// error it does not recognize.
abstract interface class ZfaFailureClassifier<F extends Object> {
  /// The failure [error] maps to, or `null` when this classifier does not
  /// recognize it.
  F? classify(Object error, StackTrace? stackTrace);
}

/// A [ZfaFailureClassifier] backed by a callback.
///
/// The adapter a host uses to register a one-off rule without declaring a
/// class:
///
/// ```dart
/// final classifier = ZfaCallbackFailureClassifier<AppFailure>(
///   (error, stackTrace) => error is CurlException
///       ? AppFailure.network(
///           message: '$error',
///           reason: NetworkFailureReason.reset,
///           vendorCode: 'curl_${error.code}',
///         )
///       : null,
/// );
/// ```
final class ZfaCallbackFailureClassifier<F extends Object>
    implements ZfaFailureClassifier<F> {
  const ZfaCallbackFailureClassifier(this._classify);

  final F? Function(Object error, StackTrace? stackTrace) _classify;

  @override
  F? classify(Object error, StackTrace? stackTrace) =>
      _classify(error, stackTrace);
}

/// A [ZfaFailureClassifier] that tries its [classifiers] in order and answers
/// with the first non-`null` result.
///
/// The list is snapshotted and exposed unmodifiable, so a chain cannot be
/// reconfigured after construction. An empty chain classifies nothing.
final class ZfaChainedFailureClassifier<F extends Object>
    implements ZfaFailureClassifier<F> {
  ZfaChainedFailureClassifier(Iterable<ZfaFailureClassifier<F>> classifiers)
    : classifiers = List<ZfaFailureClassifier<F>>.unmodifiable(classifiers);

  /// The classifiers, in the order they are consulted.
  final List<ZfaFailureClassifier<F>> classifiers;

  @override
  F? classify(Object error, StackTrace? stackTrace) {
    for (final classifier in classifiers) {
      final classified = classifier.classify(error, stackTrace);
      if (classified != null) return classified;
    }
    return null;
  }
}

/// A [ZfaFailureClassifier] dispatching on the EXACT runtime type name.
///
/// The registry is keyed by [Object.runtimeType]'s string, the same identity
/// the kernel's default transport check uses, so a host registers
/// `'CurlException'` and only that exact type matches: a subclass reporting a
/// different name does not. The registry is snapshotted at construction.
final class ZfaRuntimeTypeFailureClassifier<F extends Object>
    implements ZfaFailureClassifier<F> {
  ZfaRuntimeTypeFailureClassifier(
    Map<String, F Function(Object error, StackTrace? stackTrace)> byRuntimeType,
  ) : _byRuntimeType =
          Map<
            String,
            F Function(Object error, StackTrace? stackTrace)
          >.unmodifiable(byRuntimeType);

  final Map<String, F Function(Object error, StackTrace? stackTrace)>
  _byRuntimeType;

  @override
  F? classify(Object error, StackTrace? stackTrace) =>
      _byRuntimeType[error.runtimeType.toString()]?.call(error, stackTrace);
}

/// The kernel's built-in transport recognition as a composable classifier.
///
/// [build] turns the error's message into the failure the host wants (e.g.
/// `(message) => AppFailure.network(message: message)`), while the recognized
/// names stay the single definition in [zfaTransportErrorTypeNames].
final class ZfaTransportFailureClassifier<F extends Object>
    implements ZfaFailureClassifier<F> {
  const ZfaTransportFailureClassifier(this.build);

  /// Builds the failure from the transport error's message.
  final F Function(String message) build;

  @override
  F? classify(Object error, StackTrace? stackTrace) {
    if (!zfaTransportErrorTypeNames.contains(error.runtimeType.toString())) {
      return null;
    }
    return build(error.toString());
  }
}

/// Maps a raw error to a typed [AppFailure], or `null` when it does not
/// recognize it (zuraffa_core#291, zuraffa_core#292).
///
/// A classifier is host/boundary configuration: [AppFailure.from] consults an
/// optional single classifier, and a non-null answer wins over the built-in
/// classification; an ordered list of classifiers is composed by
/// [ZfaChainedFailureClassifier]. It is deliberately NOT carried on `ZfaContext`
/// — a context is per-request value state, while how a host decodes its
/// dependencies' errors is a composition-root decision.
///
/// A classifier must answer a TYPED failure or nothing: it never returns a raw
/// exception, and it never rethrows (AGENTS.md rule 4).
typedef FailureClassifier = AppFailure? Function(
  Object error,
  StackTrace? stackTrace,
);
