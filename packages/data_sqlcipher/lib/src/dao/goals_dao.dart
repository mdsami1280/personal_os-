import 'dart:convert';

import 'package:core_contracts/core_contracts.dart';
import 'package:core_kernel/core_kernel.dart';
import 'package:rxdart/rxdart.dart';
import 'package:sqflite_common/sqlite_api.dart' show ConflictAlgorithm;

import '../database.dart';

class GoalsDao implements GoalsService {
  GoalsDao(this._db, {Clock clock = const SystemClock()}) : _clock = clock;
  final Db _db;
  final Clock _clock;
  final BehaviorSubject<int> _bump = BehaviorSubject<int>.seeded(0);

  @override
  Stream<List<Goal>> watchActive() => _bump.stream.asyncMap((_) async {
        final rows = await _db.raw.query('goals',
            where: 'status = ?', whereArgs: [GoalStatus.active.name], orderBy: 'target_date ASC');
        return rows.map(_row).toList();
      });

  @override
  Future<Goal?> get(String id) async {
    final rows = await _db.raw.query('goals', where: 'id = ?', whereArgs: [id], limit: 1);
    return rows.isEmpty ? null : _row(rows.first);
  }

  @override
  Future<List<Milestone>> milestonesOf(String goalId) async {
    final rows = await _db.raw.query('milestones',
        where: 'goal_id = ?', whereArgs: [goalId], orderBy: 'ordinal ASC');
    return rows.map(_milestoneRow).toList();
  }

  @override
  Future<ActionResult<Goal>> create(Goal g) async {
    final id = g.id.isEmpty ? Ulid.now() : g.id;
    final now = _clock.now();
    await _db.raw.insert('goals', {
      'id': id,
      'title': g.title,
      'description': g.description,
      'target_date': g.targetDate?.millisecondsSinceEpoch,
      'status': g.status.name,
      'progress_pct': g.progressPct,
      'cadence': g.cadence == null ? null : jsonEncode(g.cadence),
      'created_at': now.millisecondsSinceEpoch,
      'updated_at': now.millisecondsSinceEpoch,
    }, conflictAlgorithm: ConflictAlgorithm.replace);
    _bump.add(_bump.value + 1);
    return Success(Goal(
      id: id,
      title: g.title,
      description: g.description,
      targetDate: g.targetDate,
      status: g.status,
      progressPct: g.progressPct,
      cadence: g.cadence,
      createdAt: now,
      updatedAt: now,
    ));
  }

  @override
  Future<ActionResult<Goal>> update(Goal g) async {
    await _db.raw.update(
      'goals',
      {
        'title': g.title,
        'description': g.description,
        'target_date': g.targetDate?.millisecondsSinceEpoch,
        'status': g.status.name,
        'progress_pct': g.progressPct,
        'cadence': g.cadence == null ? null : jsonEncode(g.cadence),
        'updated_at': _clock.nowMs(),
      },
      where: 'id = ?',
      whereArgs: [g.id],
    );
    _bump.add(_bump.value + 1);
    return Success(g);
  }

  @override
  Future<ActionResult<Milestone>> addMilestone(Milestone m) async {
    final id = m.id.isEmpty ? Ulid.now() : m.id;
    await _db.raw.insert('milestones', {
      'id': id,
      'goal_id': m.goalId,
      'title': m.title,
      'target_date': m.targetDate?.millisecondsSinceEpoch,
      'status': m.status.name,
      'ordinal': m.ordinal,
    }, conflictAlgorithm: ConflictAlgorithm.replace);
    _bump.add(_bump.value + 1);
    return Success(Milestone(
      id: id,
      goalId: m.goalId,
      title: m.title,
      targetDate: m.targetDate,
      status: m.status,
      ordinal: m.ordinal,
    ));
  }

  @override
  Future<ActionResult<Milestone>> updateMilestone(Milestone m) => addMilestone(m);

  @override
  Future<List<GoalRecommendation>> recommendationsForToday() async {
    // A small deterministic heuristic. The real planner will call the LLM
    // with the memory of prior sessions; this covers phase-1 needs.
    final now = _clock.now();
    final goals = await _db.raw.query('goals',
        where: 'status = ?', whereArgs: [GoalStatus.active.name]);
    final recs = <GoalRecommendation>[];
    for (final g in goals) {
      final id = g['id']! as String;
      final title = g['title']! as String;
      final targetMs = g['target_date'] as int?;
      final progress = g['progress_pct']! as int;
      final ms = await milestonesOf(id);
      final nextMs = ms.firstWhere(
        (x) => x.status != MilestoneStatus.done && x.status != MilestoneStatus.skipped,
        orElse: () => Milestone(
          id: '',
          goalId: id,
          title: 'Continue $title',
          status: MilestoneStatus.pending,
          ordinal: 0,
        ),
      );
      final rationale = targetMs == null
          ? 'No deadline set — one small step keeps momentum.'
          : () {
              final days = ((targetMs - now.millisecondsSinceEpoch) / (86400 * 1000)).round();
              return 'Target in $days days, current progress $progress%.';
            }();
      recs.add(GoalRecommendation(
        goalId: id,
        milestoneId: nextMs.id.isEmpty ? null : nextMs.id,
        rationale: '${nextMs.title} — $rationale',
        estMinutes: 30,
      ));
    }
    return recs;
  }

  Goal _row(Map<String, Object?> r) => Goal(
        id: r['id']! as String,
        title: r['title']! as String,
        description: r['description'] as String?,
        targetDate: r['target_date'] == null
            ? null
            : DateTime.fromMillisecondsSinceEpoch(r['target_date']! as int),
        status: GoalStatus.values.firstWhere((s) => s.name == r['status']),
        progressPct: r['progress_pct']! as int,
        cadence: r['cadence'] == null
            ? null
            : (jsonDecode(r['cadence']! as String) as Map).cast<String, Object?>(),
        createdAt: DateTime.fromMillisecondsSinceEpoch(r['created_at']! as int),
        updatedAt: DateTime.fromMillisecondsSinceEpoch(r['updated_at']! as int),
      );

  Milestone _milestoneRow(Map<String, Object?> r) => Milestone(
        id: r['id']! as String,
        goalId: r['goal_id']! as String,
        title: r['title']! as String,
        targetDate: r['target_date'] == null
            ? null
            : DateTime.fromMillisecondsSinceEpoch(r['target_date']! as int),
        status: MilestoneStatus.values.firstWhere((s) => s.name == r['status']),
        ordinal: r['ordinal']! as int,
      );

  Future<void> dispose() async {
    await _bump.close();
  }
}
