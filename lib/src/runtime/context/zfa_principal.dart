import 'package:zorphy_annotation/zorphy_annotation.dart';

part 'zfa_principal.zorphy.dart';

/// What kind of actor a [ZfaPrincipal] identifies (zuraffa_core#346).
///
/// [anonymous] is the no-one default a context starts with, [authenticated] a
/// signed-in end user, and [service] a machine identity (a worker, a daemon)
/// acting on its own behalf.
enum ZfaPrincipalKind { anonymous, authenticated, service }

/// Who a [ZfaContext] acts for (zuraffa_core#346).
///
/// The identity travels with the context, so a use case, a store write and a
/// policy gate all see the same actor without threading it through every call.
/// [scopes] is the granted permission vocabulary the host checks; [id] is the
/// host's stable identifier for the actor, empty for an anonymous one.
///
/// It is a Zorphy value archetype (AGENTS.md rules 7 and 10): equality,
/// `copyWith`, lenses and the wire codec are generated from the fields below,
/// never hand-written.
@ZorphyValue()
@immutable
class $ZfaPrincipal {
  /// The actor's stable identifier; empty for an anonymous principal.
  final String id;

  /// What kind of actor this is.
  final ZfaPrincipalKind kind;

  /// The permission scopes granted to the actor.
  final List<String> scopes;

  const $ZfaPrincipal({
    this.id = '',
    this.kind = ZfaPrincipalKind.anonymous,
    this.scopes = const <String>[],
  });
}
