import 'dart:async';
import 'dart:io';

import 'package:analyzer/dart/analysis/utilities.dart';
import 'package:analyzer/dart/ast/ast.dart';
import 'package:path/path.dart' as p;
import 'package:test/test.dart';
import 'package:zuraffa_core/durable.dart' as durable;
import 'package:zuraffa_core/runtime.dart' as runtime;
import 'package:zuraffa_core/testing.dart' as testing;
// The test body probes the umbrella and the testing barrel unprefixed; the
// prefixed imports above exist for the barrel-isolation assertions only.
import 'package:zuraffa_core/testing.dart';
// ignore: unused_import
import 'package:zuraffa_core/zuraffa_core.dart';
import 'package:zuraffa_core/zuraffa_core.dart' as core;
// The zorphy_annotation import is redundant: the umbrella barrel re-exports
// the package (zuraffa_core#564), so every symbol used below resolves via it.

import '../unit/store/fixtures.dart';
import '../support/zorphy_polymorphic_doubles.dart';

/// The test-only proof/fuzz/fault-injection harnesses relocated from the
/// production barrels to `lib/testing.dart` (issue #294).
///
/// `ZfaSignalLeakDetector` is deliberately absent: `zuraffa_flutter`'s
/// `ZfaSignalBuilder` consumes it under `kDebugMode` / `assert` without
/// importing a testing barrel, so it stays runtime surface.
///
/// `ZfaVirtualClock` is also absent: it is the injectable clock seam of the
/// public runtime surface (issue #421) and remains reachable through the
/// testing barrel as well.
const Set<String> relocatedTestingSymbols = <String>{
  'ZfaProofHarness',
  'ZfaProofSuite',
  'ZfaBoundaryFuzzRunner',
  'ZfaWorldDifferentialGate',
  'ZfaSeededMutant',
  'ZfaBaselineMutant',
  'ZfaWireBoundaryProof',
  'FaultInjectingStoreAdapter',
};

/// Recursively resolves the exact set of public top-level symbols exported by
/// [barrelFilePath], following transitive `export` directives and applying
/// `show` / `hide` combinators at every hop without matching comments,
/// imports, or private `_` declarations.
Set<String> _resolveExportedPublicSymbols(
  String barrelFilePath, {
  Set<String>? visitedPaths,
}) {
  final normalizedPath = p.normalize(barrelFilePath);
  final visited = visitedPaths ?? <String>{};
  if (!visited.add(normalizedPath)) {
    return const <String>{};
  }

  final file = File(normalizedPath);
  if (!file.existsSync()) {
    throw StateError('Exported Dart file does not exist: $normalizedPath');
  }

  final unit = parseString(content: file.readAsStringSync()).unit;
  final exportedSymbols = <String>{};

  // 1. Collect public top-level declarations defined directly in this file.
  for (final declaration in unit.declarations) {
    if (declaration is TopLevelVariableDeclaration) {
      for (final variable in declaration.variables.variables) {
        final name = variable.name.lexeme;
        if (!name.startsWith('_')) {
          exportedSymbols.add(name);
        }
      }
      continue;
    }
    final name = _declaredName(declaration);
    if (name != null && !name.startsWith('_')) {
      exportedSymbols.add(name);
    }
  }

  // 1b. A `part` file is the SAME library: its public declarations (the
  // generated `*.zorphy.dart` archetypes) are exported with the library and
  // are subject to the same `show` combinators as hand-written ones.
  for (final directive in unit.directives.whereType<PartDirective>()) {
    final uri = directive.uri.stringValue;
    if (uri == null) continue;
    final partPath = p.normalize(p.join(p.dirname(normalizedPath), uri));
    final partFile = File(partPath);
    if (!partFile.existsSync()) {
      throw StateError('Part file does not exist: $partPath');
    }
    final partUnit = parseString(content: partFile.readAsStringSync()).unit;
    for (final declaration in partUnit.declarations) {
      if (declaration is TopLevelVariableDeclaration) {
        for (final variable in declaration.variables.variables) {
          final name = variable.name.lexeme;
          if (!name.startsWith('_')) {
            exportedSymbols.add(name);
          }
        }
        continue;
      }
      final name = _declaredName(declaration);
      if (name != null && !name.startsWith('_')) {
        exportedSymbols.add(name);
      }
    }
  }

  // 2. Follow transitive `export` directives and apply `show` / `hide` filters.
  final currentDir = p.dirname(normalizedPath);
  for (final directive in unit.directives.whereType<ExportDirective>()) {
    final uri = directive.uri.stringValue;
    if (uri == null || uri.startsWith('dart:')) {
      continue;
    }

    final targetPath = _resolveLibraryUriToPath(
      uri: uri,
      fromDirectory: currentDir,
    );
    if (targetPath == null) {
      continue;
    }

    var transitive = _resolveExportedPublicSymbols(
      targetPath,
      visitedPaths: Set<String>.of(visited),
    );

    final shown = <String>{};
    final hidden = <String>{};
    for (final combinator in directive.combinators) {
      if (combinator is ShowCombinator) {
        shown.addAll(combinator.shownNames.map((n) => n.name));
      } else if (combinator is HideCombinator) {
        hidden.addAll(combinator.hiddenNames.map((n) => n.name));
      }
    }

    if (shown.isNotEmpty) {
      transitive = transitive.intersection(shown);
    }
    if (hidden.isNotEmpty) {
      transitive = transitive.difference(hidden);
    }

    exportedSymbols.addAll(transitive);
  }

  return exportedSymbols;
}

/// The declared name of a top-level [declaration], or `null` for an unnamed
/// extension.
///
/// analyzer 14's `Declaration` base carries no `name`: a class, enum or
/// extension type exposes `ClassNamePart get namePart` (whose `typeName` is
/// the identifier token), while a mixin, extension, type alias or function
/// still exposes `Token[?] get name` directly. The name-bearing top-level kinds
/// are therefore enumerated here by their exported types.
String? _declaredName(CompilationUnitMember declaration) {
  if (declaration is ClassDeclaration) {
    return declaration.namePart.typeName.lexeme;
  }
  if (declaration is EnumDeclaration) {
    return declaration.namePart.typeName.lexeme;
  }
  if (declaration is ExtensionTypeDeclaration) {
    return declaration.namePart.typeName.lexeme;
  }
  if (declaration is MixinDeclaration) return declaration.name.lexeme;
  if (declaration is ExtensionDeclaration) {
    return declaration.name?.lexeme;
  }
  if (declaration is TypeAlias) return declaration.name.lexeme;
  if (declaration is FunctionDeclaration) return declaration.name.lexeme;
  return null;
}

String? _resolveLibraryUriToPath({
  required String uri,
  required String fromDirectory,
}) {
  if (uri.startsWith('package:zuraffa_core/')) {
    final relativeInsideLib = uri.substring('package:zuraffa_core/'.length);
    return p.normalize(p.join('lib', relativeInsideLib));
  }
  if (uri.startsWith('package:')) {
    // External package re-exports (e.g., zorphy_annotation) are outside lib/.
    return null;
  }
  return p.normalize(p.join(fromDirectory, uri));
}

