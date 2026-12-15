import 'package:meta/meta.dart';

import 'package:zuraffa_core/runtime.dart';

/// Mints a fresh access token from the one a request was rejected with
/// (zuraffa_core#346).
///
/// The stale token is passed along because a refresh endpoint usually needs
/// it (or the refresh token derived from it); `null` means the caller held no
/// token at all. The mint crosses a credential boundary, so it answers a typed
/// [Result] instead of throwing (AGENTS.md rule 4).
typedef ZfaTokenMint = Future<Result<String, AppFailure>> Function(
  String? staleToken,
);

/// The single-flight token holder a [TokenRefreshMiddleware] refreshes
/// through (zuraffa_core#346).
///
/// Concurrent [refresh] calls share ONE mint: the second caller awaits the
/// future the first started instead of firing a second refresh, which is what
/// keeps a burst of 401s from stampeding the refresh endpoint (and from
/// rotating a refresh token twice, invalidating the first rotation). The
/// in-flight future is dropped when it settles, so a later failure refreshes
/// again.
///
/// [currentToken] is what the next request should send; it is replaced by
/// [adopt] or by a successful mint, and left untouched by a failed one.
final class ZfaTokenRefresher {
  /// Creates a refresher minting through [mint], seeded with [initialToken].
  ZfaTokenRefresher({required this.mint, String? initialToken})
    : _token = initialToken;

  /// The mint this refresher calls, shared by every joined caller.
  final ZfaTokenMint mint;
  String? _token;
  Future<Result<String, AppFailure>>? _inFlight;

  /// The token the next request should carry, or `null` when none is held.
  String? get currentToken => _token;

  /// Whether a mint is in flight.
  bool get isRefreshing => _inFlight != null;

  /// Replaces the held token without a mint (a login, or a token a host stored).
  void adopt(String token) {
    _token = token;
  }

  /// Mints a fresh token, or joins the mint already in flight.
  ///
  /// A successful mint becomes [currentToken]; a failed one leaves the held
  /// token as it was and is returned to every joined caller.
  Future<Result<String, AppFailure>> refresh() {
    final inFlight = _inFlight;
    if (inFlight != null) return inFlight;
    late final Future<Result<String, AppFailure>> started;
    started = mint(_token)
        .then((result) {
          if (result case Ok<String, AppFailure>(:final value)) {
            _token = value;
          }
          return result;
        })
        .whenComplete(() {
          _inFlight = null;
        });
    _inFlight = started;
    return started;
  }
}

/// Turns one unauthenticated failure into one shared refresh and one retry
/// (zuraffa_core#346).
///
/// The middleware runs [next] once; an [Ok], or an [Err] that
/// [isUnauthenticated] does not recognize, is returned unchanged. A recognized
/// failure refreshes through [refresher] (single-flight, so concurrent
/// intercepts share it) and retries [next] ONCE on the refreshed context
/// [withToken] builds. A failed refresh is returned as its own [Err]; there is
/// never a second retry, so an expired-forever token cannot loop.
@immutable
final class TokenRefreshMiddleware<I, O> implements ZfaMiddleware<I, O> {
  /// Creates a refresh layer over [refresher], recognizing a failure with
  /// [isUnauthenticated] and rebuilding the retry context with [withToken].
  const TokenRefreshMiddleware({
    required this.refresher,
    required this.isUnauthenticated,
    required this.withToken,
  });

  /// The single-flight token holder this layer refreshes through.
  final ZfaTokenRefresher refresher;

  /// Whether a failure means "the access token is stale".
  final bool Function(AppFailure failure) isUnauthenticated;

  /// Builds the context the retry runs on: it receives the refreshed token so
  /// the host can stamp it where its request layer reads it.
  final ZfaContext Function(ZfaContext context, String token) withToken;

  @override
  Future<Result<O, AppFailure>> intercept(
    I input,
    ZfaContext context,
    ZfaNext<I, O> next,
  ) async {
    final first = await next(input, context);
    switch (first) {
      case Ok<O, AppFailure>():
        return first;
      case Err<O, AppFailure>(:final failure):
        if (!isUnauthenticated(failure)) return first;
        final refreshed = await refresher.refresh();
        switch (refreshed) {
          case Err<String, AppFailure>(:final failure):
            return Err<O, AppFailure>(failure);
          case Ok<String, AppFailure>(:final value):
            return next(input, withToken(context, value));
        }
    }
  }
}
