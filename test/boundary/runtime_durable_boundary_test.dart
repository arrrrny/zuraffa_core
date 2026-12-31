import 'dart:io';

import 'package:analyzer/dart/analysis/utilities.dart';
import 'package:analyzer/dart/ast/ast.dart';
import 'package:test/test.dart';

List<File> _dartFilesIn(Directory dir) {
  if (!dir.existsSync()) return const <File>[];
  return dir
      .listSync(recursive: true)
      .whereType<File>()
      .where((file) => file.path.endsWith('.dart'))
      .toList(growable: false)
    ..sort((a, b) => a.path.compareTo(b.path));
}

List<String> _directiveUris(File file) {
  final unit = parseString(content: file.readAsStringSync()).unit;
  final uris = <String>[];
  for (final directive in unit.directives) {
    if (directive is! UriBasedDirective) continue;
    final value = directive.uri.stringValue;
    if (value != null) uris.add(value);
    // A conditional export/import (`export 'a' if (c) 'b';`) carries the
    // alternative URI on its configuration; the umbrella swaps io.dart for
    // runtime.dart on web, so the boundary check must see the alternative.
    if (directive is ExportDirective) {
      for (final config in directive.configurations) {
        final alt = config.uri.stringValue;
        if (alt != null && alt != value) uris.add(alt);
      }
    } else if (directive is ImportDirective) {
      for (final config in directive.configurations) {
        final alt = config.uri.stringValue;
        if (alt != null && alt != value) uris.add(alt);
      }
    }
    if (directive is NamespaceDirective) {
      for (final configuration in directive.configurations) {
        final value = configuration.uri.stringValue;
        if (value != null) uris.add(value);
      }
    }
  }
  return uris;
}

Set<String> _shownSymbols(File barrelFile) {
  final unit = parseString(content: barrelFile.readAsStringSync()).unit;
  final symbols = <String>{};
  for (final directive in unit.directives.whereType<ExportDirective>()) {
    for (final combinator
        in directive.combinators.whereType<ShowCombinator>()) {
      symbols.addAll(combinator.shownNames.map((name) => name.name));
    }
  }
  return symbols;
}

