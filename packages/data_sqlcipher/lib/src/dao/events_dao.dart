import 'dart:convert';

import 'package:core_contracts/core_contracts.dart';
import 'package:core_kernel/core_kernel.dart';
import 'package:rxdart/rxdart.dart';
import 'package:sqflite_common/sqlite_api.dart' show ConflictAlgorithm;

import '../database.dart';

class EventsDao implements EventsService {
  EventsDao(this._db, {Clock clock = const SystemClock()}) : _clock = clock;
  final Db _db;
  final Clock _clock;
  final BehaviorSubject<int> _bump = BehaviorSubject<int>.seeded(0);

  @override
  Stream<List<CalendarEvent>> watchToday() => _bump.stream.asyncMap((_) async {
        final n = _clock.now();
        final start = DateTime(n.year, n.month, n.day);
        final end = start.add(const Duration(days: 1));
        return _range(start, end);
      });

  @override
  Stream<List<CalendarEvent>> watchRange(DateTime from, DateTime to) =>
      _bump.stream.asyncMap((_) => _range(from, to));

  Future<List<CalendarEvent>> _range(DateTime from, DateTime to) async {
    final rows = await _db.raw.rawQuery(
      'SELECT * FROM events WHERE starts_at < ? AND ends_at >= ? ORDER BY starts_at ASC',
      [to.millisecondsSinceEpoch, from.millisecondsSinceEpoch],
    );
    return rows.map(_row).toList();
  }

  @override
  Future<ActionResult<CalendarEvent>> create(CalendarEvent e) async {
    final id = e.id.isEmpty ? Ulid.now() : e.id;
    await _db.raw.insert('events', {
      'id': id,
      'title': e.title,
      'location': e.location,
      'starts_at': e.startsAt.millisecondsSinceEpoch,
      'ends_at': e.endsAt.millisecondsSinceEpoch,
      'all_day': e.allDay ? 1 : 0,
      'attendees': jsonEncode(e.attendees),
      'external_id': e.externalId,
      'external_source': e.externalSource,
      'notes': e.notes,
      'updated_at': _clock.nowMs(),
    }, conflictAlgorithm: ConflictAlgorithm.replace);
    _bump.add(_bump.value + 1);
    return Success(CalendarEvent(
      id: id,
      title: e.title,
      location: e.location,
      startsAt: e.startsAt,
      endsAt: e.endsAt,
      allDay: e.allDay,
      attendees: e.attendees,
      externalId: e.externalId,
      externalSource: e.externalSource,
      notes: e.notes,
      updatedAt: _clock.now(),
    ));
  }

  @override
  Future<ActionResult<CalendarEvent>> update(CalendarEvent e) => create(e);

  @override
  Future<ActionResult<void>> delete(String id) async {
    final n = await _db.raw.delete('events', where: 'id = ?', whereArgs: [id]);
    _bump.add(_bump.value + 1);
    if (n == 0) return Failure_(const Failure(FailureKind.notFound, 'No such event.'));
    return const Success(null);
  }

  CalendarEvent _row(Map<String, Object?> r) => CalendarEvent(
        id: r['id']! as String,
        title: r['title']! as String,
        location: r['location'] as String?,
        startsAt: DateTime.fromMillisecondsSinceEpoch(r['starts_at']! as int),
        endsAt: DateTime.fromMillisecondsSinceEpoch(r['ends_at']! as int),
        allDay: (r['all_day']! as int) == 1,
        attendees: r['attendees'] == null
            ? const []
            : (jsonDecode(r['attendees']! as String) as List).cast<String>(),
        externalId: r['external_id'] as String?,
        externalSource: r['external_source'] as String?,
        notes: r['notes'] as String?,
        updatedAt: DateTime.fromMillisecondsSinceEpoch(r['updated_at']! as int),
      );

  Future<void> dispose() async {
    await _bump.close();
  }
}
