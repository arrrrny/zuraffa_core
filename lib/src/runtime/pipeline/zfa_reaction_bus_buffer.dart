part of 'zfa_reaction_bus.dart';

/// Buffered-run draining for [ZfaReactionBus].
///
/// A part of the bus's own library: the drain reads the private buffer
/// state while the public class keeps only its documented surface.
extension _ZfaReactionBusBuffer on ZfaReactionBus {
  Future<void> _drain() async {
    try {
      // Re-checked per item: a pause() (or a clearBuffer() that empties the
      // queue) stops the drain between dispatches, never mid-run. A closed bus
      // ignores the pause: a handler pausing mid-teardown must not strand the
      // callers still buffered behind it.
      while (_buffer.isNotEmpty && (!_paused || _closed)) {
        await _buffer.removeFirst().flush();
      }
    } finally {
      // A closed bus is never reported drained with callers still buffered:
      // discard them (each completes with `reaction.bufferCleared`) instead of
      // completing [_drainDone] under them.
      if (_closed && _buffer.isNotEmpty) clearBuffer();
      _draining = false;
      _drainDone?.complete();
      _drainDone = null;
    }
  }
}
