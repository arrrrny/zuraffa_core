/// zuraffa_core — the hand-written runtime kernel of the Zuraffa v8 framework.
///
/// Umbrella barrel: re-exports the ZFC-024 split — `runtime.dart` (stateless
/// execution kernel) and `durable.dart` (crash-recovery engine) — plus the
/// retained core modules (cache, controller, link, pipeline, plugin, proof,
/// service, signals, state, store). The public surface is an allowlist pinned
/// by `test/release/public_surface_test.dart`.
library;

export 'durable.dart';
export 'runtime.dart';
export 'src/cache/cache_policy.dart';
export 'src/cache/zfa_store_cache_middleware.dart';
export 'src/controller/zfa_controller.dart';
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
export 'src/store/fault_injecting_store_adapter.dart';
export 'src/store/in_memory_zfa_store.dart';
export 'src/store/zfa_document.dart';
export 'src/store/zfa_query.dart';
export 'src/store/zfa_store.dart';
export 'src/store/zfa_store_adapter.dart';
export 'src/store/zfa_type_registry.dart';
