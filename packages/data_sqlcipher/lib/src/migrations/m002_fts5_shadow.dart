import 'package:sqflite_common/sqlite_api.dart';

/// FTS5 shadow of the `memory` table, kept in sync via triggers.
/// This gives us BM25 retrieval that fuses with vector cosine for the memory
/// retrieval strategy (§9.2 of the spec).
Future<void> m002Fts5Shadow(Transaction txn) async {
  await txn.execute('''
    CREATE VIRTUAL TABLE memory_fts USING fts5(
      memory_id UNINDEXED,
      title,
      body,
      tags,
      tokenize = 'unicode61 remove_diacritics 2'
    );
  ''');

  // Populate from existing data (if any) then attach triggers.
  await txn.execute('''
    INSERT INTO memory_fts (memory_id, title, body, tags)
    SELECT id, COALESCE(title,''), body, COALESCE(tags,'') FROM memory;
  ''');

  await txn.execute('''
    CREATE TRIGGER memory_ai AFTER INSERT ON memory BEGIN
      INSERT INTO memory_fts (memory_id, title, body, tags)
      VALUES (new.id, COALESCE(new.title,''), new.body, COALESCE(new.tags,''));
    END;
  ''');
  await txn.execute('''
    CREATE TRIGGER memory_au AFTER UPDATE ON memory BEGIN
      DELETE FROM memory_fts WHERE memory_id = old.id;
      INSERT INTO memory_fts (memory_id, title, body, tags)
      VALUES (new.id, COALESCE(new.title,''), new.body, COALESCE(new.tags,''));
    END;
  ''');
  await txn.execute('''
    CREATE TRIGGER memory_ad AFTER DELETE ON memory BEGIN
      DELETE FROM memory_fts WHERE memory_id = old.id;
    END;
  ''');
}
