import 'dart:convert';

import 'package:core_contracts/core_contracts.dart';
import 'package:core_kernel/core_kernel.dart';
import 'package:rxdart/rxdart.dart';
import 'package:sqflite_common/sqlite_api.dart' show ConflictAlgorithm;

import '../database.dart';

class LearningDao implements LearningService {
  LearningDao(this._db, {Clock clock = const SystemClock()}) : _clock = clock;
  final Db _db;
  final Clock _clock;
  final BehaviorSubject<int> _bump = BehaviorSubject<int>.seeded(0);

  @override
  Stream<List<LearningItem>> watchActive() => _bump.stream.asyncMap((_) async {
        final rows = await _db.raw.query('learning_items',
            where: 'status = ?', whereArgs: [LearningStatus.active.name], orderBy: 'last_session DESC');
        return rows.map(_row).toList();
      });

  @override
  Future<LearningItem?> get(String id) async {
    final rows = await _db.raw.query('learning_items', where: 'id = ?', whereArgs: [id], limit: 1);
    return rows.isEmpty ? null : _row(rows.first);
  }

  @override
  Future<ActionResult<LearningItem>> add(LearningItem item) async {
    final id = item.id.isEmpty ? Ulid.now() : item.id;
    await _db.raw.insert('learning_items', {
      'id': id,
      'kind': item.kind.name,
      'title': item.title,
      'provider': item.provider,
      'goal_id': item.goalId,
      'status': item.status.name,
      'progress_pct': item.progressPct,
      'last_session': item.lastSessionAt?.millisecondsSinceEpoch,
      'resume_hint': item.resumeHint,
      'metadata': jsonEncode(item.metadata),
    }, conflictAlgorithm: ConflictAlgorithm.replace);
    _bump.add(_bump.value + 1);
    return Success(LearningItem(
      id: id,
      kind: item.kind,
      title: item.title,
      provider: item.provider,
      goalId: item.goalId,
      status: item.status,
      progressPct: item.progressPct,
      lastSessionAt: item.lastSessionAt,
      resumeHint: item.resumeHint,
      metadata: item.metadata,
    ));
  }

  @override
  Future<ActionResult<LearningItem>> updateProgress(String id, {required int newPct, String? resumeHint}) async {
    final n = await _db.raw.update(
      'learning_items',
      {
        'progress_pct': newPct.clamp(0, 100),
        if (resumeHint != null) 'resume_hint': resumeHint,
        'last_session': _clock.nowMs(),
        if (newPct >= 100) 'status': LearningStatus.completed.name,
      },
      where: 'id = ?',
      whereArgs: [id],
    );
    if (n == 0) return Failure_(const Failure(FailureKind.notFound, 'No such learning item.'));
    _bump.add(_bump.value + 1);
    final item = await get(id);
    return Success(item!);
  }

  @override
  Future<LearningItem?> nextSession() async {
    final rows = await _db.raw.query('learning_items',
        where: 'status = ?', whereArgs: [LearningStatus.active.name],
        orderBy: 'last_session ASC NULLS FIRST', limit: 1);
    return rows.isEmpty ? null : _row(rows.first);
  }

  LearningItem _row(Map<String, Object?> r) => LearningItem(
        id: r['id']! as String,
        kind: LearningKind.values.firstWhere((k) => k.name == r['kind']),
        title: r['title']! as String,
        provider: r['provider'] as String?,
        goalId: r['goal_id'] as String?,
        status: LearningStatus.values.firstWhere((s) => s.name == r['status']),
        progressPct: r['progress_pct']! as int,
        lastSessionAt: r['last_session'] == null
            ? null
            : DateTime.fromMillisecondsSinceEpoch(r['last_session']! as int),
        resumeHint: r['resume_hint'] as String?,
        metadata: r['metadata'] == null
            ? const {}
            : (jsonDecode(r['metadata']! as String) as Map).cast<String, Object?>(),
      );

  Future<void> dispose() async {
    await _bump.close();
  }
}
