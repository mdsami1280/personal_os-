import 'dart:convert';

import 'package:core_contracts/core_contracts.dart';
import 'package:core_kernel/core_kernel.dart';
import 'package:sqflite_common/sqlite_api.dart' show ConflictAlgorithm;

import '../database.dart';

class ContactsDao implements ContactsService {
  ContactsDao(this._db, {Clock clock = const SystemClock()}) : _clock = clock;
  final Db _db;
  final Clock _clock;

  @override
  Future<Contact?> get(String id) async {
    final rows = await _db.raw.query('contacts', where: 'id = ?', whereArgs: [id], limit: 1);
    return rows.isEmpty ? null : _row(rows.first);
  }

  @override
  Future<List<Contact>> search(String query, {int limit = 10}) async {
    final q = '%${query.trim()}%';
    final rows = await _db.raw.rawQuery(
      'SELECT * FROM contacts WHERE display_name LIKE ? COLLATE NOCASE '
      'OR phones LIKE ? OR emails LIKE ? '
      'ORDER BY display_name COLLATE NOCASE ASC LIMIT ?',
      [q, q, q, limit],
    );
    return rows.map(_row).toList();
  }

  @override
  Future<ActionResult<Contact>> upsert(Contact c) async {
    final now = _clock.now();
    final id = c.id.isEmpty ? Ulid.now() : c.id;
    final row = {
      'id': id,
      'display_name': c.displayName,
      'phones': jsonEncode(c.phones),
      'emails': jsonEncode(c.emails),
      'relation': c.relation.name,
      'preferred_channel': c.preferredChannel?.name,
      'notes': c.notes,
      'updated_at': now.millisecondsSinceEpoch,
    };
    await _db.raw.insert('contacts', row, conflictAlgorithm: ConflictAlgorithm.replace);
    return Success(Contact(
      id: id,
      displayName: c.displayName,
      phones: c.phones,
      emails: c.emails,
      relation: c.relation,
      preferredChannel: c.preferredChannel,
      notes: c.notes,
      updatedAt: now,
    ));
  }

  @override
  Future<ActionResult<int>> importFromDevice() async {
    // Concrete implementation lives in platform_android via a MethodChannel;
    // this DAO is not responsible for it. The service locator wires a
    // ContactsImportBridge that calls into the platform and then calls
    // [upsert] for each row.
    return Failure_(const Failure(FailureKind.precondition,
        'Device contacts import is handled by the platform bridge.'));
  }

  Contact _row(Map<String, Object?> r) => Contact(
        id: r['id']! as String,
        displayName: r['display_name']! as String,
        phones: r['phones'] == null ? const [] : (jsonDecode(r['phones']! as String) as List).cast<String>(),
        emails: r['emails'] == null ? const [] : (jsonDecode(r['emails']! as String) as List).cast<String>(),
        relation: r['relation'] == null
            ? Relation.other
            : Relation.values.firstWhere((rel) => rel.name == r['relation']),
        preferredChannel: r['preferred_channel'] == null
            ? null
            : Channel.values.firstWhere((c) => c.name == r['preferred_channel']),
        notes: r['notes'] as String?,
        updatedAt: DateTime.fromMillisecondsSinceEpoch(r['updated_at']! as int),
      );
}