void main() {
  group('zuraffa_core public API surface contract (#73, #76, ZFC-024)', () {
    test('AppFailure sealed union contains the exact 14 canonical variants across runtime and umbrella barrels', () {
      final samples = <runtime.AppFailure>[
        runtime.NetworkFailure.fromTrusted(message: 'net', isRetryable: true),
        runtime.RateLimitFailure.fromTrusted(
          message: 'rate_limit',
          isRetryable: true,
        ),
        runtime.TimeoutFailure.fromTrusted(
          message: 'timeout',
          isRetryable: true,
        ),
        runtime.BoundaryViolationFailure.fromTrusted(
          message: 'boundary',
          isRetryable: false,
          violations: const <FieldViolation>[],
        ),
        runtime.CancelledFailure.fromTrusted(
          message: 'cancelled',
          isRetryable: false,
        ),
        runtime.InterruptedFailure.fromTrusted(
          message: 'interrupted',
          isRetryable: true,
          requestId: 'req-1',
          partialOutput: <String, Object?>{'step': 1},
        ),
        runtime.ConflictFailure.fromTrusted(
          message: 'conflict',
          isRetryable: true,
        ),
        runtime.NotFoundFailure.fromTrusted(
          message: 'not_found',
          isRetryable: false,
        ),
        runtime.PolicyDeniedFailure.fromTrusted(
          message: 'policy',
          isRetryable: false,
        ),
        runtime.UnauthenticatedFailure.fromTrusted(
          message: 'unauthenticated',
          isRetryable: false,
        ),
        runtime.StorageFailure.fromTrusted(
          message: 'storage',
          isRetryable: true,
        ),
        runtime.UnexpectedFailure.fromTrusted(
          message: 'unexpected',
          isRetryable: false,
        ),
        runtime.SyncCursorRejectedFailure.fromTrusted(
          message: 'cursor',
          isRetryable: false,
        ),
        runtime.CompositeAbortFailure.fromTrusted(
          message: 'abort',
          isRetryable: false,
          failures: <runtime.AppFailure>[],
          attemptedCompensations: 0,
        ),
      ];

      final tags = <String>[
        for (final core.AppFailure f in samples)
          switch (f) {
            core.NetworkFailure() => 'NetworkFailure',
            core.RateLimitFailure() => 'RateLimitFailure',
            core.TimeoutFailure() => 'TimeoutFailure',
            core.BoundaryViolationFailure() => 'BoundaryViolationFailure',
            core.CancelledFailure() => 'CancelledFailure',
            core.InterruptedFailure() => 'InterruptedFailure',
            core.ConflictFailure() => 'ConflictFailure',
            core.NotFoundFailure() => 'NotFoundFailure',
            core.PolicyDeniedFailure() => 'PolicyDeniedFailure',
            core.UnauthenticatedFailure() => 'UnauthenticatedFailure',
            core.StorageFailure() => 'StorageFailure',
            core.UnexpectedFailure() => 'UnexpectedFailure',
            core.SyncCursorRejectedFailure() => 'SyncCursorRejectedFailure',
            core.CompositeAbortFailure() => 'CompositeAbortFailure',
          },
      ];

      expect(tags, hasLength(14));
      expect(tags.toSet(), hasLength(14));
    });

    test('ZfaPersistenceDescriptor is a sealed class with 3 concrete metadata descriptors', () {
      final descriptors = <runtime.ZfaPersistenceDescriptor>[
        const runtime.ZfaPersistenceDescriptor.inMemory(),
        runtime.ZfaPersistenceDescriptor.sqlite(),
        runtime.ZfaPersistenceDescriptor.fileWal(directoryPath: '/tmp/zfa'),
      ];

      final kinds = <String>[
        for (final core.ZfaPersistenceDescriptor d in descriptors)
          switch (d) {
            core.InMemoryPersistenceDescriptor() => 'inMemory',
            core.SqlitePersistenceDescriptor(:final tasksTable) =>
              'sqlite:$tasksTable',
            core.FileWalPersistenceDescriptor(:final schemaVersion) =>
              'fileWal:v$schemaVersion',
          },
      ];

      expect(kinds, <String>['inMemory', 'sqlite:zfa_tasks', 'fileWal:v1']);
    });

    test('lib/runtime.dart exports the stateless execution kernel and excludes durable, link, and store APIs', () {
      final runtimeSymbols = _resolveExportedPublicSymbols('lib/runtime.dart');

      expect(runtimeSymbols, <String>{
        r'$AppFailure',
        // #546: generated companions and the shared signal/link bases are now
        // exported (plain `dart run api_summary --check` must be green).
        'ZfaPoolStatsCopyWith',
        'ZfaPoolStatsLenses',
        'ZfaPrincipalCopyWith',
        'ZfaPrincipalLenses',
        'ZfaRouteStateCopyWith',
        'ZfaRouteStateLenses',
        'ZfaOwned',
        'ZfaNode',
        'ZfaDependency',
        r'$AsyncSlice',
        r'$AsyncSliceFailed',
        r'$AsyncSliceIdle',
        r'$AsyncSliceLoading',
        r'$AsyncSliceReady',
        r'$BoundaryViolationFailure',
        r'$CancelledFailure',
        r'$CompositeAbortFailure',
        r'$ConflictFailure',
        r'$DeferRecoveryPolicy',
        r'$EagerSingletonPolicy',
        r'$FileWalPersistenceDescriptor',
        r'$InMemoryPersistenceDescriptor',
        r'$InterruptedFailure',
        r'$LazySingletonPolicy',
        r'$NetworkFailure',
        r'$NotFoundFailure',
        r'$PolicyDeniedFailure',
        r'$RateLimitFailure',
        r'$RecoverOnStartupPolicy',
        r'$SqlitePersistenceDescriptor',
        r'$StorageFailure',
        r'$SyncCursorRejectedFailure',
        r'$TelemetryRecord',
        r'$TimeoutFailure',
        r'$UnauthenticatedFailure',
        r'$UnexpectedFailure',
        r'$ZfaAppVersionPolicy',
        r'$ZfaFeatureFlag',
        r'$ZfaDiBootstrapDescriptor',
        r'$ZfaLayerSpec',
        r'$ZfaRoute',
        r'$ZfaLeakReport',
        r'$ZfaFxRate',
        r'$ZfaMarketContext',
        r'$ZfaMoney',
        r'$ZfaPersistenceDescriptor',
        r'$ZfaPluginContract',
        r'$ZfaRecoveryPolicy',
        r'$ZfaSingletonPolicy',
        r'$ZfaTaskRecoveryOutcome',
        r'$ZfaTestingContract',
        r'$ZfaWidgetBridgeDescriptor',
        'AppFailure',
        'AppFailureWireCodecs',
        'AppFailureClassification',
        'AppFailureMockData',
        'AppFailureWhenE',
        'AppVersionGateService',
        'AppVersionPolicySource',
        'AppVersionStatus',
        'tryCompareAppVersions',
        'AsyncSlice',
        'AsyncSliceFailed',
        'AsyncSliceFailedCopyWith',
        'AsyncSliceFailedMorphing',
        'AsyncSliceIdle',
        'AsyncSliceIdleCopyWith',
        'AsyncSliceIdleMorphing',
        'AsyncSliceLoading',
        'AsyncSliceLoadingCopyWith',
        'AsyncSliceLoadingMorphing',
        'AsyncSliceReady',
        'AsyncSliceReadyCopyWith',
        'AsyncSliceReadyMorphing',
        'AsyncSliceWhenE',
        'BoundaryViolationFailure',
        'BoundaryViolationFailureCopyWith',
        'BoundaryViolationFailureFields',
        'BoundaryViolationFailureLenses',
        'BoundaryViolationFailureMockData',
        'BoundaryViolationFailureMorphing',
        'BulkheadMiddleware',
        'CancellationToken',
        'CancelledFailure',
        'CancelledFailureCopyWith',
        'CancelledFailureFields',
        'CancelledFailureLenses',
        'CancelledFailureMockData',
        'CancelledFailureMorphing',
        'CircuitBreakerMiddleware',
        'ClockService',
        'CompositeAbortFailure',
        'CompositeAbortFailureCopyWith',
        'CompositeAbortFailureFields',
        'CompositeAbortFailureLenses',
        'CompositeAbortFailureMockData',
        'CompositeAbortFailureMorphing',
        'ConflictFailure',
        'ConflictFailureCopyWith',
        'ConflictFailureFields',
        'ConflictFailureLenses',
        'ConflictFailureMockData',
        'ConflictFailureMorphing',
        'CostBudget',
        'CryptoHashService',
        'DedupeMiddleware',
        'DeferRecoveryPolicy',
        'DeferRecoveryPolicyCopyWith',
        'DeferRecoveryPolicyMockData',
        'DeferRecoveryPolicyMorphing',
        'EagerSingletonPolicy',
        'EagerSingletonPolicyCopyWith',
        'EagerSingletonPolicyMockData',
        'EagerSingletonPolicyMorphing',
        'EntityQuery',
        'Err',
        'FailureClassifier',
        'FeatureFlagCache',
        'FeatureFlagService',
        'FeatureFlagSource',
        'FileWalPersistenceDescriptor',
        'FileWalPersistenceDescriptorCopyWith',
        'FileWalPersistenceDescriptorFields',
        'FileWalPersistenceDescriptorLenses',
        'FileWalPersistenceDescriptorMockData',
        'FileWalPersistenceDescriptorMorphing',
        'I18nService',
        'IdempotencyOwnerService',
        'InMemoryPersistenceDescriptor',
        'InMemoryPersistenceDescriptorCopyWith',
        'InMemoryPersistenceDescriptorMockData',
        'InMemoryPersistenceDescriptorMorphing',
        'InMemoryReactionDeadLetter',
        'InMemoryZfaLink',
        'InlineComputePool',
        'InterruptedFailure',
        'InterruptedFailureCopyWith',
        'InterruptedFailureFields',
        'InterruptedFailureLenses',
        'InterruptedFailureMockData',
        'InterruptedFailureMorphing',
        'KeyValueStore',
        'LazySingletonPolicy',
        'LazySingletonPolicyCopyWith',
        'LazySingletonPolicyMockData',
        'LazySingletonPolicyMorphing',
        'NetworkFailure',
        'NetworkFailureCopyWith',
        'NetworkFailureFields',
        'NetworkFailureLenses',
        'NetworkFailureMockData',
        'NetworkFailureMorphing',
        'NetworkFailureReason',
        'NotFoundFailure',
        'NotFoundFailureCopyWith',
        'NotFoundFailureFields',
        'NotFoundFailureLenses',
        'NotFoundFailureMockData',
        'NotFoundFailureMorphing',
        'Ok',
        'PatchDraft',
        'PolicyDeniedFailure',
        'PolicyDeniedFailureCopyWith',
        'PolicyDeniedFailureFields',
        'PolicyDeniedFailureLenses',
        'PolicyDeniedFailureMockData',
        'PolicyDeniedFailureMorphing',
        'PolicyMiddleware',
        'RandomIdService',
        'RateLimitFailure',
        'RateLimitFailureCopyWith',
        'RateLimitFailureFields',
        'RateLimitFailureLenses',
        'RateLimitFailureMockData',
        'RateLimitFailureMorphing',
        'RateLimitMiddleware',
        'RecoverOnStartupPolicy',
        'RecoverOnStartupPolicyCopyWith',
        'RecoverOnStartupPolicyMockData',
        'RecoverOnStartupPolicyMorphing',
        'RemovableKeyValueStore',
        'Result',
        'RetryMiddleware',
        'SchedulerService',
        'SecureCredentialService',
        'SessionService',
        'SqlitePersistenceDescriptor',
        'SqlitePersistenceDescriptorCopyWith',
        'SqlitePersistenceDescriptorFields',
        'SqlitePersistenceDescriptorLenses',
        'SqlitePersistenceDescriptorMockData',
        'SqlitePersistenceDescriptorMorphing',
        'StorageFailure',
        'StorageFailureCopyWith',
        'StorageFailureFields',
        'StorageFailureLenses',
        'StorageFailureMockData',
        'StorageFailureMorphing',
        'StreamBackpressurePolicy',
        'SyncCursorRejectedFailure',
        'SyncCursorRejectedFailureCopyWith',
        'SyncCursorRejectedFailureFields',
        'SyncCursorRejectedFailureLenses',
        'SyncCursorRejectedFailureMockData',
        'SyncCursorRejectedFailureMorphing',
        'TelemetryInstrumentation',
        'TelemetryMiddleware',
        'TelemetryRecord',
        'TelemetryRecordCopyWith',
        'TelemetryRecordFields',
        'TelemetryRecordLenses',
        'TelemetryRecordMockData',
        'TelemetrySeverity',
        'TelemetrySignalKind',
        'TelemetrySinkService',
        'TelemetryStatus',
        'TimeoutFailure',
        'TimeoutFailureCopyWith',
        'TimeoutFailureFields',
        'TimeoutFailureLenses',
        'TimeoutFailureMockData',
        'TimeoutFailureMorphing',
        'TokenRefreshMiddleware',
        'UnauthenticatedFailure',
        'UnauthenticatedFailureCopyWith',
        'UnauthenticatedFailureFields',
        'UnauthenticatedFailureLenses',
        'UnauthenticatedFailureMockData',
        'UnauthenticatedFailureMorphing',
        'UnexpectedFailure',
        'UnexpectedFailureCopyWith',
        'UnexpectedFailureFields',
        'UnexpectedFailureLenses',
        'UnexpectedFailureMockData',
        'UnexpectedFailureMorphing',
        'ZfaAppVersionPolicy',
        'ZfaAppVersionPolicyCopyWith',
        'ZfaAppVersionPolicyFields',
        'ZfaAppVersionPolicyLenses',
        'ZfaAppVersionPolicyMockData',
        'ZfaBackgroundUseCase',
        'ZfaCallbackFailureClassifier',
        'ZfaCancellation',
        'ZfaCapabilityDescriptor',
        'ZfaChainedFailureClassifier',
        'ZfaCircuitState',
        'ZfaClock',
        'ZfaCodec',
        'ZfaCollectionPressure',
        'ZfaComputePool',
        'ZfaComputed',
        'ZfaContext',
        'ZfaConnectivityService',
        'ZfaConnectivityState',
        'ZfaContextAbortedException',
        'ZfaController',
        'ZfaCostLedger',
        'ZfaDefaultController',
        'ZfaDescriptorPrincipalKey',
        'ZfaDiBootstrapDescriptor',
        'ZfaDiBootstrapDescriptorCopyWith',
        'ZfaDiBootstrapDescriptorFields',
        'ZfaDiBootstrapDescriptorLenses',
        'ZfaDiBootstrapDescriptorMockData',
        'ZfaDrainOutcome',
        'ZfaDurableTask',
        'ZfaEffect',
        'ZfaFailureClassifier',
        'ZfaFeatureFlag',
        'ZfaLinkDescriptor',
        'ZfaFeatureFlagCopyWith',
        'ZfaFeatureFlagFields',
        'ZfaFeatureFlagLenses',
        'ZfaFeatureFlagMockData',
        'ZfaFeatureFlagType',
        'ZfaFeatureState',
        'ZfaFxRate',
        'ZfaFxRateCopyWith',
        'ZfaFxRateFields',
        'ZfaFxRateLenses',
        'ZfaFxRateMockData',
        'ZfaHandler',
        'ZfaLayerSpec',
        'ZfaLayerSpecCopyWith',
        'ZfaLayerSpecFields',
        'ZfaLayerSpecLenses',
        'ZfaLayerSpecMockData',
        'ZfaLeakReport',
        'ZfaLeakReportCopyWith',
        'ZfaLeakReportDerived',
        'ZfaLeakReportFields',
        'ZfaLeakReportLenses',
        'ZfaLeakReportMockData',
        'ZfaLink',
        'ZfaLinkBase',
        'ZfaMarketContext',
        'ZfaMarketContextCopyWith',
        'ZfaMarketContextFields',
        'ZfaMarketContextLenses',
        'ZfaMarketContextMockData',
        'ZfaMiddleware',
        'ZfaMisuseError',
        'ZfaMoney',
        'ZfaMoneyArithmetic',
        'ZfaMoneyCopyWith',
        'ZfaMoneyFields',
        'ZfaMoneyLenses',
        'ZfaMoneyMockData',
        'ZfaMoneyRounding',
        'ZfaNavigationPort',
        'ZfaNext',
        'ZfaPersistenceDescriptor',
        'ZfaPersistenceDescriptorWireCodecs',
        'ZfaPersistenceDescriptorMockData',
        'ZfaPersistenceDescriptorWhenE',
        'ZfaPatchDecoder',
        'ZfaPhase',
        'ZfaPipeline',
        'ZfaPlatformCallGuard',
        'ZfaPlatformFailureMapper',
        'ZfaPlatformPort',
        'ZfaPlatformPortRegistry',
        'ZfaPluginContract',
        'ZfaPluginContractCopyWith',
        'ZfaPluginContractFields',
        'ZfaPluginContractLenses',
        'ZfaPluginContractMockData',
        'ZfaPool',
        'ZfaPoolStats',
        'ZfaPresenter',
        'ZfaPrincipal',
        'ZfaPrincipalKind',
        'ZfaReaction',
        'ZfaReactionBus',
        'ZfaReactionDeadLetter',
        'ZfaReactionDeadLetterEntry',
        'ZfaReactionHop',
        'ZfaReactionIntentCodec',
        'ZfaReactionRetryPolicy',
        'ZfaReactionRun',
        'ZfaReactionRunner',
        'ZfaRecoveryPolicy',
        'ZfaRecoveryPolicyWireCodecs',
        'ZfaRecoveryPolicyMockData',
        'ZfaRecoveryPolicyWhenE',
        'ZfaReplayDeclaringIntent',
        'ZfaRoute',
        'ZfaRouteCopyWith',
        'ZfaRouteFields',
        'ZfaRouteGuard',
        'ZfaRouteIngress',
        'ZfaRouteLenses',
        'ZfaRouteMockData',
        'ZfaRouteParams',
        'ZfaRouteState',
        'ZfaRuntimeTypeFailureClassifier',
        'ZfaServiceKey',
        'ZfaServiceRegistry',
        'ZfaServiceScope',
        'ZfaSignal',
        'ZfaSignalLeakDetector',
        'ZfaSingletonPolicy',
        'ZfaSingletonPolicyWireCodecs',
        'ZfaSingletonPolicyMockData',
        'ZfaSingletonPolicyWhenE',
        'ZfaStreamUseCase',
        'ZfaSyncUseCase',
        'ZfaSystemClock',
        'ZfaTaskRecoveryOutcome',
        'ZfaTaskRecoveryOutcomeCopyWith',
        'ZfaTaskRecoveryOutcomeFields',
        'ZfaTaskRecoveryOutcomeLenses',
        'ZfaTaskRecoveryOutcomeMockData',
        'ZfaTaskRetryPolicy',
        'ZfaTestingContract',
        'ZfaTestingContractCopyWith',
        'ZfaTestingContractFields',
        'ZfaTestingContractLenses',
        'ZfaTestingContractMockData',
        'ZfaTokenMint',
        'ZfaTokenRefresher',
        'ZfaTransportFailureClassifier',
        'ZfaUseCase',
        'ZfaVirtualClock',
        'ZfaWidgetBridgeDescriptor',
        'ZfaWidgetBridgeDescriptorCopyWith',
        'ZfaWidgetBridgeDescriptorFields',
        'ZfaWidgetBridgeDescriptorLenses',
        'ZfaWidgetBridgeDescriptorMockData',
        'appFailureFromWireChecked',
        'asyncSliceFromWire',
        'compareAppVersions',
        'intentDigest',
        'kZfaPluginApiVersion',
        'tryDecodePluginContract',
        'zfaAwaitDrain',
        'zfaBatch',
        'zfaIso4217MinorUnitDigits',
        'zfaIso4217MinorUnits',
        'zfaContextSpanRecord',
        'zfaMetricRecord',
        'zfaPlatformChannelErrorCode',
        'zfaPlatformMissingPluginCode',
        'zfaPlatformNativeErrorCode',
        'zfaSpanRecord',
        'zfaTransportErrorTypeNames',
        'zfaUntracked',
        // zorphy 5.0.0 emitter additions (#1746/#1747): Field ->
        // ZorphyDescriptorField plus the new WireFixtures/Fields companions.
        'AppFailureWireFixtures',
        'BoundaryViolationFailureWireFixtures',
        'CancelledFailureWireFixtures',
        'CompositeAbortFailureWireFixtures',
        'ConflictFailureWireFixtures',
        'DeferRecoveryPolicyWireFixtures',
        'EagerSingletonPolicyWireFixtures',
        'FileWalPersistenceDescriptorWireFixtures',
        'InMemoryPersistenceDescriptorWireFixtures',
        'InterruptedFailureWireFixtures',
        'LazySingletonPolicyWireFixtures',
        'NetworkFailureWireFixtures',
        'NotFoundFailureWireFixtures',
        'PolicyDeniedFailureWireFixtures',
        'RateLimitFailureWireFixtures',
        'RecoverOnStartupPolicyWireFixtures',
        'SqlitePersistenceDescriptorWireFixtures',
        'StorageFailureWireFixtures',
        'SyncCursorRejectedFailureWireFixtures',
        'TelemetryRecordWireFixtures',
        'TimeoutFailureWireFixtures',
        'UnauthenticatedFailureWireFixtures',
        'UnexpectedFailureWireFixtures',
        'ZfaAppVersionPolicyWireFixtures',
        'ZfaDiBootstrapDescriptorWireFixtures',
        'ZfaFeatureFlagWireFixtures',
        'ZfaFxRateWireFixtures',
        'ZfaLayerSpecWireFixtures',
        'ZfaLeakReportWireFixtures',
        'ZfaMarketContextWireFixtures',
        'ZfaMoneyWireFixtures',
        'ZfaPersistenceDescriptorWireFixtures',
        'ZfaPluginContractWireFixtures',
        'ZfaRecoveryPolicyWireFixtures',
        'ZfaRouteWireFixtures',
        'ZfaSingletonPolicyWireFixtures',
        'ZfaTaskRecoveryOutcomeWireFixtures',
        'ZfaTestingContractWireFixtures',
        'ZfaWidgetBridgeDescriptorWireFixtures',
      });

      // The test-only proof/fuzz/fault harnesses live in `testing.dart`
      // (issue #294): no production barrel may export them.
      expect(
        runtimeSymbols.intersection(relocatedTestingSymbols),
        isEmpty,
        reason:
            'runtime.dart must not export test-only harnesses '
            '($relocatedTestingSymbols)',
      );

      // The generator-input archetype stays out of the barrel: `$`-prefixed
      // declarations are hidden by the export's `show` clause, so consumers
      // reach only the generated route surface.
      expect(runtimeSymbols, isNot(contains(r'$ZfaRouteState')));

      // Guard against false positives: runtime.dart must never leak durable, link, or store types.
      expect(
        runtimeSymbols.intersection(<String>{
          'ZfaTask',
          'ZfaTaskPhase',
          'ZfaTaskRunner',
          'ZfaTaskRegistry',
          'ZfaTaskStorage',
          'ZfaMemo',
          'ZfaDurableUseCase',
          'ZfaIdempotencyStore',
          'ZfaIdempotencyStorage',
          'ZfaWalJournal',
          'ZfaJournalStorage',
          'ZfaIntentRegistry',
          'ZfaSyncOutbox',
          'ZfaOutboxStorage',
          'ZfaOutboxCodec',
          'ZfaOutboxEntry',
          'ZfaSupervisor',
          'InMemoryZfaStore',
        }),
        isEmpty,
      );
      // The #81 effect-domain split put the link tier inside runtime; issue
      // #684 moved the io-bound link barrel to the native entrypoint
      // (lib/io.dart), so runtime.dart no longer exports it. It stays absent
      // from the exclusion list above and from the runtime barrel, reachable
      // only through the native entrypoint.
    });

    test('lib/durable.dart exports crash-recovery, task, idempotency, WAL, and outbox APIs without leaking runtime/link/store types', () {
      final durableSymbols = _resolveExportedPublicSymbols('lib/durable.dart');

      expect(durableSymbols, <String>{
        // The background scheduler contract (zuraffa_core#412).
        r'$ZfaBackgroundSchedule',
        // #546: generated companions and the journal durability enum are now
        // exported (plain `dart run api_summary --check` must be green).
        'ZfaIdempotencyRecordCopyWith',
        'ZfaIdempotencyRecordLenses',
        'ZfaOutboxEntryCopyWith',
        'ZfaOutboxEntryLenses',
        'ZfaTaskCheckpointCopyWith',
        'ZfaTaskCheckpointLenses',
        'ZfaTaskRecordCopyWith',
        'ZfaTaskRecordLenses',
        'ZfaWalRecordCopyWith',
        'ZfaWalRecordLenses',
        'ZfaJournalStorageDurability',
        'ZfaBackgroundBackoffPolicy',
        'ZfaBackgroundCheckpointLedger',
        'ZfaBackgroundRunOutcome',
        'ZfaBackgroundSchedule',
        'ZfaBackgroundScheduleCopyWith',
        'ZfaBackgroundScheduleFields',
        'ZfaBackgroundScheduleLenses',
        'ZfaBackgroundScheduleMockData',
        'ZfaBackgroundSchedulerPort',
        'ZfaBackgroundSchedulerSubject',
        r'$CacheFirstPolicy',
        r'$CachePolicy',
        r'$NetworkFirstPolicy',
        r'$NoCachePolicy',
        r'$StaleWhileRevalidatePolicy',
        'CacheFirstPolicy',
        'CacheFirstPolicyCopyWith',
        'CacheFirstPolicyFields',
        'CacheFirstPolicyLenses',
        'CacheFirstPolicyMockData',
        'CacheFirstPolicyMorphing',
        'CachePolicy',
        'CachePolicyWireCodecs',
        'CachePolicyMockData',
        'CachePolicyWhenE',
        'CachedAsset',
        r'$ZfaFlightRecord',
        r'$ZfaIncidentBundle',
        'InMemoryFlightRecorderArchive',
        'InMemoryIdempotencyStorage',
        'ZfaFlightRecord',
        'ZfaFlightRecordCopyWith',
        'ZfaFlightRecordFields',
        'ZfaFlightRecordKind',
        'ZfaFlightRecordLenses',
        'ZfaFlightRecordMockData',
        'ZfaFlightRecorder',
        'ZfaFlightRecorderArchive',
        'ZfaIncidentBundle',
        'ZfaIncidentBundleConnectivity',
        'ZfaIncidentBundleCopyWith',
        'ZfaIncidentBundleFields',
        'ZfaIncidentBundleLenses',
        'ZfaIncidentBundleMockData',
        'ZfaIncidentBundleTraceJson',
        'ZfaPiiRedactionPolicy',
        'InMemoryJournalSegment',
        'InMemoryJournalStorage',
        'InMemoryOutboxStorage',
        'InMemoryTaskStorage',
        'InMemoryZfaStore',
        'JsonlJournalStorage',
        'NetworkFirstPolicy',
        'NetworkFirstPolicyCopyWith',
        'NetworkFirstPolicyFields',
        'NetworkFirstPolicyLenses',
        'NetworkFirstPolicyMockData',
        'NetworkFirstPolicyMorphing',
        'NoCachePolicy',
        'NoCachePolicyCopyWith',
        'NoCachePolicyMockData',
        'NoCachePolicyMorphing',
        'StaleWhileRevalidatePolicy',
        'StaleWhileRevalidatePolicyCopyWith',
        'StaleWhileRevalidatePolicyFields',
        'StaleWhileRevalidatePolicyLenses',
        'StaleWhileRevalidatePolicyMockData',
        'StaleWhileRevalidatePolicyMorphing',
        'ZfaBootstrapBuilder',
        'ZfaCacheDecoder',
        'ZfaCheckpointStatus',
        'ZfaConflictStrategy',
        'ZfaDecodedOutboxMutation',
        'ZfaDescriptorPrincipalKey',
        'ZfaDocument',
        'ZfaDurableUseCase',
        'ZfaIdempotencyRecord',
        'ZfaIdempotencyStatus',
        'ZfaIdempotencyStorage',
        'ZfaIdempotencyStorageProfiles',
        'ZfaIdempotencyStore',
        'ZfaIndexPlanKind',
        'ZfaIntentRegistry',
        'ZfaJournalSegment',
        'ZfaJournalStorage',
        'ZfaJournalStorageProfiles',
        'ZfaMediaCacheService',
        'ZfaMemo',
        'ZfaMockSeedBuilder',
        'ZfaModule',
        'ZfaOutboxCodec',
        'ZfaOutboxDrain',
        'ZfaOutboxEntry',
        'ZfaOutboxStorage',
        'ZfaOutboxStorageProfiles',
        'ZfaPhaseRuntime',
        'ZfaProfileScope',
        'ZfaProfileScoped',
        'ZfaQuery',
        'ZfaQueryPlan',
        'ZfaReplayPolicy',
        'ZfaSchemaMigration',
        'ZfaSchemaMigrationPlan',
        'ZfaStore',
        'ZfaStoreAdapter',
        'ZfaStoreBatch',
        'ZfaStoreCacheMiddleware',
        'ZfaStoreCommit',
        'ZfaStoreIndex',
        'ZfaStoreIndexTuple',
        'ZfaStoreKeyRef',
        'ZfaStoreMutation',
        'ZfaStoreMutationEntry',
        'ZfaStoreMutationKind',
        'ZfaStoreOp',
        'ZfaSupervisor',
        'ZfaSyncConflict',
        'ZfaSyncDrainPolicy',
        'ZfaSyncOutbox',
        'ZfaSyncPull',
        'ZfaSyncTick',
        'ZfaSyncTransport',
        'ZfaSyncWorker',
        'ZfaTask',
        'ZfaTaskCheckpoint',
        'ZfaTaskPhase',
        'ZfaTaskRecord',
        'ZfaTaskRegistry',
        'ZfaTaskResumeOutcome',
        'ZfaTaskRunner',
        'ZfaTaskStatus',
        'ZfaTaskStorage',
        'ZfaTaskStorageProfiles',
        'ZfaTypeRegistry',
        'ZfaWalJournal',
        'ZfaWalReactionDeadLetter',
        'ZfaWalRecord',
        'ZfaWalRecordKey',
        'ZfaWalStatus',
        'ZfaWatch',
        'zfaCanonicalDigest',
        'zfaCanonicalJson',
        'zfaCanonicalKeyText',
        'zfaDecodeOutboxEntry',
        'zfaDecodePrincipalKey',
        'zfaDecodeTaskRecord',
        'zfaDescriptorOutboxCodec',
        'zfaEncodePrincipalKey',
        'zfaMergeThreeWay',
        'zfaPrincipalKeyDigest',
        'zfaPrincipalKeyWireDigest',
        'zfaPrincipalKeyWireValue',
        'zfaSamePrincipalKey',
        'zfaStoreIndex',
        'zfaSyncIdempotencyKey',
        'zfaDefaultSensitiveKeyFragments',
        'zfaIncidentBundleFromTraceJson',
        'zfaIncidentBundleSchemaVersion',
        'zfaRedactedMarker',
        'zfaStableFailureName',
        // zorphy 5.0.0 emitter additions (#1746/#1747): Field ->
        // ZorphyDescriptorField plus the new WireFixtures/Fields companions.
        'CacheFirstPolicyWireFixtures',
        'CachePolicyWireFixtures',
        'NetworkFirstPolicyWireFixtures',
        'NoCachePolicyWireFixtures',
        'StaleWhileRevalidatePolicyWireFixtures',
        'ZfaBackgroundScheduleWireFixtures',
        'ZfaFlightRecordWireFixtures',
        'ZfaIncidentBundleWireFixtures',
      });

      // The fault injector is a test-only harness (issue #294): it belongs to
      // `testing.dart`, never to the durable production barrel.
      expect(
        durableSymbols.intersection(relocatedTestingSymbols),
        isEmpty,
        reason:
            'durable.dart must not export test-only harnesses '
            '($relocatedTestingSymbols)',
      );

      // Guard against false positives: durable.dart does not re-export runtime or link types.
      expect(
        durableSymbols.intersection(<String>{
          'ZfaUseCase',
          'ZfaContext',
          'Result',
          'AppFailure',
          'ZfaPersistenceDescriptor',
          'ZfaLink',
          'SocketZfaLink',
        }),
        isEmpty,
      );
    });

    test('lib/testing.dart exports the relocated proof/fuzz/fault harnesses beside the shared storage conformance suites', () {
      final testingSymbols = _resolveExportedPublicSymbols('lib/testing.dart');

      // An exact-set pin: the barrel is a curated list, so any new export is
      // a deliberate act that updates this test in the same PR.
      expect(testingSymbols, <String>{
        // The #294 relocation: test-only harnesses out of the production
        // barrels and into the testing barrel.
        ...relocatedTestingSymbols,
        // The clock seam is public runtime surface (issue #421); the testing
        // barrel keeps re-exporting it for test-only consumers.
        'ZfaVirtualClock',
        // Scenario-selection policy for generated mock/fake providers and ports.
        'MockScenarioPolicy',
        // The background scheduler reference adapter and conformance suite
        // (zuraffa_core#412).
        'InMemoryBackgroundScheduler',
        'ZfaBackgroundSchedulerConformanceSuite',
        // The ZFC-020 telemetry sink providers: the no-op default and the
        // recording one assertions read.
        'NoopTelemetrySink',
        'RecordingTelemetrySink',
        // The zuraffa_core#350 in-memory config providers: a feature-flag
        // source, its offline cache, and the app-version policy source.
        'InMemoryAppVersionPolicySource',
        'InMemoryFeatureFlagCache',
        'InMemoryFeatureFlagSource',
        // The shared storage conformance suites.
        'ZfaConformanceExpectEqualFn',
        'ZfaConformanceFailFn',
        'ZfaConformanceGroupFn',
        'ZfaConformanceHarness',
        'ZfaConformanceTearDownFn',
        'ZfaConformanceTestFn',
        'ZfaPlatformConformanceSuite',
        'ZfaPlatformConformanceSubject',
        'runIdempotencyStorageConformanceSuite',
        'runJournalStorageConformanceSuite',
        'runOutboxStorageConformanceSuite',
        'runStoreAdapterConformanceSuite',
        'runTaskStorageConformanceSuite',
        // The remaining public surface of the proof/fuzz/differential and
        // fault-injection libraries re-exported above, generated archetype
        // companions included.
        r'$ZfaDiffReport',
        r'$ZfaDiffRow',
        r'$ZfaFuzzCase',
        r'$ZfaFuzzOutcome',
        r'$ZfaFuzzRejection',
        r'$ZfaFuzzReport',
        r'$ZfaMutantRow',
        r'$ZfaProofReport',
        r'$ZfaProofSuiteReport',
        'ZfaDiffClass',
        'ZfaDiffOutcome',
        'ZfaDiffReport',
        'ZfaDiffReportCopyWith',
        'ZfaDiffReportDerived',
        'ZfaDiffReportFields',
        'ZfaDiffReportLenses',
        'ZfaDiffReportMockData',
        'ZfaDiffRow',
        'ZfaDiffRowCopyWith',
        'ZfaDiffRowFields',
        'ZfaDiffRowLenses',
        'ZfaDiffRowMockData',
        'ZfaDiffVerdict',
        'ZfaDifferentialBehavior',
        'ZfaFuzzCase',
        'ZfaFuzzCaseCopyWith',
        'ZfaFuzzCaseFields',
        'ZfaFuzzCaseLenses',
        'ZfaFuzzCaseMockData',
        'ZfaFuzzOutcome',
        'ZfaFuzzOutcomeCopyWith',
        'ZfaFuzzOutcomeFields',
        'ZfaFuzzOutcomeLenses',
        'ZfaFuzzOutcomeMockData',
        'ZfaFuzzRejection',
        'ZfaFuzzRejectionCopyWith',
        'ZfaFuzzRejectionFields',
        'ZfaFuzzRejectionLenses',
        'ZfaFuzzRejectionMockData',
        'ZfaFuzzReport',
        'ZfaFuzzReportCopyWith',
        'ZfaFuzzReportDerived',
        'ZfaFuzzReportFields',
        'ZfaFuzzReportLenses',
        'ZfaFuzzReportMockData',
        'ZfaMutantRow',
        'ZfaMutantRowCopyWith',
        'ZfaMutantRowFields',
        'ZfaMutantRowLenses',
        'ZfaMutantRowMockData',
        'ZfaMutantVariant',
        'ZfaProofFlow',
        'ZfaProofReport',
        'ZfaProofReportCopyWith',
        'ZfaProofReportDerived',
        'ZfaProofReportFields',
        'ZfaProofReportLenses',
        'ZfaProofReportMockData',
        'ZfaProofSuiteReport',
        'ZfaProofSuiteReportCertified',
        'ZfaProofSuiteReportCopyWith',
        'ZfaProofSuiteReportFields',
        'ZfaProofSuiteReportLenses',
        'ZfaProofSuiteReportMockData',
        'ZfaIncidentReplay',
        'ZfaIncidentReplayHandler',
        'ZfaIncidentReplayResult',
        // zorphy 5.0.0 emitter additions (#1746/#1747): Field ->
        // ZorphyDescriptorField plus the new WireFixtures/Fields companions.
        'FaultInjectingStoreAdapter',
        'ZfaBaselineMutant',
        'ZfaBoundaryFuzzRunner',
        'ZfaDiffReportWireFixtures',
        'ZfaDiffRowWireFixtures',
        'ZfaFuzzCaseWireFixtures',
        'ZfaFuzzOutcomeWireFixtures',
        'ZfaFuzzRejectionWireFixtures',
        'ZfaFuzzReportWireFixtures',
        'ZfaMutantRowWireFixtures',
        'ZfaProofHarness',
        'ZfaProofReportWireFixtures',
        'ZfaProofSuite',
        'ZfaProofSuiteReportWireFixtures',
        'ZfaSeededMutant',
        'ZfaWireBoundaryProof',
        'ZfaWorldDifferentialGate',
      });

      // Compile-time verification that the suite entrypoints resolve through
      // the testing barrel without a runner dependency.
      expect(testing.ZfaConformanceHarness, isNotNull);
      expect(testing.runTaskStorageConformanceSuite, isNotNull);
      expect(testing.runIdempotencyStorageConformanceSuite, isNotNull);
      expect(testing.runJournalStorageConformanceSuite, isNotNull);
      expect(testing.runOutboxStorageConformanceSuite, isNotNull);
      expect(testing.runStoreAdapterConformanceSuite, isNotNull);

      // Compile-time verification that every relocated harness resolves
      // through the testing barrel.
      expect(testing.ZfaVirtualClock, isNotNull);
      expect(testing.ZfaProofHarness, isNotNull);
      expect(testing.ZfaProofSuite, isNotNull);
      expect(testing.ZfaBoundaryFuzzRunner, isNotNull);
      expect(testing.ZfaWorldDifferentialGate, isNotNull);
      expect(testing.ZfaSeededMutant, isNotNull);
      expect(testing.ZfaWireBoundaryProof, isNotNull);
      expect(testing.FaultInjectingStoreAdapter, isNotNull);
      expect(testing.InMemoryBackgroundScheduler, isNotNull);
      expect(testing.ZfaBackgroundSchedulerConformanceSuite, isNotNull);
      expect(testing.MockScenarioPolicy, isNotNull);
      expect(testing.NoopTelemetrySink, isNotNull);
      expect(testing.RecordingTelemetrySink, isNotNull);
      expect(testing.ZfaIncidentReplay, isNotNull);

      // `ZfaSignalLeakDetector` is consumed by `zuraffa_flutter` under
      // `kDebugMode` / `assert` without a testing-barrel import, so it is
      // runtime surface and must not appear here (issue #294 guardrail).
      expect(testingSymbols, isNot(contains('ZfaSignalLeakDetector')));

      // The suite library must stay free of runner coupling and of every
      // runtime type: the backends it exercises are supplied by the caller.
      expect(
        testingSymbols.intersection(<String>{
          'ZfaUseCase',
          'ZfaContext',
          'Result',
          'AppFailure',
          'ZfaPersistenceDescriptor',
          'ZfaTask',
          'ZfaTaskStorage',
          'ZfaIdempotencyStorage',
          'ZfaJournalStorage',
          'ZfaOutboxStorage',
          'ZfaLink',
          'InMemoryZfaStore',
        }),
        isEmpty,
      );
    });

    test('lib/zuraffa_core.dart umbrella barrel exports runtime, durable, link, and store surfaces cleanly', () {
      final coreSymbols = _resolveExportedPublicSymbols(
        'lib/zuraffa_core.dart',
      );

      expect(coreSymbols, <String>{
        // Exact allowlist (issue #683): every symbol the umbrella
        // resolver reports, with no extras and no omissions. The resolver
        // does not follow external package re-exports
        // (package:zorphy_annotation), so the zorro surface is covered by
        // the Field-leak test below, not by this set. Adding an export is a
        // deliberate act — update this set in the same PR. Raw strings keep
        // the $-prefixed archetype names literal.
        r'$AppFailure',
        r'$AsyncSlice',
        r'$AsyncSliceFailed',
        r'$AsyncSliceIdle',
        r'$AsyncSliceLoading',
        r'$AsyncSliceReady',
        r'$BoundaryViolationFailure',
        r'$CacheFirstPolicy',
        r'$CachePolicy',
        r'$CancelledFailure',
        r'$CompositeAbortFailure',
        r'$ConflictFailure',
        r'$DeferRecoveryPolicy',
        r'$EagerSingletonPolicy',
        r'$FileWalPersistenceDescriptor',
        r'$InMemoryPersistenceDescriptor',
        r'$InterruptedFailure',
        r'$LazySingletonPolicy',
        r'$NetworkFailure',
        r'$NetworkFirstPolicy',
        r'$NoCachePolicy',
        r'$NotFoundFailure',
        r'$PolicyDeniedFailure',
        r'$RateLimitFailure',
        r'$RecoverOnStartupPolicy',
        r'$SqlitePersistenceDescriptor',
        r'$StaleWhileRevalidatePolicy',
        r'$StorageFailure',
        r'$SyncCursorRejectedFailure',
        r'$TelemetryRecord',
        r'$TimeoutFailure',
        r'$UnauthenticatedFailure',
        r'$UnexpectedFailure',
        r'$ZfaAppVersionPolicy',
        r'$ZfaBackgroundSchedule',
        r'$ZfaDiBootstrapDescriptor',
        r'$ZfaFeatureFlag',
        r'$ZfaFlightRecord',
        r'$ZfaFxRate',
        r'$ZfaIncidentBundle',
        r'$ZfaLayerSpec',
        r'$ZfaLeakReport',
        r'$ZfaMarketContext',
        r'$ZfaMoney',
        r'$ZfaPersistenceDescriptor',
        r'$ZfaPluginContract',
        r'$ZfaRecoveryPolicy',
        r'$ZfaRoute',
        r'$ZfaSingletonPolicy',
        r'$ZfaTaskRecoveryOutcome',
        r'$ZfaTestingContract',
        r'$ZfaWidgetBridgeDescriptor',
        r'AppFailure',
        r'AppFailureClassification',
        r'AppFailureMockData',
        r'AppFailureWhenE',
        r'AppFailureWireCodecs',
        r'AppVersionGateService',
        r'AppVersionPolicySource',
        r'AppVersionStatus',
        r'AsyncSlice',
        r'AsyncSliceFailed',
        r'AsyncSliceFailedCopyWith',
        r'AsyncSliceFailedMorphing',
        r'AsyncSliceIdle',
        r'AsyncSliceIdleCopyWith',
        r'AsyncSliceIdleMorphing',
        r'AsyncSliceLoading',
        r'AsyncSliceLoadingCopyWith',
        r'AsyncSliceLoadingMorphing',
        r'AsyncSliceReady',
        r'AsyncSliceReadyCopyWith',
        r'AsyncSliceReadyMorphing',
        r'AsyncSliceWhenE',
        r'BoundaryViolationFailure',
        r'BoundaryViolationFailureCopyWith',
        r'BoundaryViolationFailureFields',
        r'BoundaryViolationFailureLenses',
        r'BoundaryViolationFailureMockData',
        r'BoundaryViolationFailureMorphing',
        r'BulkheadMiddleware',
        r'CacheFirstPolicy',
        r'CacheFirstPolicyCopyWith',
        r'CacheFirstPolicyFields',
        r'CacheFirstPolicyLenses',
        r'CacheFirstPolicyMockData',
        r'CacheFirstPolicyMorphing',
        r'CachePolicy',
        r'CachePolicyMockData',
        r'CachePolicyWhenE',
        r'CachePolicyWireCodecs',
        r'CachedAsset',
        r'CancellationToken',
        r'CancelledFailure',
        r'CancelledFailureCopyWith',
        r'CancelledFailureFields',
        r'CancelledFailureLenses',
        r'CancelledFailureMockData',
        r'CancelledFailureMorphing',
        r'CircuitBreakerMiddleware',
        r'ClockService',
        r'CompositeAbortFailure',
        r'CompositeAbortFailureCopyWith',
        r'CompositeAbortFailureFields',
        r'CompositeAbortFailureLenses',
        r'CompositeAbortFailureMockData',
        r'CompositeAbortFailureMorphing',
        r'ConflictFailure',
        r'ConflictFailureCopyWith',
        r'ConflictFailureFields',
        r'ConflictFailureLenses',
        r'ConflictFailureMockData',
        r'ConflictFailureMorphing',
        r'CostBudget',
        r'CryptoHashService',
        r'DedupeMiddleware',
        r'DeferRecoveryPolicy',
        r'DeferRecoveryPolicyCopyWith',
        r'DeferRecoveryPolicyMockData',
        r'DeferRecoveryPolicyMorphing',
        r'EagerSingletonPolicy',
        r'EagerSingletonPolicyCopyWith',
        r'EagerSingletonPolicyMockData',
        r'EagerSingletonPolicyMorphing',
        r'EntityQuery',
        r'Err',
        r'FailureClassifier',
        r'FeatureFlagCache',
        r'FeatureFlagService',
        r'FeatureFlagSource',
        r'FileWalPersistenceDescriptor',
        r'FileWalPersistenceDescriptorCopyWith',
        r'FileWalPersistenceDescriptorFields',
        r'FileWalPersistenceDescriptorLenses',
        r'FileWalPersistenceDescriptorMockData',
        r'FileWalPersistenceDescriptorMorphing',
        r'FileWalRows',
        r'FileWalStoreDataSource',
        r'I18nService',
        r'IdempotencyOwnerService',
        r'InMemoryFlightRecorderArchive',
        r'InMemoryIdempotencyStorage',
        r'InMemoryJournalSegment',
        r'InMemoryJournalStorage',
        r'InMemoryOutboxStorage',
        r'InMemoryPersistenceDescriptor',
        r'InMemoryPersistenceDescriptorCopyWith',
        r'InMemoryPersistenceDescriptorMockData',
        r'InMemoryPersistenceDescriptorMorphing',
        r'InMemoryReactionDeadLetter',
        r'InMemoryTaskStorage',
        r'InMemoryZfaLink',
        r'InMemoryZfaStore',
        r'InlineComputePool',
        r'InterruptedFailure',
        r'InterruptedFailureCopyWith',
        r'InterruptedFailureFields',
        r'InterruptedFailureLenses',
        r'InterruptedFailureMockData',
        r'InterruptedFailureMorphing',
        r'IsolateZfaLink',
        r'JsonlJournalStorage',
        r'KeyValueStore',
        r'LazySingletonPolicy',
        r'LazySingletonPolicyCopyWith',
        r'LazySingletonPolicyMockData',
        r'LazySingletonPolicyMorphing',
        r'NetworkFailure',
        r'NetworkFailureCopyWith',
        r'NetworkFailureFields',
        r'NetworkFailureLenses',
        r'NetworkFailureMockData',
        r'NetworkFailureMorphing',
        r'NetworkFailureReason',
        r'NetworkFirstPolicy',
        r'NetworkFirstPolicyCopyWith',
        r'NetworkFirstPolicyFields',
        r'NetworkFirstPolicyLenses',
        r'NetworkFirstPolicyMockData',
        r'NetworkFirstPolicyMorphing',
        r'NoCachePolicy',
        r'NoCachePolicyCopyWith',
        r'NoCachePolicyMockData',
        r'NoCachePolicyMorphing',
        r'NotFoundFailure',
        r'NotFoundFailureCopyWith',
        r'NotFoundFailureFields',
        r'NotFoundFailureLenses',
        r'NotFoundFailureMockData',
        r'NotFoundFailureMorphing',
        r'Ok',
        r'PatchDraft',
        r'PersistentStoreDataSource',
        r'PersistentStoreRows',
        r'PolicyDeniedFailure',
        r'PolicyDeniedFailureCopyWith',
        r'PolicyDeniedFailureFields',
        r'PolicyDeniedFailureLenses',
        r'PolicyDeniedFailureMockData',
        r'PolicyDeniedFailureMorphing',
        r'PolicyMiddleware',
        r'ProcessIdempotencyOwnerProvider',
        r'RandomIdService',
        r'RateLimitFailure',
        r'RateLimitFailureCopyWith',
        r'RateLimitFailureFields',
        r'RateLimitFailureLenses',
        r'RateLimitFailureMockData',
        r'RateLimitFailureMorphing',
        r'RateLimitMiddleware',
        r'RecoverOnStartupPolicy',
        r'RecoverOnStartupPolicyCopyWith',
        r'RecoverOnStartupPolicyMockData',
        r'RecoverOnStartupPolicyMorphing',
        r'RemovableKeyValueStore',
        r'Result',
        r'RetryMiddleware',
        r'SchedulerService',
        r'SecureCredentialService',
        r'SessionService',
        r'SocketZfaLink',
        r'SqlitePersistenceDescriptor',
        r'SqlitePersistenceDescriptorCopyWith',
        r'SqlitePersistenceDescriptorFields',
        r'SqlitePersistenceDescriptorLenses',
        r'SqlitePersistenceDescriptorMockData',
        r'SqlitePersistenceDescriptorMorphing',
        r'StaleWhileRevalidatePolicy',
        r'StaleWhileRevalidatePolicyCopyWith',
        r'StaleWhileRevalidatePolicyFields',
        r'StaleWhileRevalidatePolicyLenses',
        r'StaleWhileRevalidatePolicyMockData',
        r'StaleWhileRevalidatePolicyMorphing',
        r'StorageFailure',
        r'StorageFailureCopyWith',
        r'StorageFailureFields',
        r'StorageFailureLenses',
        r'StorageFailureMockData',
        r'StorageFailureMorphing',
        r'StreamBackpressurePolicy',
        r'SyncCursorRejectedFailure',
        r'SyncCursorRejectedFailureCopyWith',
        r'SyncCursorRejectedFailureFields',
        r'SyncCursorRejectedFailureLenses',
        r'SyncCursorRejectedFailureMockData',
        r'SyncCursorRejectedFailureMorphing',
        r'TelemetryInstrumentation',
        r'TelemetryMiddleware',
        r'TelemetryRecord',
        r'TelemetryRecordCopyWith',
        r'TelemetryRecordFields',
        r'TelemetryRecordLenses',
        r'TelemetryRecordMockData',
        r'TelemetrySeverity',
        r'TelemetrySignalKind',
        r'TelemetrySinkService',
        r'TelemetryStatus',
        r'TimeoutFailure',
        r'TimeoutFailureCopyWith',
        r'TimeoutFailureFields',
        r'TimeoutFailureLenses',
        r'TimeoutFailureMockData',
        r'TimeoutFailureMorphing',
        r'TokenRefreshMiddleware',
        r'UnauthenticatedFailure',
        r'UnauthenticatedFailureCopyWith',
        r'UnauthenticatedFailureFields',
        r'UnauthenticatedFailureLenses',
        r'UnauthenticatedFailureMockData',
        r'UnauthenticatedFailureMorphing',
        r'UnexpectedFailure',
        r'UnexpectedFailureCopyWith',
        r'UnexpectedFailureFields',
        r'UnexpectedFailureLenses',
        r'UnexpectedFailureMockData',
        r'UnexpectedFailureMorphing',
        r'WalCorruption',
        r'ZfaAppVersionPolicy',
        r'ZfaAppVersionPolicyCopyWith',
        r'ZfaAppVersionPolicyFields',
        r'ZfaAppVersionPolicyLenses',
        r'ZfaAppVersionPolicyMockData',
        r'ZfaBackgroundBackoffPolicy',
        r'ZfaBackgroundCheckpointLedger',
        r'ZfaBackgroundRunOutcome',
        r'ZfaBackgroundSchedule',
        r'ZfaBackgroundScheduleCopyWith',
        r'ZfaBackgroundScheduleFields',
        r'ZfaBackgroundScheduleLenses',
        r'ZfaBackgroundScheduleMockData',
        r'ZfaBackgroundSchedulerPort',
        r'ZfaBackgroundSchedulerSubject',
        r'ZfaBackgroundUseCase',
        r'ZfaBootstrapBuilder',
        r'ZfaCacheDecoder',
        r'ZfaCallbackFailureClassifier',
        r'ZfaCancellation',
        r'ZfaCapabilityDescriptor',
        r'ZfaChainedFailureClassifier',
        r'ZfaCheckpointStatus',
        r'ZfaCircuitState',
        r'ZfaClock',
        r'ZfaCodec',
        r'ZfaCollectionPressure',
        r'ZfaComputePool',
        r'ZfaComputed',
        r'ZfaConflictStrategy',
        r'ZfaConnectivityService',
        r'ZfaConnectivityState',
        r'ZfaContainer',
        r'ZfaContext',
        r'ZfaContextAbortedException',
        r'ZfaController',
        r'ZfaCostLedger',
        r'ZfaDecodedOutboxMutation',
        r'ZfaDefaultController',
        r'ZfaDependency',
        r'ZfaDescriptorPrincipalKey',
        r'ZfaDiBootstrapDescriptor',
        r'ZfaDiBootstrapDescriptorCopyWith',
        r'ZfaDiBootstrapDescriptorFields',
        r'ZfaDiBootstrapDescriptorLenses',
        r'ZfaDiBootstrapDescriptorMockData',
        r'ZfaDocument',
        r'ZfaDrainOutcome',
        r'ZfaDurableTask',
        r'ZfaDurableUseCase',
        r'ZfaEffect',
        r'ZfaFailureClassifier',
        r'ZfaFeatureFlag',
        r'ZfaFeatureFlagCopyWith',
        r'ZfaFeatureFlagFields',
        r'ZfaFeatureFlagLenses',
        r'ZfaFeatureFlagMockData',
        r'ZfaFeatureFlagType',
        r'ZfaFeatureState',
        r'ZfaFlightRecord',
        r'ZfaFlightRecordCopyWith',
        r'ZfaFlightRecordFields',
        r'ZfaFlightRecordKind',
        r'ZfaFlightRecordLenses',
        r'ZfaFlightRecordMockData',
        r'ZfaFlightRecorder',
        r'ZfaFlightRecorderArchive',
        r'ZfaFxRate',
        r'ZfaFxRateCopyWith',
        r'ZfaFxRateFields',
        r'ZfaFxRateLenses',
        r'ZfaFxRateMockData',
        r'ZfaHandler',
        r'ZfaIdempotencyRecord',
        r'ZfaIdempotencyRecordCopyWith',
        r'ZfaIdempotencyRecordLenses',
        r'ZfaIdempotencyStatus',
        r'ZfaIdempotencyStorage',
        r'ZfaIdempotencyStorageProfiles',
        r'ZfaIdempotencyStore',
        r'ZfaIncidentBundle',
        r'ZfaIncidentBundleConnectivity',
        r'ZfaIncidentBundleCopyWith',
        r'ZfaIncidentBundleFields',
        r'ZfaIncidentBundleLenses',
        r'ZfaIncidentBundleMockData',
        r'ZfaIncidentBundleTraceJson',
        r'ZfaIndexPlanKind',
        r'ZfaIntentRegistry',
        r'ZfaJournalSegment',
        r'ZfaJournalStorage',
        r'ZfaJournalStorageDurability',
        r'ZfaJournalStorageProfiles',
        r'ZfaLayerSpec',
        r'ZfaLayerSpecCopyWith',
        r'ZfaLayerSpecFields',
        r'ZfaLayerSpecLenses',
        r'ZfaLayerSpecMockData',
        r'ZfaLeakReport',
        r'ZfaLeakReportCopyWith',
        r'ZfaLeakReportDerived',
        r'ZfaLeakReportFields',
        r'ZfaLeakReportLenses',
        r'ZfaLeakReportMockData',
        r'ZfaLink',
        r'ZfaLinkBase',
        r'ZfaLinkDescriptor',
        r'ZfaMarketContext',
        r'ZfaMarketContextCopyWith',
        r'ZfaMarketContextFields',
        r'ZfaMarketContextLenses',
        r'ZfaMarketContextMockData',
        r'ZfaMediaCacheService',
        r'ZfaMemo',
        r'ZfaMiddleware',
        r'ZfaMisuseError',
        r'ZfaMockSeedBuilder',
        r'ZfaModule',
        r'ZfaMoney',
        r'ZfaMoneyArithmetic',
        r'ZfaMoneyCopyWith',
        r'ZfaMoneyFields',
        r'ZfaMoneyLenses',
        r'ZfaMoneyMockData',
        r'ZfaMoneyRounding',
        r'ZfaNavigationPort',
        r'ZfaNext',
        r'ZfaNode',
        r'ZfaOutboxCodec',
        r'ZfaOutboxDrain',
        r'ZfaOutboxEntry',
        r'ZfaOutboxEntryCopyWith',
        r'ZfaOutboxEntryLenses',
        r'ZfaOutboxStorage',
        r'ZfaOutboxStorageProfiles',
        r'ZfaOwned',
        r'ZfaPatchDecoder',
        r'ZfaPersistenceDescriptor',
        r'ZfaPersistenceDescriptorMockData',
        r'ZfaPersistenceDescriptorWhenE',
        r'ZfaPersistenceDescriptorWireCodecs',
        r'ZfaPhase',
        r'ZfaPhaseRuntime',
        r'ZfaPiiRedactionPolicy',
        r'ZfaPipeline',
        r'ZfaPlatformCallGuard',
        r'ZfaPlatformFailureMapper',
        r'ZfaPlatformPort',
        r'ZfaPlatformPortRegistry',
        r'ZfaPluginContract',
        r'ZfaPluginContractCopyWith',
        r'ZfaPluginContractFields',
        r'ZfaPluginContractLenses',
        r'ZfaPluginContractMockData',
        r'ZfaPool',
        r'ZfaPoolStats',
        r'ZfaPoolStatsCopyWith',
        r'ZfaPoolStatsLenses',
        r'ZfaPresenter',
        r'ZfaPrincipal',
        r'ZfaPrincipalCopyWith',
        r'ZfaPrincipalKind',
        r'ZfaPrincipalLenses',
        r'ZfaProfileScope',
        r'ZfaProfileScoped',
        r'ZfaQuery',
        r'ZfaQueryPlan',
        r'ZfaReaction',
        r'ZfaReactionBus',
        r'ZfaReactionDeadLetter',
        r'ZfaReactionDeadLetterEntry',
        r'ZfaReactionHop',
        r'ZfaReactionIntentCodec',
        r'ZfaReactionRetryPolicy',
        r'ZfaReactionRun',
        r'ZfaReactionRunner',
        r'ZfaRecoveryPolicy',
        r'ZfaRecoveryPolicyMockData',
        r'ZfaRecoveryPolicyWhenE',
        r'ZfaRecoveryPolicyWireCodecs',
        r'ZfaReplayDeclaringIntent',
        r'ZfaReplayPolicy',
        r'ZfaRoute',
        r'ZfaRouteCopyWith',
        r'ZfaRouteFields',
        r'ZfaRouteGuard',
        r'ZfaRouteIngress',
        r'ZfaRouteLenses',
        r'ZfaRouteMockData',
        r'ZfaRouteParams',
        r'ZfaRouteState',
        r'ZfaRouteStateCopyWith',
        r'ZfaRouteStateLenses',
        r'ZfaRuntimeTypeFailureClassifier',
        r'ZfaSchemaMigration',
        r'ZfaSchemaMigrationPlan',
        r'ZfaServiceKey',
        r'ZfaServiceRegistry',
        r'ZfaServiceScope',
        r'ZfaSignal',
        r'ZfaSignalLeakDetector',
        r'ZfaSingletonPolicy',
        r'ZfaSingletonPolicyMockData',
        r'ZfaSingletonPolicyWhenE',
        r'ZfaSingletonPolicyWireCodecs',
        r'ZfaStartupReport',
        r'ZfaStore',
        r'ZfaStoreAdapter',
        r'ZfaStoreBatch',
        r'ZfaStoreCacheMiddleware',
        r'ZfaStoreCommit',
        r'ZfaStoreIndex',
        r'ZfaStoreIndexTuple',
        r'ZfaStoreKeyRef',
        r'ZfaStoreMutation',
        r'ZfaStoreMutationEntry',
        r'ZfaStoreMutationKind',
        r'ZfaStoreOp',
        r'ZfaStreamUseCase',
        r'ZfaSupervisor',
        r'ZfaSyncConflict',
        r'ZfaSyncDrainPolicy',
        r'ZfaSyncOutbox',
        r'ZfaSyncPull',
        r'ZfaSyncTick',
        r'ZfaSyncTransport',
        r'ZfaSyncUseCase',
        r'ZfaSyncWorker',
        r'ZfaSystemClock',
        r'ZfaTask',
        r'ZfaTaskCheckpoint',
        r'ZfaTaskCheckpointCopyWith',
        r'ZfaTaskCheckpointLenses',
        r'ZfaTaskPhase',
        r'ZfaTaskRecord',
        r'ZfaTaskRecordCopyWith',
        r'ZfaTaskRecordLenses',
        r'ZfaTaskRecoveryOutcome',
        r'ZfaTaskRecoveryOutcomeCopyWith',
        r'ZfaTaskRecoveryOutcomeFields',
        r'ZfaTaskRecoveryOutcomeLenses',
        r'ZfaTaskRecoveryOutcomeMockData',
        r'ZfaTaskRegistry',
        r'ZfaTaskResumeOutcome',
        r'ZfaTaskRetryPolicy',
        r'ZfaTaskRunner',
        r'ZfaTaskStatus',
        r'ZfaTaskStorage',
        r'ZfaTaskStorageProfiles',
        r'ZfaTestingContract',
        r'ZfaTestingContractCopyWith',
        r'ZfaTestingContractFields',
        r'ZfaTestingContractLenses',
        r'ZfaTestingContractMockData',
        r'ZfaTokenMint',
        r'ZfaTokenRefresher',
        r'ZfaTransportFailureClassifier',
        r'ZfaTypeRegistry',
        r'ZfaUseCase',
        r'ZfaVirtualClock',
        r'ZfaWalJournal',
        r'ZfaWalReactionDeadLetter',
        r'ZfaWalRecord',
        r'ZfaWalRecordCopyWith',
        r'ZfaWalRecordKey',
        r'ZfaWalRecordLenses',
        r'ZfaWalStatus',
        r'ZfaWatch',
        r'ZfaWidgetBridgeDescriptor',
        r'ZfaWidgetBridgeDescriptorCopyWith',
        r'ZfaWidgetBridgeDescriptorFields',
        r'ZfaWidgetBridgeDescriptorLenses',
        r'ZfaWidgetBridgeDescriptorMockData',
        r'ZuraffaBootstrap',
        r'appFailureFromWireChecked',
        r'asyncSliceFromWire',
        r'compareAppVersions',
        r'intentDigest',
        r'kZfaPluginApiVersion',
        r'tryCompareAppVersions',
        r'tryDecodePluginContract',
        r'zfaAwaitDrain',
        r'zfaBatch',
        r'zfaCanonicalDigest',
        r'zfaCanonicalJson',
        r'zfaCanonicalKeyText',
        r'zfaContextSpanRecord',
        r'zfaDecodeOutboxEntry',
        r'zfaDecodePrincipalKey',
        r'zfaDecodeTaskRecord',
        r'zfaDefaultSensitiveKeyFragments',
        r'zfaDescriptorOutboxCodec',
        r'zfaEncodePrincipalKey',
        r'zfaIncidentBundleFromTraceJson',
        r'zfaIncidentBundleSchemaVersion',
        r'zfaIso4217MinorUnitDigits',
        r'zfaIso4217MinorUnits',
        r'zfaMergeThreeWay',
        r'zfaMetricRecord',
        r'zfaPlatformChannelErrorCode',
        r'zfaPlatformMissingPluginCode',
        r'zfaPlatformNativeErrorCode',
        r'zfaPrincipalKeyDigest',
        r'zfaPrincipalKeyWireDigest',
        r'zfaPrincipalKeyWireValue',
        r'zfaRedactedMarker',
        r'zfaStableFailureName',
        r'zfaSamePrincipalKey',
        r'zfaSpanRecord',
        r'zfaStoreIndex',
        r'zfaSyncIdempotencyKey',
        r'zfaTransportErrorTypeNames',
        r'zfaUntracked',
        // zorphy 5.0.0 emitter additions (#1746/#1747): Field ->
        // ZorphyDescriptorField plus the new WireFixtures/Fields companions.
        'AppFailureWireFixtures',
        'BoundaryViolationFailureWireFixtures',
        'CacheFirstPolicyWireFixtures',
        'CachePolicyWireFixtures',
        'CancelledFailureWireFixtures',
        'CompositeAbortFailureWireFixtures',
        'ConflictFailureWireFixtures',
        'DeferRecoveryPolicyWireFixtures',
        'EagerSingletonPolicyWireFixtures',
        'FileWalPersistenceDescriptorWireFixtures',
        'InMemoryPersistenceDescriptorWireFixtures',
        'InterruptedFailureWireFixtures',
        'LazySingletonPolicyWireFixtures',
        'NetworkFailureWireFixtures',
        'NetworkFirstPolicyWireFixtures',
        'NoCachePolicyWireFixtures',
        'NotFoundFailureWireFixtures',
        'PolicyDeniedFailureWireFixtures',
        'RateLimitFailureWireFixtures',
        'RecoverOnStartupPolicyWireFixtures',
        'SqlitePersistenceDescriptorWireFixtures',
        'StaleWhileRevalidatePolicyWireFixtures',
        'StorageFailureWireFixtures',
        'SyncCursorRejectedFailureWireFixtures',
        'TelemetryRecordWireFixtures',
        'TimeoutFailureWireFixtures',
        'UnauthenticatedFailureWireFixtures',
        'UnexpectedFailureWireFixtures',
        'ZfaAppVersionPolicyWireFixtures',
        'ZfaBackgroundScheduleWireFixtures',
        'ZfaDiBootstrapDescriptorWireFixtures',
        'ZfaFeatureFlagWireFixtures',
        'ZfaFlightRecordWireFixtures',
        'ZfaFxRateWireFixtures',
        'ZfaIncidentBundleWireFixtures',
        'ZfaLayerSpecWireFixtures',
        'ZfaLeakReportWireFixtures',
        'ZfaMarketContextWireFixtures',
        'ZfaMoneyWireFixtures',
        'ZfaPersistenceDescriptorWireFixtures',
        'ZfaPluginContractWireFixtures',
        'ZfaRecoveryPolicyWireFixtures',
        'ZfaRouteWireFixtures',
        'ZfaSingletonPolicyWireFixtures',
        'ZfaTaskRecoveryOutcomeWireFixtures',
        'ZfaTestingContractWireFixtures',
        'ZfaWidgetBridgeDescriptorWireFixtures',
      });

      // The umbrella never re-exports `testing.dart` (issue #294): the
      // relocated harnesses stay out of the production surface.
      expect(
        coreSymbols.intersection(relocatedTestingSymbols),
        isEmpty,
        reason:
            'zuraffa_core.dart must not export test-only harnesses '
            '($relocatedTestingSymbols)',
      );

      // Compile-time verification that link, store, runtime, and durable symbols
      // resolve through the public entrypoints without ambiguity.
      expect(core.InMemoryZfaLink<String>, isNotNull);
      expect(core.SocketZfaLink<String>, isNotNull);
      expect(core.InMemoryZfaStore, isNotNull);
      expect(durable.ZfaTaskRunner, isNotNull);
      expect(runtime.ZfaContext.root, isNotNull);
      expect(runtime.ZfaCostLedger, isNotNull);
    });

    test('lib/io.dart native entrypoint carries the full surface (== umbrella on VM)', () {
      // Issue #684: the platform-bound half (generated bootstrap with real
      // FileWal/Sqlite storage, the file_wal persistence tier, and the link
      // tier whose SocketZfaLink needs dart:io) lives behind the native
      // entrypoint lib/io.dart. On VM the umbrella conditionally resolves
      // io.dart, so the entrypoint must carry exactly the umbrella surface and
      // must include every native/IO symbol.
      final ioSymbols = _resolveExportedPublicSymbols('lib/io.dart');
      final coreSymbols = _resolveExportedPublicSymbols(
        'lib/zuraffa_core.dart',
      );
      expect(
        ioSymbols,
        coreSymbols,
        reason:
            'on VM the umbrella resolves io.dart, so the native entrypoint '
            'must carry exactly the umbrella surface (issue #684)',
      );
      for (final native in [
        'ZuraffaBootstrap',
        'FileWalRows',
        'FileWalStoreDataSource',
        'PersistentStoreRows',
        'PersistentStoreDataSource',
        'WalCorruption',
        'SocketZfaLink',
        'IsolateZfaLink',
        'InMemoryZfaLink',
        'ProcessIdempotencyOwnerProvider',
      ]) {
        expect(
          ioSymbols,
          contains(native),
          reason: '$native must be reachable on the native entrypoint',
        );
      }
    });

    test('umbrella barrel exposes zorphy_annotation.Field for zorphy emitters (#881)', () {
      // #881 reversed the #2618 hide: zorphy 3.11.9's emitted shapes reference
      // `Field` unqualified and the dev.73 hide made them fail to compile
      // ("Type 'Field' not found"). The umbrella must therefore re-export
      // zorphy_annotation WITH Field reachable. The behavioral proof — a
      // consumer importing only the barrel and using unqualified Field — is
      // the compile-time probe in barrel_zorphy_exports_test.dart; this static
      // check pins the export directive so the hide cannot silently return.
      final unit = parseString(
        content: File('lib/zuraffa_core.dart').readAsStringSync(),
      ).unit;

      final zorroExports = unit.directives.whereType<ExportDirective>().where((
        d,
      ) {
        final uri = d.uri.stringValue;
        return uri != null &&
            uri.contains('zorphy_annotation/zorphy_annotation.dart');
      }).toList();

      // At least one zorro export must leave Field un-hidden (Field reachable).
      final fieldExported = zorroExports.any(
        (d) => !d.combinators.any(
          (c) =>
              c is HideCombinator &&
              c.hiddenNames.any((n) => n.name == 'Field'),
        ),
      );

      expect(
        zorroExports.isNotEmpty && fieldExported,
        isTrue,
        reason:
            'lib/zuraffa_core.dart must re-export zorphy_annotation.Field for '
            'zorphy downstream emitters (issue #881, reversing the #2618 '
            'hide): at least one zorro export must leave Field un-hidden. '
            'Behavioral proof: barrel_zorphy_exports_test.dart compiles a '
            'consumer using unqualified Field.',
      );
    });
  });

  group('the surface stays usable (compile-time probes)', () {
    test('Result, Ok, Err and AsyncSlice are exported', () {
      final core.Result<int, core.AppFailure> ok =
          core.Result<int, core.AppFailure>.ok(1);
      final core.Result<int, core.AppFailure> err =
          core.Result<int, core.AppFailure>.err(
            core.AppFailure.notFound(message: 'x'),
          );
      expect(ok, isA<Ok<int, AppFailure>>());
      expect(err, isA<Err<int, AppFailure>>());
      expect(ok.toAsyncSlice(), isA<AsyncSliceReady<int>>());
      expect(err.toAsyncSlice(), isA<AsyncSliceFailed<int>>());
    });

    test('ZFC-010 state surface is exported', () {
      final state = ZfaFeatureState<Product>(
        descriptor: ProductDescriptor.instance,
      );
      expect(state, isA<ZfaFeatureState<Product>>());
      expect(PatchDraft<Product>(), isA<PatchDraft<Product>>());
      expect(AsyncSlice<int>.idle(), isA<AsyncSlice<int>>());
      expect(
        AsyncSlice<int>.ready(data: 1, isRefreshing: false),
        isA<AsyncSliceReady<int>>(),
      );
    });

    test('ZFC-003 context surface is exported', () {
      final context = ZfaContext.root();
      expect(context, isA<ZfaContext>());
      expect(context.cancellation, isA<CancellationToken>());
      expect(context.budget, isA<CostBudget>());
      expect(context.child(), isA<ZfaContext>());
    });

    test('ZFC-015 controller surface is exported', () {
      final controller = ZfaDefaultController<Product, _ProductUseCase>(
        descriptor: ProductDescriptor.instance,
        useCase: const _ProductUseCase(),
        owner: Object(),
      );
      expect(controller, isA<ZfaDefaultController<Product, _ProductUseCase>>());
      expect(controller.featureState, isA<ZfaFeatureState<Product>>());
      expect(controller.status, isA<ZfaSignal<AsyncSlice<Product>>>());
    });

    test('ZFC-021 presentation-tier contract surface is exported', () {
      const presenter = _CountPresenter();
      final state = ZfaFeatureState<Product>(
        descriptor: ProductDescriptor.instance,
      );
      expect(presenter.present(state), 0);
      final ZfaController<ZfaFeatureState<Product>, ZorphyIntentBase, Product>
      controller = ZfaDefaultController<Product, _ProductUseCase>(
        descriptor: ProductDescriptor.instance,
        useCase: const _ProductUseCase(),
        owner: Object(),
      );
      expect(controller.state, isA<ZfaSignal<ZfaFeatureState<Product>>>());
    });

    test('ZFC-007 middleware surface is exported', () {
      final policy = PolicyMiddleware<_TestIntent, int>(decide: (_, _) => null);
      final retry = RetryMiddleware<_TestIntent, int>();
      final telemetry = const TelemetryMiddleware<_TestIntent, int>();
      final dedupe = DedupeMiddleware<_TestIntent, int>();
      expect(policy, isA<ZfaMiddleware<_TestIntent, int>>());
      expect(retry, isA<ZfaMiddleware<_TestIntent, int>>());
      expect(telemetry, isA<ZfaMiddleware<_TestIntent, int>>());
      expect(dedupe, isA<ZfaMiddleware<_TestIntent, int>>());
      expect(intentDigest(const _TestIntent()), isA<String>());
    });

    test('ZFC-004 signals surface is exported', () {
      final owner = Object();
      final signal = ZfaSignal<int>(owner, 1);
      final computed = ZfaComputed<int>(owner, () => signal.value + 1);
      expect(signal, isA<ZfaSignal<int>>());
      expect(computed, isA<ZfaComputed<int>>());
      expect(computed.value, 2);
      final effect = ZfaEffect(owner, () => computed.value);
      expect(effect, isA<ZfaEffect>());
      expect(zfaBatch, isA<void Function(void Function())>());
    });

    test('ZFC-006 use case surface is exported', () {
      final async_ = _TestUseCase();
      final sync = _TestSyncUseCase();
      final stream = _TestStreamUseCase();
      final background = _TestBackgroundUseCase();
      expect(async_, isA<ZfaUseCase<_TestIntent, int>>());
      expect(sync, isA<ZfaSyncUseCase<_TestIntent, int>>());
      expect(stream, isA<ZfaStreamUseCase<_TestIntent, int>>());
      expect(background, isA<ZfaBackgroundUseCase<_TestIntent, int>>());
    });

    test('ZFC-009 cache surface is exported', () {
      final policy = CachePolicy.cacheFirst(ttl: const Duration(seconds: 1));
      final middleware = ZfaStoreCacheMiddleware<CachePolicy, int>(
        policy: policy,
        decode: (raw, mode) => CachePolicy.fromWire(raw, mode: mode),
      );
      expect(policy, isA<CachePolicy>());
      expect(middleware, isA<ZfaMiddleware<CachePolicy, int>>());
      expect(middleware.mode, ZorphyWireMode.tolerant);
      expect(
        middleware.decodeIngress(CachePolicy.noCache().toWire()),
        isA<Ok<CachePolicy, AppFailure>>(),
      );
    });

    test('ZFC-008 store surface is exported', () {
      final registry = ZfaTypeRegistry(<ZorphyEntityDescriptor>[
        ProductDescriptor.instance,
      ]);
      final store = ZfaStore(registry: registry);
      expect(registry, isA<ZfaTypeRegistry>());
      expect(store, isA<ZfaStore>());
      expect(store.registry, same(registry));
      expect(
        store.query<Product>(ProductDescriptor.instance),
        isA<ZfaQuery<Product>>(),
      );
      final document = store.document<Product>(
        ProductDescriptor.instance,
        'p1',
      );
      expect(document, isA<ZfaDocument<Product>>());
      expect(document.signal, isA<ZfaWatch<Product?>>());

      // The ZFC-008 fan-out fix (issue #149): the scoped reads and the three
      // watch signals, plus the batch mutation and its report.
      expect(
        store.readScoped<Product>(ProductDescriptor.instance, 'p1'),
        isNull,
      );
      expect(store.readAllScoped<Product>(ProductDescriptor.instance), isEmpty);
      expect(
        store.watchDocument<Product>(ProductDescriptor.instance, 'p1'),
        isA<ZfaWatch<Product?>>(),
      );
      expect(
        store.watchAll<Product>(ProductDescriptor.instance),
        isA<ZfaWatch<List<Product>>>(),
      );
      expect(
        store.watchQuery<Product>(
          store.query<Product>(ProductDescriptor.instance),
        ),
        isA<ZfaWatch<List<Product>>>(),
      );
      final mutation = store.batch((batch) {
        batch.upsert<Product>(
          ProductDescriptor.instance,
          const Product(id: 'p1', name: 'A', price: 1),
        );
      });
      expect(mutation, isA<ZfaStoreMutation>());
      expect(mutation.applied, 1);
      expect(mutation.touchedKeys, 1);
      expect(mutation.touchedTypes, 1);
      expect(mutation.revision, 1);
      expect(
        store.document<Product>(ProductDescriptor.instance, 'p1').value,
        const Product(id: 'p1', name: 'A', price: 1),
      );

      store.dispose();
      expect(store.readAll<Product>(ProductDescriptor.instance), isEmpty);
    });

    test('ZFC-013 sync outbox surface is exported', () async {
      final storage = InMemoryOutboxStorage();
      final outbox = ZfaSyncOutbox<Product, String>(
        storage: storage,
        codec: _ProductOutboxCodec(),
      );
      expect(outbox, isA<ZfaSyncOutbox<Product, String>>());
      expect(await outbox.isEmpty, isTrue);
      final merged = zfaMergeThreeWay<Product>(
        local: const ProductPatch(<String, Object?>{'name': 'B'}),
        remote: const ProductPatch(<String, Object?>{'price': 9.0}),
      );
      expect(merged, isA<Ok<ZorphyPatch<Product>, AppFailure>>());
    });

    test('ZFC-013 sync worker surface is exported', () async {
      final storage = InMemoryOutboxStorage();
      final outbox = ZfaSyncOutbox<Product, String>(
        storage: storage,
        codec: _ProductOutboxCodec(),
      );
      final worker = ZfaSyncWorker<Product, String>(
        outbox: outbox,
        clock: _FixedClock(DateTime.utc(2026, 1, 1)),
        policy: const ZfaSyncDrainPolicy.interval(
          Duration(seconds: 30),
          retryBackoff: Duration(seconds: 5),
        ),
        transport: _ProductTransport(),
      );
      expect(worker, isA<ZfaSyncWorker<Product, String>>());
      expect(worker.policy.tickDelay, const Duration(seconds: 30));
      await outbox.enqueue(
        'p1',
        const ProductPatch(<String, Object?>{'name': 'A'}),
        requestId: 'r1',
      );
      final outcome = await worker.tick();
      expect(outcome, isA<Ok<ZfaSyncTick<Product, String>, AppFailure>>());
    });

    test('ZFC-013 conflict strategy enum is exported', () {
      expect(ZfaConflictStrategy.values, <ZfaConflictStrategy>[
        ZfaConflictStrategy.localWins,
        ZfaConflictStrategy.remoteWins,
        ZfaConflictStrategy.failOnConflict,
      ]);
    });

    test('ZFC-012 store adapter surface is exported', () {
      final registry = ZfaTypeRegistry(<ZorphyEntityDescriptor>[
        ProductDescriptor.instance,
      ]);
      final store = ZfaStore(registry: registry);
      final inMemory = InMemoryZfaStore<Product>(
        store: store,
        descriptor: ProductDescriptor.instance,
      );
      final injecting = FaultInjectingStoreAdapter<Product>(inMemory);

      expect(inMemory, isA<ZfaStoreAdapter<Product>>());
      expect(injecting, isA<ZfaStoreAdapter<Product>>());
      expect(injecting.delegate, same(inMemory));
      expect(inMemory.store, same(store));
      expect(injecting.descriptor, same(ProductDescriptor.instance));
      expect(ZfaStoreOp.values, hasLength(7));

      injecting.inject(ZfaStoreOp.read, AppFailure.network(message: 'n'));
      expect(injecting.queuedFaults(ZfaStoreOp.read), 1);
    });

    test('ZFC-011 link surface is exported', () async {
      ZorphyPatch<Product> decode(Map<String, Object?> wire) =>
          ProductPatch(Map<String, Object?>.from(wire));
      final loopback = InMemoryZfaLink<Product>(decode);
      expect(loopback, isA<ZfaLink<Product>>());
      // IsolateZfaLink and SocketZfaLink are exported (type literals resolve).
      expect(IsolateZfaLink<Product>, isNotNull);
      expect(SocketZfaLink<Product>, isNotNull);

      final received = Completer<void>();
      loopback.patches.listen((_) => received.complete());
      await loopback.send(const ProductPatch(<String, Object?>{'name': 'x'}));
      await received.future;
      await loopback.close();
    });

    test('ZFC-016 proof surface is exported', () async {
      final clock = ZfaVirtualClock(1);
      expect(clock.now, clock.epoch);
      expect(clock.advance(const Duration(seconds: 1)), isNot(clock.epoch));

      final detector = ZfaSignalLeakDetector()..watch(Object());
      final leakReport = await detector.verify(() async {});
      expect(leakReport.watchedCount, 1);
      expect(detector.watchedCount, 1);

      final harness = ZfaProofHarness(mutants: const <ZfaSeededMutant>[]).run();
      expect(harness.mutants, isEmpty);
      expect(harness.certified, isFalse);

      final suiteReport = ZfaProofSuite(
        flows: <ZfaProofFlow>[const ZfaWireBoundaryProof().flow()],
      ).certifyAll();
      expect(suiteReport.flows, <String>['wire-boundary']);
      expect(suiteReport.certified, isTrue);

      const gate = ZfaWorldDifferentialGate();
      final diff = gate.run(const <ZfaDifferentialBehavior>[]);
      expect(diff.verdict, ZfaDiffVerdict.pass);
      expect(diff.provesBehaviors, isFalse);

      final fuzz = ZfaBoundaryFuzzRunner<Product>(
        descriptor: ProductDescriptor.instance,
        corpus: <Map<String, Object?>>[
          <String, Object?>{'id': 'p1', 'name': 'Widget', 'price': 1.0},
        ],
      ).run();
      expect(fuzz.passed, isTrue);
      expect(fuzz.rows, isNotEmpty);

      expect(ZfaMutantVariant.values, hasLength(2));
      expect(ZfaDiffClass.values, hasLength(3));
    });

    test('ZFC-019 plugin contract surface is exported and version-pinned', () {
      const contract = ZfaPluginContract();
      expect(contract, isA<ZfaPluginContract>());
      expect(kZfaPluginApiVersion, 1);
      expect(contract.toWire()['pluginApiVersion'], 1);
    });

    test('#74 ZfaRoute architectural decorator is exported (L1 owns it)', () {
      // Layer 1 owns architectural decorators; @ZfaRoute is the only one that
      // ships now, with the RoutePlugin emitter that consumes it (L2-005).
      const route = ZfaRoute(path: '/products');
      expect(route, isA<ZfaRoute>());
      expect(route.path, '/products');
      // The L0 data decorators stay in zorphy_annotation; L1 ships no @ZfaEntity.
      expect(ZfaRoute, isNotNull);
    });

    test('#189 v8 route runtime surface is exported', () {
      // The three types RoutePlugin names in every generated route definition:
      // the boundary value a guard receives, the guard behaviour, and the base
      // the generated <View>RouteParams extends.
      final state = ZfaRouteState.fromTrusted(
        location: '/products/42?page=2',
        path: '/products/:id',
        matchedLocation: '/products/42',
        pathParameters: const <String, String>{'id': '42'},
        queryParameters: const <String, String>{'page': '2'},
      );
      expect(state, isA<ZfaRouteState>());
      expect(state.pathParameters['id'], '42');
      expect(state.queryParameters['page'], '2');
      expect(state.windowId, 'main');
      expect(state.ingress, ZfaRouteIngress.navigation);
      expect(ZfaRouteGuard, isNotNull);
      expect(ZfaRouteParams, isNotNull);
    });

    test(
      'ZFC-020 Layer 3 self-host descriptor + service vocabulary is exported',
      () {
        final spec = ZfaLayerSpec.fromTrusted(
          publicExports: <String>['ZfaLayerSpec'],
          persistence: ZfaPersistenceDescriptor.inMemory(),
          capabilities: <ZfaCapabilityDescriptor>[
            ZfaCapabilityDescriptor.clock,
          ],
          links: ZfaLinkDescriptor.inProcess,
          diContract: ZfaDiBootstrapDescriptor.fromTrusted(
            entrypoint: 'bootstrap',
            singletonPolicy: ZfaSingletonPolicy.eager(),
            recoveryPolicy: ZfaRecoveryPolicy.recoverOnStartup(),
          ),
          testingContract: ZfaTestingContract.fromTrusted(
            injectFakes: true,
            deterministicClock: true,
          ),
          flutterBridge: ZfaWidgetBridgeDescriptor.fromTrusted(
            mountPoint: 'app',
            hotReload: true,
          ),
        );
        expect(spec, isA<ZfaLayerSpec>());
        expect(spec.persistence, isA<InMemoryPersistenceDescriptor>());
        expect(spec.capabilities, <ZfaCapabilityDescriptor>[
          ZfaCapabilityDescriptor.clock,
        ]);
        expect(spec.links, ZfaLinkDescriptor.inProcess);
        // ZfaPersistenceDescriptor is a sealed Zorphy union (#76 row 6), not an
        // enum: the three targets are its leaves, not `.values`.
        expect(
          <ZfaPersistenceDescriptor>[
            const ZfaPersistenceDescriptor.inMemory(),
            ZfaPersistenceDescriptor.sqlite(),
            ZfaPersistenceDescriptor.fileWal(directoryPath: '/w'),
          ].map((d) => d.runtimeType).toSet(),
          hasLength(3),
        );
        expect(ZfaCapabilityDescriptor.values, hasLength(8));
        expect(ZfaLinkDescriptor.values, hasLength(3));
        expect(ClockService, isNotNull);
        expect(RandomIdService, isNotNull);
        expect(CryptoHashService, isNotNull);
        expect(I18nService, isNotNull);
        expect(SessionService, isNotNull);
        expect(IdempotencyOwnerService, isNotNull);
        expect(SchedulerService, isNotNull);
        expect(KeyValueStore, isNotNull);
        // ZFC-020 telemetry sink: the typed event port, its record value and
        // the severity vocabulary, distinct from TelemetryMiddleware.
        expect(TelemetrySinkService, isNotNull);
        expect(TelemetryRecord, isNotNull);
        expect(TelemetrySeverity.values, hasLength(4));
        expect(TelemetryStatus.values, hasLength(3));
        expect(TelemetrySignalKind.values, hasLength(3));
        expect(TelemetryInstrumentation, isNotNull);
        // zuraffa_core#346: the auth, DI and navigation contracts.
        expect(SecureCredentialService, isNotNull);
        expect(ZfaPrincipal, isNotNull);
        expect(ZfaServiceRegistry, isNotNull);
        expect(ZfaServiceScope, isNotNull);
        expect(ZfaTokenRefresher, isNotNull);
        expect(TokenRefreshMiddleware, isNotNull);
        expect(ZfaCancellation, isNotNull);
        const misuse = ZfaMisuseError('m', fixHint: 'f');
        expect(misuse, isA<Exception>());
        expect(misuse.fixHint, 'f');
      },
    );

    test('ZFC-024 background scheduler surface is exported', () async {
      final scheduler = InMemoryBackgroundScheduler();
      final schedule = ZfaBackgroundSchedule(
        id: 'nightly-sync',
        taskName: 'SyncOutbox',
        interval: const Duration(hours: 8),
        requiresNetwork: true,
        backoffPolicy: ZfaBackgroundBackoffPolicy.exponential,
      );
      final scheduled = await scheduler.schedulePeriodic(
        schedule,
        ZfaContext.root(),
      );
      expect(scheduled, isA<Ok<void, AppFailure>>());
      final listed = await scheduler.listScheduled(ZfaContext.root());
      expect(listed.valueOrNull, <ZfaBackgroundSchedule>[schedule]);
      expect(
        ZfaBackgroundRunOutcome.checkpointedForForeground.preservesCheckpoint,
        isTrue,
      );
      expect(
        ZfaBackgroundRunOutcome.checkpointedForForeground.consumesRetryBudget,
        isFalse,
      );
      expect(
        ZfaBackgroundRunOutcome.requiresUserAuth.consumesRetryBudget,
        isFalse,
      );
      expect(ZfaBackgroundBackoffPolicy.values, hasLength(3));
      expect(ZfaBackgroundRunOutcome.values, hasLength(4));
      expect(ZfaBackgroundSchedulerPort, isNotNull);
      expect(ZfaBackgroundCheckpointLedger, isNotNull);
      expect(ZfaBackgroundSchedulerSubject, isNotNull);
    });

    test('ZFC-014 WAL journal + supervisor surface is exported', () async {
      final journal = durable.ZfaWalJournal(durable.InMemoryJournalStorage());
      final supervisor = durable.ZfaSupervisor(journal: journal);
      expect(journal, isA<durable.ZfaWalJournal>());
      expect(supervisor, isA<durable.ZfaSupervisor>());
      expect(supervisor.journal, same(journal));

      supervisor.registerUseCase<_TestIntent, Object?>(
        intentName: 'TestIntent',
        decodeIntent: (_) => const _TestIntent(),
        useCase: _TestUseCase(),
      );
      final dispatched = await supervisor.dispatch(
        'TestIntent',
        const <String, Object?>{},
        runtime.ZfaContext.root(),
      );
      expect(dispatched, isA<runtime.Ok<Object?, runtime.AppFailure>>());
      final pending = await journal.readUncommitted();
      expect(pending, isEmpty);
    });
  });
}

