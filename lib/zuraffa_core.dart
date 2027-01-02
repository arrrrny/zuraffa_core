/// zuraffa_core — the hand-written runtime kernel of the Zuraffa v8 framework.
///
/// Umbrella barrel: re-exports the ZFC-024 split — `runtime.dart` (stateless
/// execution kernel) and `durable.dart` (crash-recovery engine). The public
/// surface is an allowlist pinned by `test/release/public_surface_test.dart`.
///
/// Platform split (issue #684): the umbrella is the web-safe entrypoint. The
/// platform-bound half — the generated DI bootstrap (real FileWal/Sqlite
/// storage via `dart:io` + `package:sqlite3`), the file_wal persistence tier
/// and the link tier (`SocketZfaLink` needs `dart:io`) — lives on the `io.dart`
/// entrypoint, which is the umbrella's default (VM) export; on JS-interop
/// (web) targets the umbrella swaps to the platform-free `runtime.dart`
/// instead, so the web build carries no `dart:io`/`dart:ffi`.
library;

export 'durable.dart';
// Full native entrypoint by default (VM); on JS-interop (web) targets the
// platform-free runtime barrel is exported instead, so no dart:io/ffi leaks
// into the web build.
export 'io.dart' if (dart.library.js_interop) 'runtime.dart';
// The framework DI (zuraffa_core#562): the container is platform-free and
// stays on the web-safe umbrella. The owner-id provider is VM-only (it reads
// dart:io), so it is exported only on VM via the conditional io.dart entrypoint
// below — never re-exported unconditionally by the umbrella, or it would leak
// dart:io into web builds (issue #2754). The generated composition-root
// bootstrap is platform-bound and lives on io.dart.
export 'src/di/zfa_container.dart';

// The zorphy facade bridge types (zuraffa_core#564): the zuraffa_flutter
// facade imports only this barrel and uses these annotation-package types in
// its public API, so the barrel re-exports the curated zorphy_annotation
// surface. The DI half of #564 landed with #562 (commit 702f3ab).
// Issue #881: re-export zorphy_annotation's surface unqualified — zorphy
// 3.11.9's emitted shapes referenced `Field` unqualified, and the #2618 hide
// made them fail to compile ("Type 'Field' not found"). Since zorphy 5.0.0
// (#1746/#1747) the bare `Field` class no longer exists — the descriptor
// annotation is `ZorphyDescriptorField` — so the #2618 collision with
// code_builder.Field is gone for good: this barrel stays unhidden and io.dart
// drops its `hide Field` as well. Consumers import the annotation types
// through this barrel, as zorphy's emitter output does.
export 'package:zorphy_annotation/zorphy_annotation.dart';
