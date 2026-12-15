part of 'zfa_task_runner.dart';

/// Standalone declarative durable workflow base class.
abstract base class ZfaDurableUseCase<I extends ZorphyIntentBase, O> {
  final ZfaTaskRunner runner;

  const ZfaDurableUseCase(this.runner);

  ZfaTask<I, O> buildTask(I input);

  Future<Result<O, AppFailure>> call(I input, ZfaContext context) =>
      runner.runOrResume(buildTask(input), context);

  ZfaUseCase<I, O> toUseCase() => _DurableUseCaseAdapter<I, O>(this);
}

final class _DurableUseCaseAdapter<I extends ZorphyIntentBase, O>
    extends ZfaUseCase<I, O> {
  final ZfaDurableUseCase<I, O> durable;

  _DurableUseCaseAdapter(this.durable);

  @override
  Future<O> execute(I intent, ZfaContext context) async {
    final result = await durable.call(intent, context);
    return result.fold((value) => value, (failure) => throw failure);
  }
}
