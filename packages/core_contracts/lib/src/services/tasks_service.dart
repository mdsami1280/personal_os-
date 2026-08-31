import 'package:core_kernel/core_kernel.dart';

import '../models/task.dart';

abstract class TasksService {
  Stream<List<Task>> watchToday();
  Stream<List<Task>> watchByStatus(TaskStatus status);
  Stream<List<Task>> watchByGoal(String goalId);
  Future<Task?> get(String id);
  Future<ActionResult<Task>> create({
    required String title,
    String? notes,
    DateTime? dueAt,
    int priority = 3,
    String? goalId,
    TaskSource source = TaskSource.user,
  });
  Future<ActionResult<Task>> update(Task task);
  Future<ActionResult<Task>> complete(String id);
  Future<ActionResult<void>> cancel(String id);
}
