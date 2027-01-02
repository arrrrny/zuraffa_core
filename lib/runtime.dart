/// zuraffa_core runtime — the ephemeral execution domain.
///
/// `ZfaContext` (with the typed cooperative-abort exception and the kernel
/// clock), signals, the reaction bus and middleware pipeline, links, use-case
/// bases, the signal leak detector, state slices, controllers and the
/// `AppFailure`/`Result` vocabulary. The runtime domain MUST NOT import the
/// durable domain (`test/release/durable_runtime_boundary_test.dart`).
/// Re-exported in full by `lib/zuraffa_core.dart`.
library;

export 'src/runtime/annotation/zfa_durable_task.dart';
export 'src/runtime/annotation/zfa_phase.dart';
export 'src/runtime/annotation/zfa_route.dart';
export 'src/runtime/config/app_version_gate_service.dart';
export 'src/runtime/config/feature_flag_service.dart';
export 'src/runtime/config/zfa_app_version.dart';
export 'src/runtime/config/zfa_app_version_policy.dart';
export 'src/runtime/config/zfa_feature_flag.dart';
export 'src/runtime/connectivity/zfa_connectivity_service.dart';
export 'src/runtime/context/cancellation_token.dart';
export 'src/runtime/context/cost_budget.dart';
export 'src/runtime/context/cost_ledger.dart' show ZfaCostLedger;
export 'src/runtime/context/zfa_clock.dart' show ZfaClock, ZfaSystemClock;
export 'src/runtime/context/zfa_virtual_clock.dart' show ZfaVirtualClock;
export 'src/runtime/context/zfa_context.dart'
    show ZfaContext, ZfaContextAbortedException;
export 'src/runtime/context/zfa_market_context.dart';
export 'src/runtime/context/zfa_principal.dart'
    show
        ZfaPrincipal,
        ZfaPrincipalCopyWith,
        ZfaPrincipalKind,
        ZfaPrincipalLenses;
export 'src/runtime/controller/zfa_controller.dart';
export 'src/runtime/descriptor/zfa_descriptor_key.dart';
export 'src/runtime/failure/app_failure.dart';
export 'src/runtime/failure/app_failure_extensions.dart';
export 'src/runtime/failure/failure_classifier.dart';
export 'src/runtime/failure/network_failure_reason.dart';
export 'src/runtime/failure/result.dart';
export 'src/runtime/lifecycle/zfa_drain.dart';
export 'src/runtime/link/zfa_link_core.dart';
export 'src/runtime/money/zfa_money.dart';
export 'src/runtime/money/zfa_money_extensions.dart';
export 'src/runtime/pipeline/zfa_middleware.dart';
export 'src/runtime/pipeline/zfa_middlewares.dart';
export 'src/runtime/pipeline/zfa_resilience_middlewares.dart';
export 'src/runtime/pipeline/zfa_reaction_bus.dart';
export 'src/runtime/pipeline/zfa_reaction_dead_letter.dart';
export 'src/runtime/pipeline/zfa_token_refresh.dart';
export 'src/runtime/platform/zfa_platform_call_guard.dart';
export 'src/runtime/platform/zfa_platform_failure_mapper.dart';
export 'src/runtime/platform/zfa_platform_port.dart';
export 'src/runtime/plugin/zfa_plugin_contract.dart';
export 'src/runtime/proof/zfa_proof.dart';
export 'src/runtime/route/zfa_navigation_port.dart' show ZfaNavigationPort;
export 'src/runtime/route/zfa_route_guard.dart' show ZfaRouteGuard;
export 'src/runtime/route/zfa_route_params.dart' show ZfaRouteParams;
export 'src/runtime/query/entity_query.dart';
export 'src/runtime/route/zfa_route_state.dart'
    show
        ZfaRouteIngress,
        ZfaRouteState,
        ZfaRouteStateCopyWith,
        ZfaRouteStateLenses;
export 'src/runtime/service/telemetry_instrumentation.dart';
export 'src/runtime/service/telemetry_record.dart';
export 'src/runtime/service/zfa_compute_pool.dart';
export 'src/runtime/service/zfa_service_registry.dart';
export 'src/runtime/service/zfa_services.dart';
export 'src/runtime/signals/zfa_signals.dart';
export 'src/runtime/zfa_pool.dart'
    show ZfaPool, ZfaPoolStats, ZfaPoolStatsCopyWith, ZfaPoolStatsLenses;
export 'src/runtime/zfa_task_retry_policy.dart' show ZfaTaskRetryPolicy;
export 'src/runtime/spec/zfa_layer_spec.dart';
export 'src/runtime/state/async_slice.dart';
export 'src/runtime/state/zfa_feature_state.dart';
export 'src/runtime/usecase/zfa_usecase.dart';
