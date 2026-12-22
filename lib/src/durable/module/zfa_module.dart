import 'package:zorphy_annotation/zorphy_annotation.dart';

import '../../runtime/context/zfa_context.dart';
import '../../runtime/failure/app_failure.dart';
import '../../runtime/failure/failure_classifier.dart';
import '../../runtime/failure/result.dart';
import '../../runtime/pipeline/zfa_reaction_bus.dart';
import '../background/zfa_background_schedule.dart';
import '../store/zfa_store_adapter.dart';
import '../store/zfa_type_registry.dart';
import '../task/zfa_task_runner.dart';

/// A composition unit of the durable substrate: descriptors, bootstrap
/// configuration and an ordered async lifecycle (zuraffa_core#291).
///
/// A module is a DESCRIPTOR, not a service locator. It never exposes
/// `get<T>()` / `register<T>(Object)` and never keys anything by [Type] —
/// service wiring belongs to the compile-time `AppComposition` in Layers 2/3.
/// What a module owns is the three phases the bootstrap drives:
///
/// 1. [registerDescriptors] — sync, BEFORE `ZfaStore` construction and WAL
///    recovery, so a recovered record's type is already known.
/// 2. [configure] — sync, still pre-storage: store adapters, failure
///    classifiers, reaction registrars, task registrars and background
///    schedules are collected on a [ZfaBootstrapBuilder] before the store is
///    instantiated and hydrated.
/// 3. [start] — async, AFTER hydration and BEFORE `supervisor.recover` /
///    `taskRunner` resume.
///
/// [stop] is the reverse-topological teardown, run in reverse [dependsOn]
/// order: a module that started last stops first. It is idempotent and safe
/// when [start] only partially ran.
///
/// This is an `abstract class`, not an `abstract interface class`, on purpose:
/// the default bodies below ARE the contract's base behavior, and an interface
/// class's defaults are unreachable outside their library (an `implements`
/// clause inherits no implementation), which would make them dead code no test
/// could cover. Extending keeps the defaults inheritable and overridable. The
/// ruling is recorded on zuraffa_core#291 so the spec and this contract do not
/// drift.
abstract class ZfaModule {
  const ZfaModule();

  /// Stable unique module identifier, e.g. `'dart_curl'` or
  /// `'zuraffa_session'`.
  String get id;

  /// The ids of modules that must start before this module and stop after it.
  ///
  /// The bootstrap orders [start] topologically and [stop] in reverse.
  Set<String> get dependsOn => const <String>{};

  /// Phase 1: registers this module's entity and value descriptors.
  void registerDescriptors(ZfaTypeRegistry registry) {}

  /// Phase 2: contributes adapters, classifiers, reactions, task registrars
  /// and background schedules to [builder].
  void configure(ZfaBootstrapBuilder builder) {}

  /// Phase 3: async startup after store hydration.
  Future<Result<void, AppFailure>> start(ZfaContext context) async =>
      const Ok<void, AppFailure>(null);

  /// Reverse-order, idempotent shutdown.
  ///
  /// It is a teardown, not a decision: an implementation MUST NOT throw. The
  /// reverse driver stops every module even when one misbehaves, so a throw
  /// would only surface as an unhandled error, never abort the teardown of the
  /// rest. It also runs after a partial [start] and may be called twice, so it
  /// must tolerate both and release what it holds at most once.
  Future<void> stop() async {}
}

/// The strictly typed accumulator a [ZfaModule] configures during Phase 2
/// (zuraffa_core#291).
///
/// It deliberately exposes no `<Object, Object>` middleware escape hatch:
/// typed [ZfaMiddleware] pipelines stay per-pipeline in `AppComposition`, and
/// the registrations here are the only cross-cutting seams the bootstrap owns.
/// Every getter is an unmodifiable view of what modules registered.
final class ZfaBootstrapBuilder {
  final List<ZfaStoreAdapter<ZorphyEntityBase<Object?>>> _storeAdapters =
      <ZfaStoreAdapter<ZorphyEntityBase<Object?>>>[];
  final List<FailureClassifier> _failureClassifiers = <FailureClassifier>[];
  final List<void Function(ZfaReactionBus bus)> _reactionRegistrars =
      <void Function(ZfaReactionBus bus)>[];
  final List<void Function(ZfaTaskRegistry registry, ZfaTaskRunner runner)>
  _taskRegistrars =
      <void Function(ZfaTaskRegistry registry, ZfaTaskRunner runner)>[];
  final List<ZfaBackgroundSchedule> _backgroundSchedules =
      <ZfaBackgroundSchedule>[];

  /// Registers [adapter] for its entity type.
  void registerStoreAdapter<T extends ZorphyEntityBase<Object?>>(
    ZfaStoreAdapter<T> adapter,
  ) {
    _storeAdapters.add(adapter);
  }

  /// Registers [classifier] in the ordered host-level classification chain.
  void registerFailureClassifier(FailureClassifier classifier) {
    _failureClassifiers.add(classifier);
  }

  /// Registers [registrar], invoked with the bus once it is constructed.
  void registerReaction(void Function(ZfaReactionBus bus) registrar) {
    _reactionRegistrars.add(registrar);
  }

  /// Registers [registrar], invoked with the task registry and runner once
  /// both are constructed.
  void registerTaskRegistrar(
    void Function(ZfaTaskRegistry registry, ZfaTaskRunner runner) registrar,
  ) {
    _taskRegistrars.add(registrar);
  }

  /// Registers [schedule] with the background scheduler.
  void registerBackgroundSchedule(ZfaBackgroundSchedule schedule) {
    _backgroundSchedules.add(schedule);
  }

  /// The registered store adapters, in registration order.
  List<ZfaStoreAdapter<ZorphyEntityBase<Object?>>> get storeAdapters =>
      List<ZfaStoreAdapter<ZorphyEntityBase<Object?>>>.unmodifiable(
        _storeAdapters,
      );

  /// The registered failure classifiers, in registration order (first match
  /// wins).
  List<FailureClassifier> get failureClassifiers =>
      List<FailureClassifier>.unmodifiable(_failureClassifiers);

  /// Composes the registered [failureClassifiers] into a
  /// [ZfaChainedFailureClassifier] ready for `AppFailure.from`.
  ZfaChainedFailureClassifier<AppFailure> buildFailureClassifier() =>
      ZfaChainedFailureClassifier<AppFailure>(
        _failureClassifiers.map(ZfaCallbackFailureClassifier<AppFailure>.new),
      );

  /// The registered reaction registrars, in registration order.
  List<void Function(ZfaReactionBus bus)> get reactionRegistrars =>
      List<void Function(ZfaReactionBus bus)>.unmodifiable(_reactionRegistrars);

  /// The registered task registrars, in registration order.
  List<void Function(ZfaTaskRegistry registry, ZfaTaskRunner runner)>
  get taskRegistrars =>
      List<
        void Function(ZfaTaskRegistry registry, ZfaTaskRunner runner)
      >.unmodifiable(_taskRegistrars);

  /// The registered background schedules, in registration order.
  List<ZfaBackgroundSchedule> get backgroundSchedules =>
      List<ZfaBackgroundSchedule>.unmodifiable(_backgroundSchedules);
}
