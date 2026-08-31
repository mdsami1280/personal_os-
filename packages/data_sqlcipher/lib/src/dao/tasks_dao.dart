import 'dart:async';

import 'package:core_contracts/core_contracts.dart';
import 'package:core_events/core_events.dart';
import 'package:core_kernel/core_kernel.dart';
import 'package:rxdart/rxdart.dart';
import 'package:sqflite_common/sqlite_api.dart' show ConflictAlgorithm;

import '../database.dart';

class TasksDao implements TasksService {
  TasksDao(this._db, this._bus, {Clock clock = const SystemClock()}) : _clock = clock;
  final Db _db;
  final EventBus _bus;
  final Clock _clock;
  final BehaviorSubject<int> _bump = BehaviorSubject<int>.seeded(0);

  @override
  Stream<List<Task>> watchToday() => _bump.stream.asyncMap((_) => _todayList());

  Future<List<Task>> _todayList() async {
    final now = _clock.now();
    final endOfDay = DateTime(now.year, now.month, now.day, 23, 59, 59);
    final rows = await _db.raw.rawQuery(
      'SELECT * FROM tasks WHERE status IN (?, ?) '
      'AND (due_at IS NULL OR due_at <= ?) '
      'ORDER BY priority ASC, due_at ASC NULLS LAST, created_at ASC',
      ['todo', 'doing', endOfDay.millisecondsSinceEpoch],
    );
    return rows.map(_row).toList();
  }

  @override
  Stream<List<Task>> watchByStatus(TaskStatus status) => _bump.stream.asyncMap((_) async {
        final rows = await _db.raw.query('tasks',
            where: 'status = ?', whereArgs: [status.name], orderBy: 'created_at DESC');
        return rows.map(_row).toList();
      });

  @override
  Stream<List<Task>> watchByGoal(String goalId) => _bump.stream.asyncMap((_) async {
        final rows = await _db.raw.query('tasks',
            where: 'goal_id = ?', whereArgs: [goalId], orderBy: 'priority ASC, due_at ASC');
        return rows.map(_row).toList();
      });

  @override
  Future<Task?> get(String id) async {
    final rows = await _db.raw.query('tasks', where: 'id = ?', whereArgs: [id], limit: 1);
    if (rows.isEmpty) return null;
    return _row(rows.first);
  }

  @override
  Future<ActionResult<Task>> create({
    required String title,
    String? notes,
    DateTime? dueAt,
    int priority = 3,
    String? goalId,
    TaskSource source = TaskSource.user,
  }) async {
    final now = _clock.now();
    final task = Task(
      id: Ulid.now(),
      title: title,
      notes: notes,
      status: TaskStatus.todo,
      priority: priority,
      dueAt: dueAt,
      goalId: goalId,
      createdAt: now,
      source: source,
    );
    await _insert(task);
    _bus.publish(TaskCreated(task.id, now));
    _bump.add(_bump.value + 1);
    return Success(task, evidence: [
      Evidence(sourceUri: 'plos://tasks/${task.id}', snippet: task.title),
    ]);
  }

  @override
  Future<ActionResult<Task>> update(Task task) async {
    await _insert(task);
    _bump.add(_bump.value + 1);
    return Success(task);
  }

  @override
  Future<ActionResult<Task>> complete(String id) async {
    final existing = await get(id);
    if (existing == null) {
      return Failure_(const Failure(FailureKind.notFound, 'That task no longer exists.'));
    }
    final now = _clock.now();
    final updated = existing.copyWith(status: TaskStatus.done, completedAt: now);
    await _insert(updated);
    _bus.publish(TaskCompleted(id, now));
    _bump.add(_bump.value + 1);
    return Success(updated);
  }

  @override
  Future<ActionResult<void>> cancel(String id) async {
    final n = await _db.raw
        .rawUpdate('UPDATE tasks SET status = ? WHERE id = ?', [TaskStatus.cancelled.name, id]);
    if (n == 0) {
      return Failure_(const Failure(FailureKind.notFound, 'That task no longer exists.'));
    }
    _bump.add(_bump.value + 1);
    return const Success(null);
  }

  Future<void> _insert(Task t) async {
    await _db.raw.insert(
      'tasks',
      {
        'id': t.id,
        'title': t.title,
        'notes': t.notes,
        'status': t.status.name,
        'priority': t.priority,
        'due_at': t.dueAt?.millisecondsSinceEpoch,
        'scheduled_for': t.scheduledFor?.millisecondsSinceEpoch,
        'duration_min': t.durationMin,
        'goal_id': t.goalId,
        'parent_id': t.parentId,
        'recurrence': t.recurrence,
        'created_at': t.createdAt.millisecondsSinceEpoch,
        'completed_at': t.completedAt?.millisecondsSinceEpoch,
        'source': t.source.name,
      },
      conflictAlgorithm: ConflictAlgorithm.replace,
    );
  }

  Task _row(Map<String, Object?> r) => Task(
        id: r['id']! as String,
        title: r['title']! as String,
        notes: r['notes'] as String?,
        status: TaskStatus.values.firstWhere((s) => s.name == r['status']),
        priority: r['priority']! as int,
        dueAt: r['due_at'] == null ? null : DateTime.fromMillisecondsSinceEpoch(r['due_at']! as int),
        scheduledFor: r['scheduled_for'] == null
            ? null
            : DateTime.fromMillisecondsSinceEpoch(r['scheduled_for']! as int),
        durationMin: r['duration_min'] as int?,
        goalId: r['goal_id'] as String?,
        parentId: r['parent_id'] as String?,
        recurrence: r['recurrence'] as String?,
        createdAt: DateTime.fromMillisecondsSinceEpoch(r['created_at']! as int),
        completedAt: r['completed_at'] == null
            ? null
            : DateTime.fromMillisecondsSinceEpoch(r['completed_at']! as int),
        source: r['source'] == null
            ? TaskSource.user
            : TaskSource.values.firstWhere((s) => s.name == r['source']),
      );

  Future<void> dispose() async {
    await _bump.close();
  }
}

