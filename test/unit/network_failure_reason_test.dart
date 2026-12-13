import 'package:test/test.dart';
import 'package:zuraffa_core/zuraffa_core.dart';

void main() {
  group('NetworkFailureReason', () {
    test('is the finite transport vocabulary, in declaration order', () {
      expect(NetworkFailureReason.values, <NetworkFailureReason>[
        NetworkFailureReason.dns,
        NetworkFailureReason.tls,
        NetworkFailureReason.connect,
        NetworkFailureReason.protocol,
        NetworkFailureReason.redirect,
        NetworkFailureReason.reset,
        NetworkFailureReason.offline,
        NetworkFailureReason.unknown,
      ]);
    });

    test('every name is a lowercase single word', () {
      for (final reason in NetworkFailureReason.values) {
        expect(reason.name, matches(RegExp(r'^[a-z]+$')));
      }
    });
  });

  group('NetworkFailure carries the transport discriminator', () {
    test('AppFailure.network forwards reason and vendorCode', () {
      final failure = AppFailure.network(
        message: 'curl: (28) Operation timed out',
        reason: NetworkFailureReason.connect,
        vendorCode: 'curl_28',
        statusCode: 504,
        retryAfter: const Duration(seconds: 3),
        requestUri: Uri.parse('https://api.example.test/v1/items'),
      );

      expect(failure, isA<NetworkFailure>());
      final network = failure as NetworkFailure;
      expect(network.reason, NetworkFailureReason.connect);
      expect(network.vendorCode, 'curl_28');
      expect(network.statusCode, 504);
      expect(network.retryAfter, const Duration(seconds: 3));
      expect(
        network.requestUri,
        Uri.parse('https://api.example.test/v1/items'),
      );
    });

    test('reason and vendorCode round-trip the wire', () {
      final original = NetworkFailure.fromTrusted(
        message: 'connection reset by peer',
        isRetryable: true,
        reason: NetworkFailureReason.reset,
        vendorCode: 'ECONNRESET',
      );

      final decoded = NetworkFailure.fromWire(
        Map<String, Object?>.of(original.toWire()),
      ).getOrThrow();

      expect(decoded, original);
      expect(decoded.reason, NetworkFailureReason.reset);
      expect(decoded.vendorCode, 'ECONNRESET');
      expect(decoded.hashCode, original.hashCode);
    });

    test('both fields default to null, and null survives the wire', () {
      final bare = AppFailure.network(message: 'offline');
      expect((bare as NetworkFailure).reason, isNull);
      expect(bare.vendorCode, isNull);

      final decoded = NetworkFailure.fromWire(
        Map<String, Object?>.of(bare.toWire()),
      ).getOrThrow();
      expect(decoded, bare);

      final omitted = Map<String, Object?>.of(bare.toWire())
        ..remove('reason')
        ..remove('vendorCode');
      final tolerant = NetworkFailure.fromWire(omitted).getOrThrow();
      expect(tolerant.reason, isNull);
      expect(tolerant.vendorCode, isNull);
    });

    test('reason separates value equality and copyWith', () {
      final base = NetworkFailure.fromTrusted(message: 'm', isRetryable: true);
      final dns = base.copyWith(reason: NetworkFailureReason.dns);
      final tls = base.copyWith(reason: NetworkFailureReason.tls);

      expect(dns, isNot(equals(base)));
      expect(dns, isNot(equals(tls)));
      expect(dns.hashCode, isNot(equals(base.hashCode)));
      expect(dns.copyWith(reason: null).reason, isNull);
      expect(base.copyWith(vendorCode: 'v').vendorCode, 'v');
    });

    test('the spec leaf mirrors the same fields', () {
      final spec = $AppFailure.network(
        message: 'm',
        reason: NetworkFailureReason.tls,
        vendorCode: 'tls_handshake',
      );

      expect(spec, isA<$NetworkFailure>());
      final leaf = spec as $NetworkFailure;
      expect(leaf.reason, NetworkFailureReason.tls);
      expect(leaf.vendorCode, 'tls_handshake');
    });
  });
}