void main() {
  group('ZFC-024 runtime vs durable architectural boundary', () {
    test('lib/src/runtime and lib/runtime.dart never import or export durable modules', () {
      final runtimeFiles = <File>[
        File('lib/runtime.dart'),
        ..._dartFilesIn(Directory('lib/src/runtime')),
      ];

      final bannedPatterns = <RegExp>[
        RegExp(r'^package:zuraffa_core/durable\.dart$'),
        RegExp(r'(^|/)durable(/|$)'),
        RegExp(r'(^|/)(wal|sync|idempotency|task|supervisor)(/|$)'),
      ];

      final violations = <String>[];
      for (final file in runtimeFiles) {
        for (final uri in _directiveUris(file)) {
          if (bannedPatterns.any((pattern) => pattern.hasMatch(uri))) {
            violations.add('${file.path} -> "$uri"');
          }
        }
      }

      expect(violations, isEmpty);
    });

    test('lib/src/durable never imports the umbrella barrel', () {
      final durableFiles = _dartFilesIn(Directory('lib/src/durable'));
      final violations = <String>[];
      for (final file in durableFiles) {
        for (final uri in _directiveUris(file)) {
          // The #81 effect-domain split made relative runtime imports legal:
          // the durable domain MAY depend on the runtime domain (one-way —
          // the release-side durable_runtime_boundary_test.dart enforces the
          // illegal runtime -> durable direction).
          if (uri == 'package:zuraffa_core/zuraffa_core.dart') {
            violations.add('${file.path} imports umbrella barrel "$uri"');
          }
        }
      }
      expect(violations, isEmpty);
    });

    test('runtime and durable barrels export disjoint file trees', () {
      final runtimeExports = _directiveUris(File('lib/runtime.dart'));
      expect(runtimeExports, isNotEmpty);
      expect(
        runtimeExports.every((uri) => uri.startsWith('src/runtime/')),
        isTrue,
      );

      final durableExports = _directiveUris(File('lib/durable.dart'));
      expect(durableExports, isNotEmpty);
      expect(
        durableExports.every((uri) => uri.startsWith('src/durable/')),
        isTrue,
      );

      final runtimeSymbols = _shownSymbols(File('lib/runtime.dart'));
      final durableSymbols = _shownSymbols(File('lib/durable.dart'));

      expect(
        runtimeSymbols.intersection(<String>{
          'ZfaTaskRunner',
          'ZfaDurableUseCase',
          'ZfaIdempotencyStore',
          'ZfaWalJournal',
          'ZfaSyncOutbox',
          'ZfaSupervisor',
        }),
        isEmpty,
      );

      expect(
        durableSymbols,
        containsAll(<String>{
          'ZfaTask',
          'ZfaTaskPhase',
          'ZfaTaskRunner',
          'ZfaTaskRegistry',
          'ZfaTaskStorage',
          'ZfaMemo',
          'ZfaDurableUseCase',
        }),
      );

      // Issue #684: the umbrella is the web-safe entrypoint. On VM it exports
      // io.dart (which re-exports runtime.dart plus the platform-bound tier);
      // on web it exports runtime.dart directly. The runtime tree is reachable
      // through the umbrella in both configurations, so assert the export graph
      // rather than a single direct runtime.dart directive.
      final umbrellaUris = _directiveUris(File('lib/zuraffa_core.dart'));
      expect(umbrellaUris, contains('durable.dart'));
      expect(
        umbrellaUris.contains('runtime.dart') ||
            umbrellaUris.contains('io.dart'),
        isTrue,
        reason:
            'the umbrella must expose the runtime tree directly or via the '
            'platform entrypoint (issue #684)',
      );
      if (umbrellaUris.contains('io.dart')) {
        expect(
          _directiveUris(File('lib/io.dart')),
          contains('runtime.dart'),
          reason:
              'issue #684: the VM entrypoint io.dart must re-export the '
              'runtime tree',
        );
      }
    });

    test('no legacy split directories linger and lib stays pure Dart', () {
      const legacyDirs = <String>[
        'lib/src/context',
        'lib/src/failure',
        'lib/src/usecase',
        'lib/src/spec',
        'lib/src/wal',
        'lib/src/sync',
        'lib/src/supervisor',
      ];
      expect(legacyDirs.where((path) => Directory(path).existsSync()), isEmpty);

      // Execution kernel and durable state machines must remain 100%
      // platform-neutral (no dart:io). The #81 split made the link tier part
      // of runtime, and SocketZfaLink in lib/src/runtime/link/ is the sole
      // existing transport adapter permitted to use dart:io (the release-side
      // dart_io_boundary_test.dart enforces that carve-out fail-closed).
      final platformNeutralFiles = <File>[
        File('lib/runtime.dart'),
        File('lib/durable.dart'),
        ..._dartFilesIn(Directory('lib/src/runtime')),
        ..._dartFilesIn(Directory('lib/src/durable')),
      ].where((file) => !file.path.startsWith('lib/src/runtime/link/'));
      final ioViolations = <String>[];
      for (final file in platformNeutralFiles) {
        for (final uri in _directiveUris(file)) {
          if (uri == 'dart:io' || uri.startsWith('dart:io/')) {
            ioViolations.add('${file.path} -> "$uri"');
          }
        }
      }
      expect(
        ioViolations,
        isEmpty,
        reason: 'runtime and durable libraries must not import dart:io',
      );

      // Recorded architecture decision (zuraffa_core#600, adopted per
      // zuraffa_codegen#1970): the core DI/durable tier opens REAL sqlite storage —
      // the regenerated bootstrap wires SqliteDurableStorage under
      // lib/src/infrastructure/durable/ and the facade under lib/src/di/ — so
      // package:sqlite3/ is admitted in that boundary and nowhere else. The
      // pure-Dart rule still applies to every non-durable file: sqlite3 stays
      // banned outside the durable-storage boundary, and sqflite/hive_ce/flutter
      // stay banned everywhere.
      const durableStorageBoundary = <String>[
        'lib/src/di/',
        'lib/src/infrastructure/durable/',
      ];

      bool inDurableStorageBoundary(String path) =>
          durableStorageBoundary.any((dir) => path.startsWith(dir));

      // Drivers banned in every file, including the durable-storage boundary.
      const bannedDrivers = <String>[
        'package:sqflite/',
        'package:hive_ce/',
        'package:flutter/',
      ];

      // sqlite3 is the one DB driver admitted, and only inside the durable-storage
      // boundary (see the decision above) — never in non-durable code.
      const sqlite3OnlyInDurableBoundary = 'package:sqlite3/';

      final driverViolations = <String>[];
      for (final file in _dartFilesIn(Directory('lib'))) {
        final allowed = inDurableStorageBoundary(file.path);
        for (final uri in _directiveUris(file)) {
          if (bannedDrivers.any(uri.startsWith)) {
            driverViolations.add('${file.path} -> "$uri"');
          } else if (uri.startsWith(sqlite3OnlyInDurableBoundary) && !allowed) {
            driverViolations.add(
              '${file.path} -> "$uri" (sqlite3 outside the durable-storage boundary)',
            );
          }
        }
      }
      expect(
        driverViolations,
        isEmpty,
        reason:
            'zuraffa_core must remain pure Dart without DB/Flutter SDK drivers; '
            'package:sqlite3/ is admitted only in the durable-storage boundary '
            '(lib/src/di/, lib/src/infrastructure/durable/) per the #600 decision',
      );
    });
  });
}
