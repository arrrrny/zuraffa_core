/// zuraffa_core — the hand-written runtime kernel of the Zuraffa v8 framework.
///
/// This is the only hand-written runtime in the stack; `zuraffa`,
/// `zuraffa_flutter` and every plugin are generated from this kernel's
/// descriptor types. The public surface below is an allowlist pinned by
/// `test/release/public_surface_test.dart`.
library;

export 'src/annotation/zfa_route.dart';
export 'src/cache/cache_policy.dart';
export 'src/cache/zfa_store_cache_middleware.dart';
export 'src/context/cancellation_token.dart';
export 'src/context/cost_budget.dart';
export 'src/context/zfa_context.dart';
export 'src/controller/zfa_controller.dart';
export 'src/failure/app_failure.dart';
export 'src/failure/result.dart';
export 'src/layer/zfa_layer_spec.dart';
export 'src/link/zfa_link.dart';
export 'src/pipeline/zfa_middleware.dart';
export 'src/pipeline/zfa_middlewares.dart';
export 'src/pipeline/zfa_reaction_bus.dart';
export 'src/plugin/zfa_plugin_contract.dart';
export 'src/proof/zfa_proof.dart';
export 'src/service/zfa_services.dart';
export 'src/signals/zfa_signals.dart';
export 'src/state/async_slice.dart';
export 'src/state/zfa_feature_state.dart';
export 'src/store/zfa_document.dart';
export 'src/store/zfa_query.dart';
export 'src/store/zfa_store.dart';
export 'src/store/zfa_store_adapter.dart';
export 'src/store/zfa_type_registry.dart';
export 'src/store/in_memory_zfa_store.dart';
export 'src/store/fault_injecting_store_adapter.dart';
export 'src/sync/zfa_sync_outbox.dart';
export 'src/usecase/zfa_usecase.dart';
export 'src/wal/zfa_supervisor.dart';
export 'src/wal/zfa_wal_journal.dart';
