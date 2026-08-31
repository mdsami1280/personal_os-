import 'package:sqflite_common/sqlite_api.dart';

import 'm001_initial.dart';
import 'm002_fts5_shadow.dart';

/// Central migration registry. Each migration is a numbered function that
/// takes a [Transaction] and applies its changes. Migrations are run in a
/// single transaction each.
class MigrationRegistry {
  MigrationRegistry._();

  static const int latestVersion = 2;

  static final Map<int, Future<void> Function(Transaction)> _migrations = {
    1: m001Initial,
    2: m002Fts5Shadow,
  };

  static Future<void> applyAll(Database db, {required int from, required int to}) async {
    for (var v = from + 1; v <= to; v++) {
      final m = _migrations[v];
      if (m == null) {
        throw StateError('No migration registered for version $v');
      }
      await db.transaction((txn) async {
        await m(txn);
      });
    }
  }
}
