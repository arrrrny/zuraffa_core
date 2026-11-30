import 'package:meta/meta.dart';

import '../context/zfa_context.dart';
import '../failure/app_failure.dart';
import '../failure/result.dart';

/// The terminal, innermost step of a [ZfaPipeline] (ZFC-005).
///
/// It receives the intent and the [ZfaContext] and produces the typed result
/// the middlewares wrap. A handler never sees the onion around it.
typedef ZfaHandler<I, O> =
    Future<Result<O, AppFailure>> Function(I intent, ZfaContext context);

/// The continuation a [ZfaMiddleware] calls to run the layers inside it.
typedef ZfaNext<I, O> =
    Future<Result<O, AppFailure>> Function(I intent, ZfaContext context);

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
/// fold is performed once per call from an immutable list, so two pipelines
/// built from the same list always intercept in the same order and no shared
/// mutable state is involved.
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
  const ZfaPipeline({required this.middlewares});

  /// The middlewares in interception order, outermost first.
  final List<ZfaMiddleware<I, O>> middlewares;

  /// Runs the onion: every middleware in order, then [handler] at the core.
  ///
  /// The returned future completes with the result produced by the outermost
  /// layer that returned — the handler's result when every layer delegates.
  Future<Result<O, AppFailure>> run(
    I input,
    ZfaContext context, {
    required ZfaHandler<I, O> handler,
  }) {
    var next = handler;
    for (final middleware in middlewares.reversed) {
      final inner = next;
      next = (intent, ctx) => middleware.intercept(intent, ctx, inner);
    }
    return next(input, context);
  }
}
