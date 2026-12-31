import 'dart:async';

import 'zfa_reaction.dart';
import '../failure/app_failure.dart';
import '../failure/result.dart';

/// One [ZfaReactionBus.run] held while the bus is paused.
///
/// The caller received [future] at call time, so the run's outcome is delivered
/// through [_completer] when the bus flushes it ([flush]) or discards it
/// ([discard]).
final class ZfaReactionBufferEntry {
  ZfaReactionBufferEntry(this._dispatch);

  final Future<Result<ZfaReactionRun, AppFailure>> Function() _dispatch;
  final Completer<Result<ZfaReactionRun, AppFailure>> _completer =
      Completer<Result<ZfaReactionRun, AppFailure>>();

  Future<Result<ZfaReactionRun, AppFailure>> get future => _completer.future;

  /// Dispatches the held run and delivers its result (or error) to the caller.
  Future<void> flush() async {
    try {
      _completer.complete(await _dispatch());
    } on Object catch (error, stackTrace) {
      _completer.completeError(error, stackTrace);
    }
  }

  /// Drops the held run, completing its caller with a typed policy failure.
  ///
  /// [code] and [message] distinguish why it was dropped: the default is an
  /// explicit teardown ([clearBuffer]), while an overflow discard passes its
  /// own code so a flood is not reported as a teardown.
  void discard({
    String code = 'reaction.bufferCleared',
    String message = 'Buffered reaction discarded before dispatch',
  }) {
    _completer.complete(
      Result<ZfaReactionRun, AppFailure>.err(
        AppFailure.policyDenied(message: message, code: code),
      ),
    );
  }
}
