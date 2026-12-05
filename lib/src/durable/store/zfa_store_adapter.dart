import 'package:zorphy_annotation/zorphy_annotation.dart';

import '../../runtime/failure/app_failure.dart';
import '../../runtime/failure/result.dart';

/// The single-entity operations a [ZfaStoreAdapter] can fail (ZFC-012).
///
/// [FaultInjectingStoreAdapter] queues faults per operation, so a fault armed
/// for [read] never leaks into [upsert] — a test can make exactly the call it
/// means to break fail.
enum ZfaStoreOp {
  /// A single-entity read.
  read,

  /// A whole-type read.
  readAll,

  /// A wire decode through the schema-migration seam.
  decode,

  /// An insert / replace.
  upsert,

  /// A patch application.
  patch,

  /// A delete.
  delete,
}

/// The reflection-free `<Entity>MockData.single` seam (ZFC-012).
///
/// zorphy generates `<Entity>MockData` as a static namespace
/// (`single({int seed})`, `list({int count})`, `samplePatch()`). A tear-off of
/// `single` is passed here so the adapter can seed a store without ever naming
/// the generated class — the same explicit seam [ZfaTypeRegistry] uses, valid
/// under AOT where `dart:mirrors` does not exist (AGENTS.md rule 1).
typedef ZfaMockSeedBuilder<T> = T Function({int seed});

/// A typed, failure-carrying adapter over one entity type of a [ZfaStore]
/// (ZFC-012).
///
/// Every operation answers a [Result], never a raw exception: a missing entity
/// is an [Err] carrying [AppFailure.notFound], a malformed seed is an [Err]
/// carrying [AppFailure.storage]. A backing store that does not throw (the
/// in-memory one) still answers through this contract, so a consumer written
/// against the adapter — and a fault-injecting wrapper around it — is the same
/// code whether the entity lives in memory, on disk or behind a wire.
abstract interface class ZfaStoreAdapter<T extends ZorphyEntityBase> {
  /// The descriptor every operation resolves keys, patches and codecs through.
  ZorphyEntityDescriptor<T> get descriptor;

  /// Reads the entity stored under [key]: [Ok] carrying the entity, or [Ok]
  /// carrying `null` when nothing is stored under it.
  Future<Result<T?, AppFailure>> read(Object key);

  /// Reads every entity of [descriptor]'s type.
  Future<Result<List<T>, AppFailure>> readAll();

  /// Decodes a persisted wire [raw] map into a [T] through [descriptor]'s
  /// schema-migration seam, upcasting a behind-version payload before
  /// `fromWire` (issue #44).
  ///
  /// A malformed payload answers an [Err] carrying an [AppFailure]; a raw
  /// exception never crosses the adapter boundary.
  Future<Result<T, AppFailure>> decode(Map<String, Object?> raw);

  /// Inserts or replaces [entity], keyed by its principal key.
  Future<Result<T, AppFailure>> upsert(T entity);

  /// Applies [patch] to the entity stored under [key].
  ///
  /// An absent [key] is an [Err] carrying an [NotFoundFailure] with code
  /// `store.missing`.
  Future<Result<T, AppFailure>> patch(Object key, ZorphyPatch<T> patch);

  /// Removes the entity stored under [key], reporting whether one was present.
  Future<Result<bool, AppFailure>> delete(Object key);
}
