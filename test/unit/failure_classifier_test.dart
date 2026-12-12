import 'dart:async';
import 'dart:io';

import 'package:test/test.dart';
import 'package:zuraffa_core/zuraffa_core.dart';

/// A probe standing in for a transport package's own exception, e.g.
/// `dart_curl`'s `CurlException`. The kernel cannot import it, so a host
/// registers it by its runtime type name.
final class CurlException implements Exception {
  CurlException(this.code);

  final int code;

  @override
  String toString() => 'CurlException($code)';
}

void main() {
  group('ZfaCallbackFailureClassifier', () {
    test('classifies through the callback it was built from', () {
      final classifier = ZfaCallbackFailureClassifier<AppFailure>(
        (error, stackTrace) => error is StateError
            ? AppFailure.conflict(message: error.message)
            : null,
      );

      expect(
        classifier.classify(StateError('race'), null),
        isA<ConflictFailure>(),
      );
      expect(classifier.classify(Exception('other'), null), isNull);
    });
  });

  group('ZfaChainedFailureClassifier', () {
    test('the first non-null match wins in registration order', () {
      final chain = ZfaChainedFailureClassifier<AppFailure>([
        ZfaCallbackFailureClassifier<AppFailure>(
          (error, _) => error is StateError
              ? AppFailure.conflict(message: 'first')
              : null,
        ),
        ZfaCallbackFailureClassifier<AppFailure>(
          (error, _) => error is StateError
              ? AppFailure.notFound(message: 'second')
              : null,
        ),
      ]);

      expect(chain.classify(StateError('x'), null), isA<ConflictFailure>());
    });

    test('a miss falls through to the next classifier, then to null', () {
      final seen = <String>[];
      final chain = ZfaChainedFailureClassifier<AppFailure>([
        ZfaCallbackFailureClassifier<AppFailure>((_, _) {
          seen.add('a');
          return null;
        }),
        ZfaCallbackFailureClassifier<AppFailure>((_, _) {
          seen.add('b');
          return null;
        }),
      ]);

      expect(chain.classify(Exception('x'), null), isNull);
      expect(seen, <String>['a', 'b']);
    });

    test('an empty chain classifies nothing', () {
      final chain = ZfaChainedFailureClassifier<AppFailure>(const []);

      expect(chain.classify(Exception('x'), null), isNull);
      expect(chain.classifiers, isEmpty);
    });

    test('snapshots its list and exposes it unmodifiable', () {
      final source = <ZfaFailureClassifier<AppFailure>>[
        ZfaCallbackFailureClassifier<AppFailure>((_, _) => null),
      ];
      final chain = ZfaChainedFailureClassifier<AppFailure>(source);

      source.add(ZfaCallbackFailureClassifier<AppFailure>((_, _) => null));

      expect(chain.classifiers, hasLength(1));
      expect(
        () => chain.classifiers.add(
          ZfaCallbackFailureClassifier<AppFailure>((_, _) => null),
        ),
        throwsUnsupportedError,
      );
    });
  });

  group('ZfaRuntimeTypeFailureClassifier', () {
    test('matches the exact runtime type name', () {
      final classifier = ZfaRuntimeTypeFailureClassifier<AppFailure>({
        'CurlException': (error, _) => AppFailure.network(
          message: '$error',
          reason: NetworkFailureReason.protocol,
          vendorCode: 'curl',
        ),
      });

      final hit = classifier.classify(CurlException(28), null);
      expect(hit, isA<NetworkFailure>());
      expect((hit! as NetworkFailure).vendorCode, 'curl');
      expect(classifier.classify(StateError('x'), null), isNull);
      // Substring / supertype names do not match: the key is the EXACT name.
      expect(classifier.classify(SubCurlException(), null), isNull);
    });

    test('snapshots its registry', () {
      final registry = <String, AppFailure Function(Object, StackTrace?)>{
        'CurlException': (error, _) => AppFailure.unexpected(message: '$error'),
      };
      final classifier = ZfaRuntimeTypeFailureClassifier<AppFailure>(registry);
      registry.remove('CurlException');

      expect(
        classifier.classify(CurlException(1), null),
        isA<UnexpectedFailure>(),
      );
    });
  });

  group('ZfaTransportFailureClassifier', () {
    test('recognizes the kernel transport names and builds the failure', () {
      final classifier = ZfaTransportFailureClassifier<AppFailure>(
        (message) => AppFailure.network(
          message: message,
          reason: NetworkFailureReason.connect,
        ),
      );

      final socket = classifier.classify(
        const SocketException('offline'),
        null,
      );
      expect(socket, isA<NetworkFailure>());
      expect((socket! as NetworkFailure).reason, NetworkFailureReason.connect);

      final client = classifier.classify(ClientException('reset'), null);
      expect(client, isA<NetworkFailure>());
      expect(client!.message, contains('reset'));

      expect(classifier.classify(StateError('x'), null), isNull);
    });
  });

  group('AppFailure.from classifier integration', () {
    test('a classifier hit wins over the default classification', () {
      final failure = AppFailure.from(
        StateError('tea pot'),
        null,
        ZfaCallbackFailureClassifier<AppFailure>(
          (error, _) => AppFailure.network(
            message: 'classified: $error',
            reason: NetworkFailureReason.protocol,
            vendorCode: 'vendor_42',
          ),
        ),
      );

      expect(failure, isA<NetworkFailure>());
      final network = failure as NetworkFailure;
      expect(network.reason, NetworkFailureReason.protocol);
      expect(network.vendorCode, 'vendor_42');
    });

    test('a classifier miss falls back to the default classification', () {
      final failure = AppFailure.from(
        const SocketException('offline'),
        null,
        ZfaCallbackFailureClassifier<AppFailure>((_, _) => null),
      );

      expect(failure, isA<NetworkFailure>());
      expect(failure.isRetryable, isTrue);
    });

    test('without a classifier the default mapping is unchanged', () {
      expect(AppFailure.from(TimeoutException('slow')), isA<TimeoutFailure>());
      expect(AppFailure.from(FormatException('bad')), isA<UnexpectedFailure>());
      expect(
        AppFailure.from(const SocketException('offline')),
        isA<NetworkFailure>(),
      );
    });

    test('the classifier is never consulted for an already-typed failure', () {
      var consulted = 0;
      final classifier = ZfaCallbackFailureClassifier<AppFailure>((_, _) {
        consulted++;
        return null;
      });
      final original = AppFailure.timeout(message: 't');

      expect(AppFailure.from(original, null, classifier), same(original));
      expect(consulted, 0);
    });

    test('the error and stack trace reach the classifier unchanged', () {
      Object? seenError;
      StackTrace? seenTrace;
      final error = Exception('x');
      final trace = StackTrace.current;

      AppFailure.from(
        error,
        trace,
        ZfaCallbackFailureClassifier<AppFailure>((e, s) {
          seenError = e;
          seenTrace = s;
          return null;
        }),
      );

      expect(seenError, same(error));
      expect(seenTrace, same(trace));
    });

    test('the classifier may return a variant the default never produces', () {
      final failure = AppFailure.from(
        Exception('x'),
        null,
        ZfaCallbackFailureClassifier<AppFailure>(
          (_, _) => AppFailure.policyDenied(message: 'denied'),
        ),
      );

      expect(failure, isA<PolicyDeniedFailure>());
    });
  });

  group('zero ZfaContext coupling', () {
    test('the classifier source never imports or names the context tier', () {
      final source = File('lib/src/runtime/failure/failure_classifier.dart')
          .readAsStringSync();
      // Strip comments: the doc may NAME ZfaContext to say it is not used,
      // but no code may reference it.
      final code = source
          .split('\n')
          .map((line) {
            final index = line.indexOf('//');
            return index < 0 ? line : line.substring(0, index);
          })
          .join('\n');

      expect(code, isNot(contains('zfa_context')));
      expect(code, isNot(contains('ZfaContext')));
    });
  });
}

/// A different runtime type name that merely CONTAINS the registered one.
final class SubCurlException extends CurlException {
  SubCurlException() : super(7);
}

/// A probe standing in for `package:http`'s `ClientException` (same name).
final class ClientException implements Exception {
  ClientException(this.message);

  final String message;

  @override
  String toString() => 'ClientException: $message';
}
