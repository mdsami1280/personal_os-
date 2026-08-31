import 'package:core_contracts/core_contracts.dart';
import 'package:core_events/core_events.dart';
import 'package:core_kernel/core_kernel.dart';
import 'package:rxdart/rxdart.dart';
import 'package:sqflite_common/sqlite_api.dart' show ConflictAlgorithm;

import '../database.dart';

class ExpensesDao implements ExpensesService {
  ExpensesDao(this._db, this._bus, {Clock clock = const SystemClock()}) : _clock = clock;
  final Db _db;
  final EventBus _bus;
  final Clock _clock;
  final BehaviorSubject<int> _bump = BehaviorSubject<int>.seeded(0);

  @override
  Stream<List<Expense>> watchRange(DateTime from, DateTime to) => _bump.stream.asyncMap((_) async {
        final rows = await _db.raw.rawQuery(
          'SELECT * FROM expenses WHERE occurred_at >= ? AND occurred_at < ? '
          'ORDER BY occurred_at DESC',
          [from.millisecondsSinceEpoch, to.millisecondsSinceEpoch],
        );
        return rows.map(_row).toList();
      });

  @override
  Stream<List<Expense>> watchPendingReview() => _bump.stream.asyncMap((_) async {
        final rows = await _db.raw.query('expenses',
            where: 'status = ?', whereArgs: [ExpenseStatus.inferred.name], orderBy: 'occurred_at DESC');
        return rows.map(_row).toList();
      });

  @override
  Future<ActionResult<Expense>> record(Expense e) async {
    final id = e.id.isEmpty ? Ulid.now() : e.id;
    await _db.raw.insert('expenses', {
      'id': id,
      'amount_paise': e.amountPaise,
      'currency': e.currency,
      'merchant': e.merchant,
      'category': e.category,
      'category_conf': e.categoryConfidence,
      'occurred_at': e.occurredAt.millisecondsSinceEpoch,
      'account': e.account,
      'method': e.method,
      'source': e.source.name,
      'source_ref': e.sourceRef,
      'status': e.status.name,
      'note': e.note,
    }, conflictAlgorithm: ConflictAlgorithm.replace);
    if (e.status == ExpenseStatus.inferred) {
      _bus.publish(ExpenseInferred(id, e.categoryConfidence ?? 0.0, _clock.now()));
    }
    _bump.add(_bump.value + 1);
    return Success(Expense(
      id: id,
      amountPaise: e.amountPaise,
      currency: e.currency,
      merchant: e.merchant,
      category: e.category,
      categoryConfidence: e.categoryConfidence,
      occurredAt: e.occurredAt,
      account: e.account,
      method: e.method,
      source: e.source,
      sourceRef: e.sourceRef,
      status: e.status,
      note: e.note,
    ));
  }

  @override
  Future<ActionResult<Expense>> confirmInferred(String id, {String? category}) async {
    final rows = await _db.raw.query('expenses', where: 'id = ?', whereArgs: [id], limit: 1);
    if (rows.isEmpty) return Failure_(const Failure(FailureKind.notFound, 'No such expense.'));
    await _db.raw.update(
      'expenses',
      {
        'status': ExpenseStatus.confirmed.name,
        if (category != null) 'category': category,
        if (category != null) 'category_conf': 1.0,
      },
      where: 'id = ?',
      whereArgs: [id],
    );
    _bump.add(_bump.value + 1);
    final updated = await _db.raw.query('expenses', where: 'id = ?', whereArgs: [id]);
    return Success(_row(updated.first));
  }

  @override
  Future<ActionResult<void>> dispute(String id, {String? reason}) async {
    await _db.raw.update(
      'expenses',
      {'status': ExpenseStatus.disputed.name, 'note': reason},
      where: 'id = ?',
      whereArgs: [id],
    );
    _bump.add(_bump.value + 1);
    return const Success(null);
  }

  @override
  Future<Map<String, int>> categoryTotals({required DateTime from, required DateTime to}) async {
    final rows = await _db.raw.rawQuery(
      'SELECT COALESCE(category, "uncategorised") AS c, SUM(amount_paise) AS s '
      'FROM expenses WHERE occurred_at >= ? AND occurred_at < ? '
      'AND status = ? GROUP BY c',
      [from.millisecondsSinceEpoch, to.millisecondsSinceEpoch, ExpenseStatus.confirmed.name],
    );
    return {
      for (final r in rows) r['c']! as String: (r['s']! as num).toInt(),
    };
  }

  @override
  Future<Budget?> budgetFor(String category) async {
    final rows = await _db.raw.query('budgets', where: 'category = ?', whereArgs: [category], limit: 1);
    if (rows.isEmpty) return null;
    final r = rows.first;
    return Budget(
      id: r['id']! as String,
      category: r['category']! as String,
      limitPaise: r['limit_paise']! as int,
      period: r['period']! as String,
      updatedAt: DateTime.fromMillisecondsSinceEpoch(r['updated_at']! as int),
    );
  }

  @override
  Future<ActionResult<Budget>> setBudget(Budget b) async {
    final id = b.id.isEmpty ? Ulid.now() : b.id;
    await _db.raw.insert(
      'budgets',
      {
        'id': id,
        'category': b.category,
        'limit_paise': b.limitPaise,
        'period': b.period,
        'updated_at': _clock.nowMs(),
      },
      conflictAlgorithm: ConflictAlgorithm.replace,
    );
    return Success(Budget(
      id: id,
      category: b.category,
      limitPaise: b.limitPaise,
      period: b.period,
      updatedAt: _clock.now(),
    ));
  }

  Expense _row(Map<String, Object?> r) => Expense(
        id: r['id']! as String,
        amountPaise: r['amount_paise']! as int,
        currency: r['currency']! as String,
        merchant: r['merchant'] as String?,
        category: r['category'] as String?,
        categoryConfidence: (r['category_conf'] as num?)?.toDouble(),
        occurredAt: DateTime.fromMillisecondsSinceEpoch(r['occurred_at']! as int),
        account: r['account'] as String?,
        method: r['method'] as String?,
        source: ExpenseSource.values.firstWhere((s) => s.name == r['source']),
        sourceRef: r['source_ref'] as String?,
        status: ExpenseStatus.values.firstWhere((s) => s.name == r['status']),
        note: r['note'] as String?,
      );

  Future<void> dispose() async {
    await _bump.close();
  }
}
