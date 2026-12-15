import 'package:zorphy_annotation/zorphy_annotation.dart';
import 'package:zuraffa_core/runtime.dart';

part 'load_price_intent.zorphy.dart';

/// A generated `@ZorphyIntent` — the input to LoadPriceUseCase.
///
/// It implements [ZfaReplayDeclaringIntent] so the kernel can read its replay
/// contract nominally (zuraffa_core#154): the `implements` clause is carried
/// onto the generated leaf by the emitter (arrrrny/zorphy#864).
@ZorphyIntent(replaySafe: true)
abstract class $LoadPriceIntent implements ZfaReplayDeclaringIntent {
  String get sku;
}
