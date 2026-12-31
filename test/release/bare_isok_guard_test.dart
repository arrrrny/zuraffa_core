import 'dart:io';
import 'dart:math' as math;

import 'package:test/test.dart';

/// Issue #719 audit guard.
///
/// A bare `expect(<result>.isOk, isTrue)` that is not immediately followed by
/// an unwrapped value assertion masks the payload: it passes when the result is
/// merely `Ok`, even when the returned value is wrong (a value-returning
/// mutation survives). This test fails when the number of such standalone
/// assertions in a test file exceeds the allowlisted count.
///
/// A site counts as *standalone* when no line in the 15 lines after it unwraps
/// the same result (`<expr>.valueOrNull` / `.errorOrNull` / `.fold`). The
/// allowlist holds pre-existing files with the number of standalone sites they
/// carried when this guard landed (dated 2026-12-30, tracking issue #719); any
/// increase — a new standalone site, or a re-introduced one — fails until the
/// allowlist is deliberately updated (a new entry needs a dated reason).
const _allowlist = <String, int>{
  // Pre-existing standalone sites, counted 2026-12-30 when this guard landed
  // (tracking issue #719). Each count is the exact number the guard measured;
  // any increase fails until the entry is deliberately updated with a dated
  // reason. The three #719 target files are intentionally absent:
  // zfa_sync_worker_test.dart is at 0 after the upgrade and the other two were
  // already at 0.
  'test/failure/app_failure_contract_supplement_test.dart': 2,
  'test/persistence/persistent_store_adapter_test.dart': 3,
  'test/persistence/persistent_store_adapter/store_internals_test.dart': 2,
  'test/persistence/persistence_gap_test.dart': 2,
  'test/unit/zfa_money_test.dart': 1,
  'test/unit/layer/zfa_layer_spec_wire_matrix_test.dart': 5,
  'test/unit/cache/cache_policy_wire_matrix_test.dart': 1,
  'test/unit/store/zfa_store_batch_test.dart': 1,
  'test/unit/store/zfa_principal_key_round_trip_test.dart': 1,
  'test/unit/cost_ledger_test.dart': 1,
  'test/unit/plugin/zfa_plugin_contract_test.dart': 1,
  'test/unit/pipeline/zfa_reaction_bus_test.dart': 6,
  'test/unit/pipeline/zfa_resilience_middlewares_test.dart': 2,
  'test/unit/durable/durable_archetype_surface_test.dart': 5,
  'test/unit/durable/zfa_module_test.dart': 1,
  'test/unit/durable/zfa_media_cache_service_test.dart': 2,
  'test/unit/runtime/zfa_route_test.dart': 1,
  'test/unit/runtime/zfa_route_runtime_test.dart': 3,
  'test/unit/state/async_slice_wire_test.dart': 1,
  'test/unit/config/app_version_gate_service_test.dart': 2,
  'test/unit/config/feature_flag_service_test.dart': 1,
  'test/unit/zfa_principal_test.dart': 1,
  'test/unit/service/zfa_services_test.dart': 4,
  'test/durable/idempotency/zfa_idempotency_store_test.dart': 2,
  'test/durable/task/zfa_durable_task_test.dart': 2,
  'test/durable/task/zfa_task_lease_test.dart': 1,
  'test/durable/task/zfa_child_task_test.dart': 1,
  'test/testing/telemetry_sink_providers_test.dart': 1,
  'test/testing/config_providers_test.dart': 1,
  'test/di/di_bootstrap_coverage_test.dart': 1,
  'test/di/di_bootstrap_coverage_deep_test.dart': 1,
};

final _bare = RegExp(r'expect\(\s*([^;]*?)\s*\.isOk\s*,\s*isTrue\s*\)');

bool _hasUnwrap(List<String> lines, int index, String expr) {
  for (var j = index + 1; j < math.min(index + 16, lines.length); j++) {
    final line = lines[j];
    if (line.contains('$expr.valueOrNull') ||
        line.contains('$expr.errorOrNull') ||
        line.contains('$expr.fold')) {
      return true;
    }
  }
  return false;
}

int _standaloneIn(String source) {
  final lines = source.split('\n');
  var n = 0;
  for (var i = 0; i < lines.length; i++) {
    final m = _bare.firstMatch(lines[i]);
    if (m == null) continue;
    final expr = m.group(1)!.trim();
    if (!_hasUnwrap(lines, i, expr)) n++;
  }
  return n;
}

void main() {
  test(
    'bare .isOk audit guard (issue #719): no un-allowlisted standalone '
    'expect(<result>.isOk, isTrue) without a companion payload assertion',
    () {
      final root = Directory.current.path;
      final testDir = Directory('$root/test');
      if (!testDir.existsSync()) {
        fail(
          'guard: cannot find test/ under $root — run from the package root',
        );
      }
      final problems = <String>[];
      for (final entity in testDir.listSync(recursive: true)) {
        if (entity is! File) continue;
        if (!entity.path.endsWith('_test.dart')) continue;
        if (entity.path == '$root/test/release/bare_isok_guard_test.dart') {
          continue;
        }
        final n = _standaloneIn(entity.readAsStringSync());
        if (n == 0) continue;
        final rel = entity.path.substring(root.length + 1);
        final allowed = _allowlist[rel] ?? 0;
        if (n > allowed) {
          problems.add('$rel: $n standalone (allowed $allowed)');
        }
      }
      if (problems.isNotEmpty) {
        fail(
          'upgrade these to payload-verifying assertions or deliberately '
          'allowlist them with a dated reason:\n  ${problems.join('\n  ')}',
        );
      }
    },
  );
}
