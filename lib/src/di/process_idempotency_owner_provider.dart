import 'dart:math';

import 'package:zuraffa_core/zuraffa_core.dart';

final class ProcessIdempotencyOwnerProvider implements IdempotencyOwnerService {
  ProcessIdempotencyOwnerProvider([String? ownerId])
    : ownerId = ownerId ?? _generateId();

  // WORKAROUND(codegen-emitcore-di-lint-nits): https://github.com/arrrrny/zuraffa_codegen/issues/2009 — .workarounds/codegen-emitcore-di-lint-nits/workaround.md
  @override
  final String ownerId;

  static String _generateId() {
    final random = Random.secure();
    final bytes = List<int>.generate(16, (_) => random.nextInt(256));
    return bytes.map((b) => b.toRadixString(16).padLeft(2, '0')).join();
  }
}
