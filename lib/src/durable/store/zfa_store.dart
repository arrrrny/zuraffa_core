/// A reactive, normalized entity store (ZFC-008).
///
/// The store holds entities of many types, each keyed by its principal key and
/// bucketed by [ZorphyEntityDescriptor.typeName] — *normalized*, so an entity
/// is stored exactly once and every reference resolves through its key. All
/// reflection-free: the store never inspects a runtime type, it resolves keys,
/// diffs, patches and wire codecs purely through the registered
/// [ZorphyEntityDescriptor] (AGENTS.md rule 1 — zero `dart:mirrors`).
///
/// ## Reactivity — three scopes, one graph
///
/// Every mutation bumps an owner-keyed [ZfaSignal] revision, at three scopes:
///
///  * the **store-wide** counter ([revision]), read by [read] / [readAll] and
///    exposed for cache keys and assertions;
///  * a **per-type** revision, read by [readAllScoped] / [watchAll] /
///    [watchQuery] — a change of one entity type no longer recomputes a reader
///    of another type;
///  * a **per-key** revision, read by [readScoped] / [watchDocument] — a patch
///    of one `Offer` no longer recomputes the detail screen bound to a
///    different `Offer` (ZFC-008 fan-out fix).
///
/// [read] and [readAll] keep the store-wide subscription on purpose: a reader
/// that does not opt into a narrower scope must not silently change behaviour
/// (this is an opt-in refinement). Opting in is [readScoped], [readAllScoped],
/// [watchDocument], [watchAll] and [watchQuery] — or [batch], which applies N
/// mutations and notifies each touched key once.
///
/// The store is the single owner of its reactive island: pass [owner] to keep
/// the store and every document/query derived from it on one GC root, or let it
/// mint a private one. [dispose] releases that island; a profile minted by
/// [forProfile] owns an island of its own, released by [closeProfile].
///
/// The implementation is spread across parts of this library (revisions,
/// indexes, watches, lifecycle, the staged batch, and the store class).
library;

import 'dart:async';

import 'package:zorphy_annotation/zorphy_annotation.dart';

import '../../runtime/context/zfa_clock.dart';
import '../../runtime/failure/app_failure.dart';
import '../../runtime/failure/result.dart';
import '../../runtime/service/telemetry_instrumentation.dart';
import '../../runtime/signals/zfa_signals.dart';
import '../profile/zfa_profile_scope.dart';
import 'zfa_document.dart';
import 'zfa_index.dart';
import 'zfa_principal_key.dart';
import 'zfa_query.dart';
import 'zfa_store_access.dart';
import 'zfa_type_registry.dart';
import 'zfa_watch.dart';
export 'zfa_watch.dart';

part 'zfa_store_revisions.dart';
part 'zfa_store_indexes.dart';
part 'zfa_store_watches.dart';
part 'zfa_store_lifecycle.dart';
part 'zfa_store_batch.dart';
part 'zfa_store_mutation.dart';

part 'zfa_store/zfa_store_class.dart';