final class _TestIntent
    with ZorphyPolymorphicDoubles, ZorphyIntentDoubles
    implements ZfaReplayDeclaringIntent {
  const _TestIntent();

  @override
  bool get replaySafe => true;
}

/// The kernel's transport port implemented outside the kernel: nothing in
/// `lib/` ships one, which is the point of the seam.
final class _ProductTransport implements ZfaSyncTransport<Product, String> {
  @override
  Future<Result<ZfaSyncPull<Product, String>, AppFailure>> remotePatches({
    String? cursor,
  }) async => Result<ZfaSyncPull<Product, String>, AppFailure>.ok(
    ZfaSyncPull<Product, String>(patches: <String, ZorphyPatch<Product>>{}),
  );

  @override
  Future<Result<void, AppFailure>> push(
    Map<String, ZorphyPatch<Product>> patches, {
    required String idempotencyKey,
  }) async => Result<void, AppFailure>.ok(null);
}

final class _ProductOutboxCodec
    implements core.ZfaOutboxCodec<Product, String> {
  @override
  Map<String, Object?> encodeKey(String key) => <String, Object?>{'id': key};

  @override
  Map<String, Object?> encodePatch(ZorphyPatch<Product> patch) =>
      patch.toWire();

  @override
  ZorphyBoundaryResult<String> decodeKey(Map<String, Object?> wire) {
    final id = wire['id'];
    return id is String
        ? BoundaryOk<String>(id)
        : BoundaryErr<String>(
            targetType: 'String',
            violations: <FieldViolation>[
              FieldViolation(path: '/id', expected: 'String', actual: '$id'),
            ],
          );
  }

  @override
  ZorphyBoundaryResult<ZorphyPatch<Product>> decodePatch(
    Map<String, Object?> wire,
  ) => BoundaryOk<ZorphyPatch<Product>>(
    ProductPatch(Map<String, Object?>.from(wire)),
  );
}

