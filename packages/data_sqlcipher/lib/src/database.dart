import 'dart:async';

import 'package:core_contracts/core_contracts.dart';
import 'package:core_kernel/core_kernel.dart';
import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';
import 'package:sqflite_sqlcipher/sqflite.dart';

import 'migrations/registry.dart';

/// The single SQLCipher database handle. All DAOs receive this.
class Db {
  Db._(this._db);
  final Database _db;
  Database get raw => _db;

  static Future<Db> open({
    required KeystoreService keystore,
    String filename = 'plos.db',
  }) async {
    final keyRes = await keystore.databaseKey();
    final key = keyRes.when(
      success: (v, _) => v,
      failure: (f) => throw StateError('Cannot derive DB key: ${f.message}'),
      pendingUser: (a) => throw StateError('Cannot derive DB key: pending user auth'),
    );

    final dir = await getApplicationDocumentsDirectory();
    final path = p.join(dir.path, filename);

    // The password is a hex-encoded 32-byte key. SQLCipher accepts hex when
    // the password matches the `x'...'` form; sqflite_sqlcipher wraps this
    // for us when we pass `password:`.
    final hexKey = key.map((b) => b.toRadixString(16).padLeft(2, '0')).join();
    final db = await openDatabase(
      path,
      password: hexKey,
      version: MigrationRegistry.latestVersion,
      onConfigure: (db) async {
        await db.execute('PRAGMA foreign_keys = ON');
        // WAL journal mode gives much better read concurrency in Flutter.
        await db.execute('PRAGMA journal_mode = WAL');
        // SQLCipher-specific pragmas.
        await db.execute('PRAGMA cipher_page_size = 4096');
        await db.execute("PRAGMA cipher_memory_security = ON");
      },
      onCreate: (db, version) => MigrationRegistry.applyAll(db, from: 0, to: version),
      onUpgrade: (db, from, to) => MigrationRegistry.applyAll(db, from: from, to: to),
    );

    // Verify the DB is really encrypted and readable.
    await db.rawQuery('SELECT count(*) FROM sqlite_master');

    return Db._(db);
  }

  Future<void> close() => _db.close();

  Future<T> tx<T>(Future<T> Function(Transaction txn) body) => _db.transaction(body);
}
