import 'package:core_contracts/core_contracts.dart';
import 'package:core_kernel/core_kernel.dart';
import 'package:rxdart/rxdart.dart';

import '../database.dart';

class ConsentsDao implements ConsentService {
  ConsentsDao(this._db, {Clock clock = const SystemClock()}) : _clock = clock;
  final Db _db;
  final Clock _clock;
  final BehaviorSubject<int> _bump = BehaviorSubject<int>.seeded(0);

  @override
  Future<ConsentRecord?> currentGrant(String purpose, {String? scope}) async {
    final rows = await _db.raw.rawQuery(
      'SELECT * FROM consents WHERE purpose = ? AND (scope IS ?) '
      'AND granted = 1 '
      'AND (expires_at IS NULL OR expires_at > ?) '
      'ORDER BY granted_at DESC LIMIT 1',
      [purpose, scope, _clock.nowMs()],
    );
    if (rows.isEmpty) return null;
    return _toRecord(rows.first);
  }

  @override
  Future<bool> isGranted(String purpose, {String? scope}) async {
    final r = await currentGrant(purpose, scope: scope);
    return r != null;
  }

  @override
  Future<ActionResult<ConsentRecord>> grant({
    required String purpose,
    String? scope,
    Duration? ttl,
    String? detail,
  }) async {
    final now = _clock.now();
    final rec = ConsentRecord(
      id: Ulid.now(),
      purpose: purpose,
      scope: scope,
      granted: true,
      grantedAt: now,
      expiresAt: ttl == null ? null : now.add(ttl),
      detail: detail,
    );
    await _db.raw.insert('consents', {
      'id': rec.id,
      'purpose': rec.purpose,
      'scope': rec.scope,
      'granted': 1,
      'granted_at': rec.grantedAt.millisecondsSinceEpoch,
      'expires_at': rec.expiresAt?.millisecondsSinceEpoch,
      'detail': rec.detail,
    });
    _bump.add(_bump.value + 1);
    return Success(rec);
  }

  @override
  Future<ActionResult<void>> revoke(String purpose, {String? scope}) async {
    await _db.raw.rawUpdate(
      'UPDATE consents SET granted = 0 WHERE purpose = ? AND (scope IS ?)',
      [purpose, scope],
    );
    _bump.add(_bump.value + 1);
    return const Success(null);
  }

  @override
  Stream<List<ConsentRecord>> watchAll() => _bump.stream.asyncMap((_) async {
        final rows = await _db.raw.rawQuery('SELECT * FROM consents ORDER BY granted_at DESC');
        return rows.map(_toRecord).toList();
      });

  ConsentRecord _toRecord(Map<String, Object?> row) => ConsentRecord(
        id: row['id']! as String,
        purpose: row['purpose']! as String,
        scope: row['scope'] as String?,
        granted: (row['granted']! as int) == 1,
        grantedAt: DateTime.fromMillisecondsSinceEpoch(row['granted_at']! as int),
        expiresAt: row['expires_at'] == null
            ? null
            : DateTime.fromMillisecondsSinceEpoch(row['expires_at']! as int),
        detail: row['detail'] as String?,
      );

  Future<void> dispose() async {
    await _bump.close();
  }
}