final class _ProductUseCase extends core.ZfaUseCase<_TestIntent, Product> {
  const _ProductUseCase();

  @override
  Future<Product> execute(_TestIntent intent, core.ZfaContext ctx) async =>
      const Product(id: 'p1', name: 'Widget', price: 9.99);
}

final class _CountPresenter
    implements ZfaPresenter<ZfaFeatureState<Product>, int> {
  const _CountPresenter();

  @override
  int present(ZfaFeatureState<Product> state) => state.length;
}

final class _TestUseCase extends ZfaUseCase<_TestIntent, int> {
  _TestUseCase();

  @override
  Future<int> execute(_TestIntent intent, core.ZfaContext ctx) async => 0;
}

final class _TestSyncUseCase extends core.ZfaSyncUseCase<_TestIntent, int> {
  _TestSyncUseCase();

  @override
  int execute(_TestIntent intent, core.ZfaContext ctx) => 0;
}

final class _TestStreamUseCase extends core.ZfaStreamUseCase<_TestIntent, int> {
  _TestStreamUseCase();

  @override
  Stream<int> execute(_TestIntent intent, core.ZfaContext ctx) =>
      Stream<int>.empty();
}

final class _TestBackgroundUseCase
    extends core.ZfaBackgroundUseCase<_TestIntent, int> {
  _TestBackgroundUseCase();

  @override
  Future<int> execute(_TestIntent intent, core.ZfaContext ctx) async => 0;
}

/// A `ClockService` pinned to one instant, so the worker probe below reads time
/// through the exported contract instead of the wall clock.
final class _FixedClock implements ClockService {
  const _FixedClock(this._now);

  final DateTime _now;

  @override
  DateTime now() => _now;

  @override
  Future<void> sleep(Duration duration) async {}
}
