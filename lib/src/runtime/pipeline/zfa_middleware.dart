import 'package:meta/meta.dart';

import '../context/zfa_context.dart';
import '../failure/app_failure.dart';
import '../failure/result.dart';

/// The terminal, innermost step of a [ZfaPipeline] (ZFC-005).
///
/// It receives the intent and the [ZfaContext] and produces the typed result
/// the middlewares wrap. A handler never sees the onion around it.
///
/// The parameter type is contravariant: a handler declared over a supertype of
/// `I` (`Object?`, say) is a valid [ZfaHandler] for a pipeline over `I`, because
/// a handler only ever consumes the intent it is handed. That is legal Dart and
/// deliberate — it lets one handler serve several intents — but it also means a
/// mis-wired call site type-checks and then casts at runtime inside the handler.
/// Declare the handler against the pipeline's `I` unless a wider parameter is
/// what you mean.
typedef ZfaHandler<I, O> = Future<Result<O, AppFailure>> Function(
  I intent,
  ZfaContext context,
);

/// The continuation a [ZfaMiddleware] calls to run the layers inside it.
///
/// The type parameters match [ZfaHandler], so the same contravariance applies.
typedef ZfaNext<I, O> = Future<Result<O, AppFailure>> Function(
  I intent,
  ZfaContext context,
);

/// A typed onion middleware (ZFC-005).
///
/// A middleware wraps a [ZfaNext] continuation: work placed before `next` runs
/// on the way in, work after it runs on the way out, and a layer that returns
/// without calling `next` short-circuits the rest of the onion. The layer may
/// also replace the result with an [Err].
///
/// The layer is deliberately given no mutable pipeline state: the onion is
/// composed from the list handed to [ZfaPipeline], so the order of interception
/// is deterministic and a running pipeline cannot be rewired.
@immutable
abstract interface class ZfaMiddleware<I, O> {
  /// Intercepts one pass of the onion, optionally delegating to [next].
  Future<Result<O, AppFailure>> intercept(
    I input,
    ZfaContext context,
    ZfaNext<I, O> next,
  );
}

/// A deterministic, typed onion composer over a fixed list of middlewares
/// (ZFC-005).
///
/// [run] folds the [middlewares] — in declaration order — around [handler] so
/// the first middleware is outermost: it is entered first and exited last. The
/// fold is performed once per call from the frozen [middlewares] list, so two
/// pipelines built from the same list always intercept in the same order and no
/// shared mutable state is involved: the list is an unmodifiable copy, so
/// mutating the list a pipeline was built from cannot rewire it.
///
/// ```dart
/// final pipeline = ZfaPipeline<OrderIntent, Order>(
///   middlewares: [Telemetry(), Timeout(), PolicyGate()],
/// );
/// final result = await pipeline.run(intent, ctx, handler: executeUseCase);
/// // order: Telemetry -> Timeout -> PolicyGate -> executeUseCase
/// ```
@immutable
class ZfaPipeline<I, O> {
  /// Creates a pipeline out of [middlewares], outermost first.
  ///
  /// The list is copied into an unmodifiable view, so later mutation of the
  /// caller's list cannot rewire the onion.
  ZfaPipeline({required List<ZfaMiddleware<I, O>> middlewares})
    : middlewares = List<ZfaMiddleware<I, O>>.unmodifiable(middlewares);

  /// The middlewares in interception order, outermost first.
  final List<ZfaMiddleware<I, O>> middlewares;

  /// Runs the onion: every middleware in order, then [handler] at the core.
  ///
  /// The returned future completes with the result produced by the outermost
  /// layer that returned — the handler's result when every layer delegates.
  ///
  /// A thrown abort is caught here and returned as an [Err]: the checkpoint both
  /// this class and [ZfaReactionBus] document — [ZfaContext.throwIfCancelled] —
  /// *throws* the [ZfaContextAbortedException] wrapping the matching typed
  /// failure, and an [AppFailure] a middleware raises by hand is caught too.
  /// Any [Exception] a layer throws is converted to `Err(AppFailure.from(error,
  /// stackTrace))`, so the public API keeps its typed-failures-only contract for
  /// exceptional flow. A non-HTTP [Error] — a programming error such as
  /// `StateError`, not an expected failure — is deliberately NOT caught: it
  /// propagates as a throw, restoring the pre-dev.73 behavior so transport and
  /// infrastructure `Error`s are not masked as `UnexpectedFailure` (#2689).
  Future<Result<O, AppFailure>> run(
    I input,
    ZfaContext context, {
    required ZfaHandler<I, O> handler,
  }) async {
    var next = handler;
    for (final middleware in middlewares.reversed) {
      final inner = next;
      next = (intent, ctx) => middleware.intercept(intent, ctx, inner);
    }
    try {
      return await next(input, context);
    } on ZfaContextAbortedException catch (aborted) {
      return Err<O, AppFailure>(aborted.failure);
    } on AppFailure catch (failure) {
      return Err<O, AppFailure>(failure);
    } on Exception catch (error, stackTrace) {
      return Err<O, AppFailure>(AppFailure.from(error, stackTrace));
    }
  }
}
