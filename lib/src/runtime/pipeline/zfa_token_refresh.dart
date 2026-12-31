import 'dart:async';

import 'package:meta/meta.dart';

import '../context/zfa_context.dart';
import '../failure/app_failure.dart';
import '../failure/result.dart';
import 'zfa_middleware.dart';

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
  int _generation = 0;

  /// The token the next request should carry, or `null` when none is held.
  String? get currentToken => _token;

  /// Whether a mint is in flight.
  bool get isRefreshing => _inFlight != null;

  /// Replaces the held token without a mint (a login, or a token a host stored).
  ///
  /// An adopted token WINS over a mint already in flight: the mint's result
  /// never overwrites it, every caller joined to that mint retries with the
  /// adopted token, and the next [refresh] mints from it.
  void adopt(String token) {
    _token = token;
    _generation++;
    _inFlight = null;
  }

  /// Clears the held token (for example, on logout) and invalidates any
  /// mint already in flight so it cannot resurrect the cleared session.
  ///
  /// After [clear], [currentToken] is `null`, and a mint that was already
  /// running settles with an `UnauthenticatedFailure` reporting the cleared
  /// session instead of writing a stale token back.
  void clear() {
    _token = null;
    _generation++;
    _inFlight = null;
  }

  /// Mints a fresh token, or joins the mint already in flight.
  ///
  /// A successful mint becomes [currentToken]; a failed one leaves the held
  /// token as it was and is returned to every joined caller. A [mint] that
  /// throws — synchronously or asynchronously — is normalized to an [Err]
  /// instead of escaping [refresh] as a raw exception (AGENTS.md rule 4).
  /// When the session was cleared while the mint ran, the stale result is
  /// discarded and every joined caller gets the cleared-session failure; the
  /// mint never overwrites the cleared token.
  Future<Result<String, AppFailure>> refresh() {
    final inFlight = _inFlight;
    if (inFlight != null) return inFlight;
    final generation = _generation;
    late final Future<Result<String, AppFailure>> started;
    started = _invokeMint()
        .then((result) {
          if (generation != _generation) {
            // The token was replaced while this mint ran: by [adopt] it wins, by
            // [clear] the session is gone — a surviving token wins, a cleared
            // session reports itself so the stale mint never overwrites it.
            final current = _token;
            if (current != null) return Ok<String, AppFailure>(current);
            return Err<String, AppFailure>(
              AppFailure.unauthenticated(
                message:
                    'Token refresh discarded because the session was cleared',
                code: 'token_refresh.cleared',
              ),
            );
          }
          if (result case Ok<String, AppFailure>(:final value)) {
            _token = value;
          }
          return result;
        })
        .whenComplete(() {
          if (identical(_inFlight, started)) _inFlight = null;
        });
    _inFlight = started;
    return started;
  }

  /// Invokes [mint], normalizing a synchronous or asynchronous throw into an
  /// [Err] so no raw exception crosses the refresh boundary (AGENTS.md rule 4).
  Future<Result<String, AppFailure>> _invokeMint() async {
    try {
      return await mint(_token);
    } on Object catch (error, stackTrace) {
      return Err<String, AppFailure>(AppFailure.from(error, stackTrace));
    }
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
    final tokenBefore = refresher.currentToken;
    final first = await next(input, context);
    switch (first) {
      case Ok<O, AppFailure>():
        return first;
      case Err<O, AppFailure>(:final failure):
        if (!isUnauthenticated(failure)) return first;
        // An already-cancelled or deadline-expired context must not fire a
        // mint or a retry (zuraffa_core#668).
        final abortBefore = context.abortFailure;
        if (abortBefore != null) return Err<O, AppFailure>(abortBefore);
        // Another request may have rotated the token while this one waited:
        // skip the redundant mint and retry with the token it published, so
        // staggered 401s sharing a token do not double-rotate it (#668).
        final current = refresher.currentToken;
        if (current != null && current != tokenBefore) {
          return next(input, withToken(context, current));
        }
        final refreshed = await _refreshWithin(refresher, context);
        switch (refreshed) {
          case Err<String, AppFailure>(:final failure):
            return Err<O, AppFailure>(failure);
          case Ok<String, AppFailure>(:final value):
            return next(input, withToken(context, value));
        }
    }
  }

  /// Runs [refresher.refresh] against [context]'s cancellation and deadline,
  /// answering the context's abort failure the moment either fires, so a
  /// caller cancelled or expired mid-refresh never retries with a stale token
  /// (zuraffa_core#668). Mirrors the platform call guard's race: the losing
  /// side is ignored and its listener/timer detached, and a late value yields
  /// to a post-flight abort.
  static Future<Result<String, AppFailure>> _refreshWithin(
    ZfaTokenRefresher refresher,
    ZfaContext context,
  ) async {
    final pending = refresher.refresh();
    final abort = Completer<AppFailure>();
    final detach = context.cancellation.addCancelListener(() {
      _completeAbort(abort, context);
    });
    Timer? deadlineTimer;
    try {
      final until = context.deadline;
      if (until != null) {
        deadlineTimer = context.clock.createTimer(
          until.difference(context.clock.now),
          () => _completeAbort(abort, context),
        );
      }
      final value = await Future.any<Result<String, AppFailure>>(
        <Future<Result<String, AppFailure>>>[
          pending,
          abort.future.then((failure) => Err<String, AppFailure>(failure)),
        ],
      );
      // Post-flight: the context became done after the value arrived — the
      // abort supersedes the late refresh result (the platform call guard's
      // contract), so a cancelled caller never retries with a fresh token.
      final postflight = context.abortFailure;
      if (postflight != null) return Err<String, AppFailure>(postflight);
      return value;
    } finally {
      pending.ignore();
      detach();
      deadlineTimer?.cancel();
    }
  }

  /// Completes [abort] once, with the context's current abort failure — a
  /// cancellation on a cancelled token or a timeout on an expired deadline —
  /// never twice.
  static void _completeAbort(Completer<AppFailure> abort, ZfaContext context) {
    if (abort.isCompleted) return;
    final failure = context.abortFailure;
    if (failure != null) abort.complete(failure);
  }
}
