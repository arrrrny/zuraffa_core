// Regression for #2754: the zuraffa_core umbrella must not leak VM-only
// (dart:io / dart:ffi / package:sqlite3) libraries through an UNCONDITIONAL
// export. The platform split (io.dart conditional on dart.library.js_interop)
// keeps the VM-only half off the web umbrella; a stray unconditional export of
// a VM-only library would pull dart:io/ffi into a web build. The provider
// stays reachable on VM transitively via io.dart; it must not be re-exported
// unconditionally by the umbrella.
import 'dart:io';

import 'package:test/test.dart';

/// Libraries that are VM-only (cannot be in a web/dart2js build).
final _vmOnlyMarkers = <String>[
  "import 'dart:io'",
  "import 'dart:ffi'",
  'package:sqlite3/',
];

bool _importsVmOnly(String libPath) {
  final file = File('lib/$libPath');
  if (!file.existsSync()) {
    return false; // dangling: not a real leak we flag here
  }
  return _vmOnlyMarkers.any(file.readAsStringSync().contains);
}

void main() {
  test('umbrella lib/zuraffa_core.dart does not unconditionally export a VM-only library (#2754)', () {
    final barrel = File('lib/zuraffa_core.dart').readAsStringSync();
    final failures = <String>[];

    // Match unconditional export directives: export '<path>';  (no `if (...)`).
    final unconditional = RegExp(r"^export\s+'([^']+)';\s*$", multiLine: true);
    for (final match in unconditional.allMatches(barrel)) {
      final target = match.group(1)!;
      if (target.startsWith('package:')) continue; // external, not our lib
      if (_importsVmOnly(target)) {
        failures.add(target);
      }
    }

    expect(
      failures,
      isEmpty,
      reason:
          'The umbrella exports these VM-only libraries unconditionally, '
          'which leaks dart:io/ffi/sqlite3 into web builds: $failures. '
          'Export them only through the conditional io.dart entrypoint '
          '(export \'io.dart\' if (dart.library.js_interop) \'runtime.dart\').',
    );
  });

  test(
    'the VM-only provider stays reachable on VM via io.dart (not dropped)',
    () {
      // On VM the umbrella exports io.dart, which re-exports the provider; the
      // provider must not vanish from the VM public surface.
      final io = File('lib/io.dart').readAsStringSync();
      expect(io, contains('process_idempotency_owner_provider.dart'));
    },
  );
}
