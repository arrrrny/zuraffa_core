/// The Layer 1 platform-port seam: a typed, resettable registry for the
/// federated platform plugin every `*_platform_interface` package hands its OS
/// implementations.
///
/// The fleet-wide defect this closes (zuraffa_core#362) is the hand-rolled
/// mutable top-level factory (`_platformPortFactory`) that
/// `zuraffa_permissions`, `zuraffa_notifications`, `zuraffa_file_picker` and
/// `zuraffa_dashboard` each grew: no `reset()`, so state leaks across tests and
/// profiles. A [ZfaPlatformPortRegistry] owns that state instead: one typed
/// slot, a lazy factory, and the two lifecycle operations
/// ([ZfaPlatformPort.dispose] and [resetForTesting]) every consumer needs.
library;

/// A platform implementation with a lifecycle.
///
/// Every federated platform adapter (an `_android` / `_ios` / `_macos` /
/// `_web` implementation, an FFI binding, a WASM adapter) releases native
/// handles, channel registrations or subscriptions when it goes away. This is
/// the contract for that release, and it is deliberately the ONLY member: what
/// a port exposes is its own domain's business, how it is torn down is the
/// kernel's.
///
/// [dispose] is idempotent and must not throw: a registry calls it from a test
/// teardown and from a profile switch, and a failed release must never turn
/// into an uncaught error in either.
abstract interface class ZfaPlatformPort {
  /// Releases every resource this port holds.
  ///
  /// Safe to call more than once and after a partially failed setup.
  Future<void> dispose();
}

/// The typed, test-resettable slot a federated platform package exposes for its
/// port (zuraffa_core#362).
///
/// It replaces the ad-hoc mutable global factory each platform package used to
/// hand-roll:
///
/// ```dart
/// final ZfaPlatformPortRegistry<PermissionsPort> _permissions =
///     ZfaPlatformPortRegistry<PermissionsPort>(PermissionsPlatform.new);
///
/// PermissionsPort get permissionsPort => _permissions.port;
/// ```
///
/// The registry is deliberately NOT immutable: it coordinates a mutable
/// lifecycle (the created port and whether the registry is closed), the same
/// way [CancellationToken] coordinates its cancellation state. Every mutation
/// goes through one of the two lifecycle methods, so there is exactly one way
/// to release state.
///
/// [port] creates the implementation on first read and caches it, so a
/// hot path never constructs a second adapter. [register] replaces the cached
/// value (an OS implementation selected at runtime, or a fake in a test).
/// [resetForTesting] disposes the cached value and forgets it, so the next
/// test starts from a fresh port instead of inheriting the previous one's
/// state. [dispose] closes the registry for good.
final class ZfaPlatformPortRegistry<T extends ZfaPlatformPort> {
  /// Creates a registry that lazily builds its port with [create].
  ZfaPlatformPortRegistry(this._create);

  final T Function() _create;
  T? _port;
  bool _disposed = false;

  /// The registered port, created on first read and cached afterwards.
  ///
  /// Reading it after [dispose] throws a [StateError]: a closed registry must
  /// never resurrect a port the dispose already released.
  T get port {
    _ensureOpen();
    return _port ??= _create();
  }

  /// Replaces the cached port with [port].
  ///
  /// The previous value (if any) is NOT disposed: the caller that replaces a
  /// port owns whatever it replaced. Use [resetForTesting] to release first.
  void register(T port) {
    _ensureOpen();
    _port = port;
  }

  /// Disposes the cached port and forgets it, so the next [port] read creates
  /// a fresh one.
  ///
  /// This is the test/profile hook that makes platform state resettable: it
  /// leaves the registry open, unlike [dispose].
  Future<void> resetForTesting() async {
    _ensureOpen();
    final current = _port;
    _port = null;
    if (current != null) {
      await current.dispose();
    }
  }

  /// Disposes the cached port and closes the registry.
  ///
  /// Idempotent: the port is disposed exactly once, and a second call is a
  /// no-op. After it, [port], [register] and [resetForTesting] all throw.
  Future<void> dispose() async {
    if (_disposed) return;
    _disposed = true;
    final current = _port;
    _port = null;
    if (current != null) {
      await current.dispose();
    }
  }

  void _ensureOpen() {
    if (_disposed) {
      throw StateError(
        'ZfaPlatformPortRegistry is disposed: its port was released. '
        'Create a new registry instead of reusing a closed one.',
      );
    }
  }
}
