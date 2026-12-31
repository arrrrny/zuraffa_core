import 'package:zorphy_annotation/zorphy_annotation.dart';

import 'zfa_index.dart';
import 'zfa_watch.dart';

/// The slice of [ZfaStore]'s surface that [ZfaQuery] and [ZfaDocument] need,
/// extracted as a leaf so neither consumer imports `zfa_store.dart` and the
/// two direct import cycles (issue #708) are broken. [ZfaStore] implements
/// this interface and passes itself where a consumer asks for it. Kept out of
/// the barrels so it stays internal: the public constructors accept it, and a
/// `ZfaStore` is a [ZfaStoreAccess], so existing call sites are unchanged.
abstract interface class ZfaStoreAccess {
  /// A monotonically increasing change counter, bumped by every mutation.
  int get revision;

  /// The entities [plan] selects, without subscribing anything.
  Iterable<T> candidatesOf<T extends ZorphyEntityBase<Object?>>(
    ZfaQueryPlan<T> plan,
  );

  /// Subscribes the current reactive node to [descriptor]'s type revision.
  void subscribeType<T extends ZorphyEntityBase<Object?>>(
    ZorphyEntityDescriptor<T> descriptor,
  );

  /// The entities [plan] selects, subscribing the current node to the scopes
  /// a mutation of which can change that set.
  List<T> watchPlan<T extends ZorphyEntityBase<Object?>>(ZfaQueryPlan<T> plan);

  /// A cancellable watch over a value derived from this store.
  ZfaWatch<R> watchValue<R>(R Function() read, R Function() tracked);

  /// The entities [plan] selects, subscribing as [watchPlan] does.
  Iterable<T> watchCandidates<T extends ZorphyEntityBase<Object?>>(
    ZfaQueryPlan<T> plan,
  );

  /// Reads the entity stored under [key], subscribing the reading node to that
  /// key's revision only.
  T? readScoped<T extends ZorphyEntityBase<Object?>>(
    ZorphyEntityDescriptor<T> descriptor,
    Object key,
  );

  /// A cancellable watch over the single entity stored under [key].
  ZfaWatch<T?> watchDocument<T extends ZorphyEntityBase<Object?>>(
    ZorphyEntityDescriptor<T> descriptor,
    Object key,
  );

  /// Inserts or replaces [entity], keyed by its principal key.
  void upsert<T extends ZorphyEntityBase<Object?>>(
    ZorphyEntityDescriptor<T> descriptor,
    T entity,
  );

  /// Applies [patch] to the entity stored under [key].
  T? patch<T extends ZorphyEntityBase<Object?>>(
    ZorphyEntityDescriptor<T> descriptor,
    Object key,
    ZorphyPatch<T> patch,
  );

  /// Removes the entity stored under [key].
  bool delete<T extends ZorphyEntityBase<Object?>>(
    ZorphyEntityDescriptor<T> descriptor,
    Object key,
  );
}
