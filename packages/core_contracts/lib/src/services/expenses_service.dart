import 'package:core_kernel/core_kernel.dart';

import '../models/expense.dart';

abstract class ExpensesService {
  Stream<List<Expense>> watchRange(DateTime from, DateTime to);
  Stream<List<Expense>> watchPendingReview();

  Future<ActionResult<Expense>> record(Expense e);
  Future<ActionResult<Expense>> confirmInferred(String id, {String? category});
  Future<ActionResult<void>> dispute(String id, {String? reason});

  Future<Map<String, int>> categoryTotals({required DateTime from, required DateTime to});
  Future<Budget?> budgetFor(String category);
  Future<ActionResult<Budget>> setBudget(Budget b);
}
