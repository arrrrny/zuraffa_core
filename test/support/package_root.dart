import 'dart:io';
import 'dart:isolate';

/// Resolves the zuraffa_core package root as a path, independent of the
/// process working directory.
///
/// Test code must not anchor on `Directory.current`: a runner invoked from a
/// parent workspace root or an IDE would otherwise fail to locate the repo
/// (issue #721). The primary source is this package's own URI, resolved by the
/// test runner from `.dart_tool/package_config.json`; when that is unavailable
/// it falls back to walking up from the current directory to the nearest
/// `pubspec.yaml`.
///
/// Throws a [StateError] when neither source yields a directory holding a
/// `pubspec.yaml`.
String packageRoot() {
  final packageUri = Isolate.resolvePackageUriSync(
    Uri.parse('package:zuraffa_core/'),
  );
  if (packageUri != null) {
    // `package:zuraffa_core/` resolves to <root>/lib/; the package root is its
    // parent, verified rather than assumed.
    final root = Directory(packageUri.toFilePath()).parent;
    if (File('${root.path}/pubspec.yaml').existsSync()) return root.path;
  }
  // Fallback: walk up from the current directory to the nearest pubspec.yaml.
  var dir = Directory.current;
  while (true) {
    if (File('${dir.path}/pubspec.yaml').existsSync()) return dir.path;
    if (dir.parent.path == dir.path) {
      throw StateError(
        'package root not found (no pubspec.yaml) from ${Directory.current.path}',
      );
    }
    dir = dir.parent;
  }
}
