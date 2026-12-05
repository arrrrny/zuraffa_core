/// The stateless execution kernel (ZFC-024): context, cancellation, typed
/// failures, the use-case base classes and the self-host descriptor vocabulary.
///
/// Strictly isolated from `durable.dart`, `link` and `store`: nothing here
/// imports those, and nothing here does IO. The public surface is an
/// allowlist pinned by `test/release/public_surface_test.dart`.
library;

export 'src/runtime/context/cancellation_token.dart' show CancellationToken;
export 'src/runtime/context/cost_budget.dart' show CostBudget;
export 'src/runtime/context/zfa_clock.dart' show ZfaClock, ZfaSystemClock;
export 'src/runtime/context/zfa_context.dart'
    show ZfaContext, ZfaContextAbortedException;
export 'src/runtime/context/zfa_virtual_clock.dart' show ZfaVirtualClock;
export 'src/runtime/failure/app_failure.dart';
export 'src/runtime/failure/app_failure_extensions.dart';
export 'src/runtime/failure/result.dart' show Err, Ok, Result;
export 'src/runtime/spec/zfa_layer_spec.dart'
    show
        FileWalPersistenceDescriptor,
        HiveCePersistenceDescriptor,
        InMemoryPersistenceDescriptor,
        SqlitePersistenceDescriptor,
        ZfaCapabilityDescriptor,
        ZfaDiBootstrapDescriptor,
        ZfaLayerSpec,
        ZfaLinkDescriptor,
        ZfaMisuseError,
        ZfaPersistenceDescriptor,
        ZfaTestingContract,
        ZfaWidgetBridgeDescriptor;
export 'src/runtime/usecase/zfa_usecase.dart'
    show
        StreamBackpressurePolicy,
        ZfaBackgroundUseCase,
        ZfaStreamUseCase,
        ZfaSyncUseCase,
        ZfaUseCase;
