import 'dart:async';
import 'dart:convert';

import 'package:core_contracts/core_contracts.dart';
import 'package:core_kernel/core_kernel.dart';
import 'package:rxdart/rxdart.dart';

import '../database.dart';

class AuditDao implements AuditService {
  AuditDao(this._db);
  final Db _db;
  final BehaviorSubject<int> _bump = BehaviorSubject<int>.seeded(0);

  @override
  Future<void> write(AuditEntry entry) async {
    await _db.raw.insert('audit_log', {
      'id': entry.id.isEmpty ? Ulid.now() : entry.id,
      'at': entry.at.millisecondsSinceEpoch,
      'actor': entry.actor,
      'kind': entry.kind.name,
      'subject': entry.subject,
      'ref_id': entry.refId,
      'outcome': entry.outcome?.name,
      'detail': jsonEncode(entry.detail),
    });
    _bump.add(_bump.value + 1);
  }

  @override
  Stream<List<AuditEntry>> watchRecent({int limit = 200}) {
    return _bump.stream.asyncMap((_) => _query(limit: limit));
  }

  Future<List<AuditEntry>> _query({int limit = 200, String? refId, DateTime? from, DateTime? to}) async {
    final where = <String>[];
    final args = <Object?>[];
    if (refId != null) {
      where.add('ref_id = ?');
      args.add(refId);
    }
    if (from != null) {
      where.add('at >= ?');
      args.add(from.millisecondsSinceEpoch);
    }
    if (to != null) {
      where.add('at < ?');
      args.add(to.millisecondsSinceEpoch);
    }
    final whereSql = where.isEmpty ? '' : 'WHERE ${where.join(' AND ')}';
    final rows = await _db.raw.rawQuery('SELECT * FROM audit_log $whereSql ORDER BY at DESC LIMIT ?', [...args, limit]);
    return rows.map(_toEntry).toList();
  }

  @override
  Future<List<AuditEntry>> forRef(String refId) => _query(refId: refId, limit: 500);

  @override
  Future<List<AuditEntry>> forRange(DateTime from, DateTime to) => _query(from: from, to: to, limit: 5000);

  AuditEntry _toEntry(Map<String, Object?> row) => AuditEntry(
        id: row['id']! as String,
        at: DateTime.fromMillisecondsSinceEpoch(row['at']! as int),
        actor: row['actor']! as String,
        kind: AuditKind.values.firstWhere((k) => k.name == row['kind']),
        subject: row['subject'] as String?,
        refId: row['ref_id'] as String?,
        outcome: row['outcome'] == null
            ? null
            : AuditOutcome.values.firstWhere((o) => o.name == row['outcome']),
        detail: (jsonDecode(row['detail']! as String) as Map).cast<String, Object?>(),
      );

  Future<void> dispose() async {
    await _bump.close();
  }
}
