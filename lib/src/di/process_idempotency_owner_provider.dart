import 'dart:io';

import '../runtime/service/zfa_services.dart';

/// This process's durable-lease identity — `<host>-<pid>-<bootId>`.
///
/// A durable lease is renewed only when its record carries this id, so it
/// must be stable for the process's whole life and distinct across
/// processes; pass [ownerId] to override it in tests.
///
/// The boot id is resolved by ONE ladder (procfs, the macOS boot session
/// UUID, then a single per-isolate fallback) shared with every other
/// consumer of this capability in the same isolate, so two derivations
/// cannot disagree on a host without procfs. [resolveBootId] is that
/// ladder with its platform inputs injectable, so a test exercises every
/// branch on any host; [readBootIdFile] and [runProcess] are the reader
/// seams for the same reason.
///
/// VM-only: reads `dart:io` ([Platform], [pid], [File], [Process]), so a
/// web build cannot compile this provider. That is consistent with the DI
/// tier it lives in — the generated bootstrap imports `dart:io` and
/// `package:sqlite3` — and with the umbrella, whose own provider is
/// VM-only (zuraffa_core#827).
final class ProcessIdempotencyOwnerProvider implements IdempotencyOwnerService {
  ProcessIdempotencyOwnerProvider([String? ownerId])
    : ownerId = ownerId ?? '${Platform.localHostname}-$pid-$_cachedBootId';

  @override
  final String ownerId;

  /// The boot identity, resolved at most once per isolate.
  ///
  /// The kernel boot id cannot change while the process lives, so a lazy
  /// static final caches it: the first instantiation pays the (on macOS a
  /// blocking `sysctl`) read, and every later one is a field read. Static
  /// state is per-isolate, so two isolates of one process resolve
  /// independently.
  static final String _cachedBootId = _bootId();

  /// The ONE per-isolate identity for a host whose kernel boot id is
  /// unreadable.
  ///
  /// Wall-clock derived, so it is a single static final: static state is
  /// per-isolate, so two resolutions in one isolate must agree, or a lease
  /// taken under the first is never recognized under the second. Two
  /// isolates of one process may derive different fallbacks; a durable
  /// lease is scoped to the isolate that takes it.
  static final String _fallbackBootId = DateTime.now().microsecondsSinceEpoch
      .toRadixString(16);

  static const String _procBootIdPath = '/proc/sys/kernel/random/boot_id';

  static String _bootId() => resolveBootId(
    isLinux: Platform.isLinux || Platform.isAndroid,
    isMacOS: Platform.isMacOS,
    procBootId: readBootIdFile(_procBootIdPath),
    sysctl: runProcess,
  );

  /// The ONE boot-identity ladder: procfs, the macOS boot-session UUID,
  /// then the one per-isolate [_fallbackBootId].
  ///
  /// [procBootId] and [sysctl] are the platform inputs, injectable so a
  /// test drives every branch (including the macOS `sysctl` probe and its
  /// failure) on any host; production passes the real readers through
  /// [_bootId].
  static String resolveBootId({
    required bool isLinux,
    required bool isMacOS,
    String? procBootId,
    String? Function(String executable, List<String> arguments)? sysctl,
  }) {
    if (isLinux && procBootId != null && procBootId.isNotEmpty) {
      return procBootId;
    }
    if (isMacOS) {
      final macOSBootId = _macOsBootId(sysctl);
      if (macOSBootId != null) {
        return macOSBootId;
      }
    }
    return _fallbackBootId;
  }

  static String? _macOsBootId(
    String? Function(String executable, List<String> arguments)? sysctl,
  ) {
    try {
      final raw = (sysctl ?? runProcess)('sysctl', <String>[
        '-n',
        'kern.bootsessionuuid',
      ]);
      final id = raw?.trim() ?? '';
      return id.isEmpty ? null : id;
    } on ProcessException {
      return null;
    }
  }

  /// Runs [executable] with [arguments] and returns its stdout on exit 0,
  /// or null on a non-zero exit. Exposed with [resolveBootId] as the
  /// process seam so a test drives both exit branches on any host.
  static String? runProcess(String executable, List<String> arguments) {
    final result = Process.runSync(executable, arguments);
    return result.exitCode == 0 ? result.stdout as String : null;
  }

  /// Reads [path] as a boot id: its trimmed contents, or null when the path
  /// is missing, empty, or unreadable. Exposed with [resolveBootId] so a
  /// test drives every branch of the procfs read on any host; [read] is an
  /// injectable read seam so the `FileSystemException` branch is covered
  /// deterministically on any host (a missing path takes the existsSync
  /// branch instead).
  static String? readBootIdFile(String path, {String Function()? read}) {
    final file = File(path);
    if (!file.existsSync()) return null;
    try {
      final id = (read ?? () => file.readAsStringSync()).call().trim();
      return id.isEmpty ? null : id;
    } on FileSystemException {
      return null;
    }
  }
}
