import 'package:core_contracts/core_contracts.dart';
import 'package:core_kernel/core_kernel.dart';
import 'package:rxdart/rxdart.dart';
import 'package:sqflite_common/sqlite_api.dart' show ConflictAlgorithm;

import '../database.dart';

class NotificationsDao implements NotificationsService {
  NotificationsDao(this._db, {Clock clock = const SystemClock()}) : _clock = clock;
  final Db _db;
  final Clock _clock;
  final BehaviorSubject<int> _bump = BehaviorSubject<int>.seeded(0);

  @override
  Stream<List<IncomingNotification>> watchRecent({int limit = 100}) =>
      _bump.stream.asyncMap((_) async {
        final rows = await _db.raw
            .query('notifications', orderBy: 'posted_at DESC', limit: limit);
        return rows.map(_row).toList();
      });

  @override
  Future<ActionResult<IncomingNotification>> record(IncomingNotification n) async {
    final id = n.id.isEmpty ? Ulid.now() : n.id;
    try {
      await _db.raw.insert(
        'notifications',
        {
          'id': id,
          'package': n.package,
          'title': n.title,
          'content': n.content,
          'posted_at': n.postedAt.millisecondsSinceEpoch,
          'category': n.category.name,
          'category_conf': n.categoryConfidence,
          'handled_by': n.handledBy,
          'raw_hash': n.rawHash,
        },
        conflictAlgorithm: ConflictAlgorithm.ignore,
      );
    } catch (e) {
      return Failure_(Failure(FailureKind.storage, 'Could not record notification.', cause: e));
    }
    _bump.add(_bump.value + 1);
    return Success(IncomingNotification(
      id: id,
      package: n.package,
      title: n.title,
      content: n.content,
      postedAt: n.postedAt,
      category: n.category,
      categoryConfidence: n.categoryConfidence,
      handledBy: n.handledBy,
      rawHash: n.rawHash,
    ));
  }

  @override
  Future<List<IncomingNotification>> importantOvernight() async {
    final n = _clock.now();
    // Last 12 hours.
    final since = n.subtract(const Duration(hours: 12)).millisecondsSinceEpoch;
    final rows = await _db.raw.rawQuery(
      'SELECT * FROM notifications WHERE posted_at >= ? AND category = ? '
      'ORDER BY posted_at DESC',
      [since, NotificationCategory.important.name],
    );
    return rows.map(_row).toList();
  }

  IncomingNotification _row(Map<String, Object?> r) => IncomingNotification(
        id: r['id']! as String,
        package: r['package']! as String,
        title: r['title'] as String?,
        content: r['content'] as String?,
        postedAt: DateTime.fromMillisecondsSinceEpoch(r['posted_at']! as int),
        category: r['category'] == null
            ? NotificationCategory.unknown
            : NotificationCategory.values.firstWhere((c) => c.name == r['category']),
        categoryConfidence: (r['category_conf'] as num?)?.toDouble(),
        handledBy: r['handled_by'] as String?,
        rawHash: r['raw_hash']! as String,
      );

  Future<void> dispose() async {
    await _bump.close();
  }
}
