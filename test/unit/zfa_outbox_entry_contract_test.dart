import 'package:zuraffa_core/zuraffa_core.dart';

import '../support/zorphy_wire_contract.dart';

/// The generated `ZfaOutboxEntry` contract: wire round-trip, per-field boundary
/// violations, structural equality and `hashCode`.
///
/// Unset `nullableWireKeys`: every field of this record is required, so an
/// omitted key is a boundary violation rather than a `null` decode.
void main() {
  ZfaOutboxEntry sample() => ZfaOutboxEntry.fromTrusted(
    entryId: 'entry-1',
    entityType: 'User',
    entityKeyWire: <String, Object?>{'id': 'user-1'},
    requestId: 'request-1',
    patchWire: <String, Object?>{'name': 'Ada'},
    createdAtMillis: 1700000000000,
  );

  expectZorphyWireContract<ZfaOutboxEntry>(
    debugName: 'ZfaOutboxEntry',
    sample: sample(),
    clone: ZfaOutboxEntry.fromTrusted(
      entryId: 'entry-1',
      entityType: 'User',
      entityKeyWire: <String, Object?>{'id': 'user-1'},
      requestId: 'request-1',
      patchWire: <String, Object?>{'name': 'Ada'},
      createdAtMillis: 1700000000000,
    ),
    toWire: (value) => value.toWire(),
    fromWire: ZfaOutboxEntry.fromWire,
    fieldMutations: <String, ZfaOutboxEntry>{
      'entryId': ZfaOutboxEntry.fromTrusted(
        entryId: 'entry-2',
        entityType: 'User',
        entityKeyWire: <String, Object?>{'id': 'user-1'},
        requestId: 'request-1',
        patchWire: <String, Object?>{'name': 'Ada'},
        createdAtMillis: 1700000000000,
      ),
      'entityType': ZfaOutboxEntry.fromTrusted(
        entryId: 'entry-1',
        entityType: 'Account',
        entityKeyWire: <String, Object?>{'id': 'user-1'},
        requestId: 'request-1',
        patchWire: <String, Object?>{'name': 'Ada'},
        createdAtMillis: 1700000000000,
      ),
      'entityKeyWire': ZfaOutboxEntry.fromTrusted(
        entryId: 'entry-1',
        entityType: 'User',
        entityKeyWire: <String, Object?>{'id': 'user-2'},
        requestId: 'request-1',
        patchWire: <String, Object?>{'name': 'Ada'},
        createdAtMillis: 1700000000000,
      ),
      'requestId': ZfaOutboxEntry.fromTrusted(
        entryId: 'entry-1',
        entityType: 'User',
        entityKeyWire: <String, Object?>{'id': 'user-1'},
        requestId: 'request-2',
        patchWire: <String, Object?>{'name': 'Ada'},
        createdAtMillis: 1700000000000,
      ),
      'patchWire': ZfaOutboxEntry.fromTrusted(
        entryId: 'entry-1',
        entityType: 'User',
        entityKeyWire: <String, Object?>{'id': 'user-1'},
        requestId: 'request-1',
        patchWire: <String, Object?>{'name': 'Grace'},
        createdAtMillis: 1700000000000,
      ),
      'createdAtMillis': ZfaOutboxEntry.fromTrusted(
        entryId: 'entry-1',
        entityType: 'User',
        entityKeyWire: <String, Object?>{'id': 'user-1'},
        requestId: 'request-1',
        patchWire: <String, Object?>{'name': 'Ada'},
        createdAtMillis: 1700000000001,
      ),
    },
  );
}
