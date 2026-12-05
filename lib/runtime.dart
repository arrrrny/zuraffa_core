/// zuraffa_core runtime — the ephemeral execution domain.
///
/// `ZfaContext`, signals, the reaction bus and middleware pipeline, links,
/// use-case bases, the proof harness, state slices, controllers and the
/// `AppFailure`/`Result` vocabulary. The runtime domain MUST NOT import the
/// durable domain (`test/release/durable_runtime_boundary_test.dart`).
/// Re-exported in full by `lib/zuraffa_core.dart`.
library;

export 'src/runtime/annotation/zfa_route.dart';
export 'src/runtime/context/cancellation_token.dart';
export 'src/runtime/context/cost_budget.dart';
export 'src/runtime/context/zfa_context.dart';
export 'src/runtime/controller/zfa_controller.dart';
export 'src/runtime/failure/app_failure.dart';
export 'src/runtime/failure/result.dart';
export 'src/runtime/layer/zfa_layer_spec.dart';
export 'src/runtime/link/zfa_link.dart';
export 'src/runtime/pipeline/zfa_middleware.dart';
export 'src/runtime/pipeline/zfa_middlewares.dart';
export 'src/runtime/pipeline/zfa_reaction_bus.dart';
export 'src/runtime/plugin/zfa_plugin_contract.dart';
export 'src/runtime/proof/zfa_proof.dart';
export 'src/runtime/service/zfa_services.dart';
export 'src/runtime/signals/zfa_signals.dart';
export 'src/runtime/state/async_slice.dart';
export 'src/runtime/state/zfa_feature_state.dart';
export 'src/runtime/usecase/zfa_usecase.dart';
