/// The finite transport-level vocabulary of a [NetworkFailure].
///
/// A transport adapter (a socket client, `dart_curl`, a host HTTP stack)
/// classifies the failure it hit into one of these values instead of leaking a
/// free-form string. The set is closed on purpose: a stable discriminator is
/// what lets a retry policy, a metric dimension or a UI branch switch on the
/// cause without parsing a message.
enum NetworkFailureReason {
  /// The host name did not resolve.
  dns,

  /// The TLS handshake or certificate chain failed.
  tls,

  /// The connection could not be established (refused, unreachable, timed
  /// out before a response).
  connect,

  /// The peer spoke something that is not the expected protocol.
  protocol,

  /// A redirect was refused, looped, or crossed an origin the caller forbids.
  redirect,

  /// An established connection was reset by the peer or an intermediary.
  reset,

  /// The device or host has no active network connectivity.
  offline,

  /// The transport could not name the cause.
  unknown,
}
