import 'package:core_kernel/core_kernel.dart';

import '../models/event.dart';

abstract class EventsService {
  Stream<List<CalendarEvent>> watchToday();
  Stream<List<CalendarEvent>> watchRange(DateTime from, DateTime to);

  Future<ActionResult<CalendarEvent>> create(CalendarEvent e);
  Future<ActionResult<CalendarEvent>> update(CalendarEvent e);
  Future<ActionResult<void>> delete(String id);
}
