import 'dart:async';
import 'dart:convert';
import 'dart:math' as math;
import 'dart:typed_data';

import 'package:core_contracts/core_contracts.dart';
import 'package:core_events/core_events.dart';
import 'package:core_kernel/core_kernel.dart';
import 'package:rxdart/rxdart.dart';
import 'package:sqflite_common/sqlite_api.dart' show ConflictAlgorithm;

import '../database.dart';

/// Memory DAO with hybrid retrieval:
/// - BM25 over the `memory_fts` virtual table.
/// - Cosine over embeddings stored as BLOB (float32 little-endian).
/// - Fused with reciprocal rank fusion (k=60).
class MemoryDao implements MemoryService {
  MemoryDao(this._db, this._embed, this._bus, {Clock clock = const SystemClock()}) : _clock = clock;

  final Db _db;
  final EmbeddingProvider _embed;
  final EventBus _bus;
  final Clock _clock;
  final BehaviorSubject<int> _bump = BehaviorSubject<int>.seeded(0);

  @override
  Future<List<MemoryHit>> retrieve(MemoryQuery q) async {
    final wantedText = q.text.trim();

    // 1. Candidate set from FTS or, if no text, filtered scan.
    final List<Map<String, Object?>> ftsRows;
    if (wantedText.isEmpty) {
      final where = <String>[];
      final args = <Object?>[];
      if (q.kinds != null && q.kinds!.isNotEmpty) {
        where.add('kind IN (${List.filled(q.kinds!.length, '?').join(',')})');
        args.addAll(q.kinds!.map((k) => k.name));
      }
      if (q.tags != null && q.tags!.isNotEmpty) {
        for (final t in q.tags!) {
          where.add("tags LIKE ?");
          args.add('%"$t"%');
        }
      }
      if (q.after != null) {
        where.add('created_at >= ?');
        args.add(q.after!.millisecondsSinceEpoch);
      }
      if (q.before != null) {
        where.add('created_at < ?');
        args.add(q.before!.millisecondsSinceEpoch);
      }
      final whereSql = where.isEmpty ? '' : 'WHERE ${where.join(' AND ')}';
      ftsRows = await _db.raw
          .rawQuery('SELECT id AS memory_id, 0.0 AS bm FROM memory $whereSql ORDER BY updated_at DESC LIMIT ?', [...args, q.topK * 4]);
    } else {
      ftsRows = await _db.raw.rawQuery(
        'SELECT memory_id, bm25(memory_fts) AS bm FROM memory_fts '
        "WHERE memory_fts MATCH ? ORDER BY bm ASC LIMIT ?",
        [_ftsQuery(wantedText), q.topK * 4],
      );
    }

    if (ftsRows.isEmpty && wantedText.isEmpty) return const [];

    // 2. Vector candidates via embedding + brute-force cosine over stored blobs.
    final vecScores = <String, double>{};
    if (wantedText.isNotEmpty) {
      final qVec = await _embed.embed(wantedText);
      final vecRows = await _db.raw.rawQuery('SELECT memory_id, vector FROM memory_embeddings');
      for (final r in vecRows) {
        final id = r['memory_id']! as String;
        final blob = r['vector']! as Uint8List;
        final v = _blobToFloat32(blob);
        vecScores[id] = _cosine(qVec, v);
      }
    }

    // 3. RRF fusion.
    final bmRank = <String, int>{};
    for (var i = 0; i < ftsRows.length; i++) {
      bmRank[ftsRows[i]['memory_id']! as String] = i + 1;
    }
    final vecSorted = vecScores.entries.toList()
      ..sort((a, b) => b.value.compareTo(a.value));
    final vecRank = <String, int>{};
    for (var i = 0; i < vecSorted.length; i++) {
      vecRank[vecSorted[i].key] = i + 1;
    }

    const k = 60.0;
    final fused = <String, double>{};
    for (final id in {...bmRank.keys, ...vecRank.keys}) {
      final r1 = bmRank[id];
      final r2 = vecRank[id];
      final s = (r1 == null ? 0 : 1.0 / (k + r1)) + (r2 == null ? 0 : 1.0 / (k + r2));
      fused[id] = s;
    }
    final ranked = fused.entries.toList()..sort((a, b) => b.value.compareTo(a.value));
    final topIds = ranked.take(q.topK).map((e) => e.key).toList();
    if (topIds.isEmpty) return const [];

    // 4. Load entries.
    final placeholders = List.filled(topIds.length, '?').join(',');
    final rows = await _db.raw.rawQuery('SELECT * FROM memory WHERE id IN ($placeholders)', topIds);
    final byId = {for (final r in rows) r['id']! as String: r};

    final hits = <MemoryHit>[];
    for (final id in topIds) {
      final r = byId[id];
      if (r == null) continue;
      final entry = _row(r);
      final matched = wantedText.isEmpty
          ? entry.body.substring(0, math.min(entry.body.length, 160))
          : _snippetAround(entry.body, wantedText);
      hits.add(MemoryHit(entry: entry, score: fused[id]!, matched: matched));
    }
    return hits;
  }

  @override
  Future<ActionResult<MemoryEntry>> record(MemoryEntry entry) async {
    final now = _clock.now();
    final id = entry.id.isEmpty ? Ulid.now() : entry.id;
    final e = entry.copyWith(updatedAt: now);
    await _db.tx((txn) async {
      await txn.insert(
        'memory',
        {
          'id': id,
          'kind': e.kind.name,
          'title': e.title,
          'body': e.body,
          'source_uri': e.sourceUri,
          'tags': jsonEncode(e.tags),
          'created_at': e.createdAt.millisecondsSinceEpoch,
          'updated_at': e.updatedAt.millisecondsSinceEpoch,
          'confidence': e.confidence,
        },
        conflictAlgorithm: ConflictAlgorithm.replace,
      );
      final vec = await _embed.embed('${e.title ?? ''}\n${e.body}');
      await txn.insert(
        'memory_embeddings',
        {
          'memory_id': id,
          'vector': _float32ToBlob(vec),
          'dim': vec.length,
        },
        conflictAlgorithm: ConflictAlgorithm.replace,
      );
    });
    _bus.publish(MemoryWritten(id, now));
    _bump.add(_bump.value + 1);
    return Success(
      MemoryEntry(
        id: id,
        kind: e.kind,
        title: e.title,
        body: e.body,
        sourceUri: e.sourceUri,
        tags: e.tags,
        createdAt: e.createdAt,
        updatedAt: e.updatedAt,
        confidence: e.confidence,
      ),
      evidence: [Evidence(sourceUri: 'plos://memory/$id', snippet: e.body)],
    );
  }

  @override
  Future<ActionResult<void>> forget(String id) async {
    final n = await _db.raw.delete('memory', where: 'id = ?', whereArgs: [id]);
    if (n == 0) return Failure_(const Failure(FailureKind.notFound, 'That memory no longer exists.'));
    _bus.publish(MemoryForgotten(id, _clock.now()));
    _bump.add(_bump.value + 1);
    return const Success(null);
  }

  @override
  Future<MemoryEntry?> get(String id) async {
    final rows = await _db.raw.query('memory', where: 'id = ?', whereArgs: [id], limit: 1);
    if (rows.isEmpty) return null;
    return _row(rows.first);
  }

  @override
  Stream<MemoryEntry> watchByTag(String tag) {
    return _bump.stream.asyncExpand((_) async* {
      final rows = await _db.raw.rawQuery(
        "SELECT * FROM memory WHERE tags LIKE ? ORDER BY updated_at DESC",
        ['%"$tag"%'],
      );
      for (final r in rows) {
        yield _row(r);
      }
    });
  }

  MemoryEntry _row(Map<String, Object?> r) => MemoryEntry(
        id: r['id']! as String,
        kind: MemoryKind.values.firstWhere((k) => k.name == r['kind']),
        title: r['title'] as String?,
        body: r['body']! as String,
        sourceUri: r['source_uri']! as String,
        tags: r['tags'] == null ? const [] : (jsonDecode(r['tags']! as String) as List).cast<String>(),
        createdAt: DateTime.fromMillisecondsSinceEpoch(r['created_at']! as int),
        updatedAt: DateTime.fromMillisecondsSinceEpoch(r['updated_at']! as int),
        confidence: (r['confidence']! as num).toDouble(),
      );

  String _ftsQuery(String s) {
    // Very small tokeniser; drops FTS operator chars and quotes each token.
    final tokens = s
        .toLowerCase()
        .replaceAll(RegExp(r'[^a-z0-9\s]'), ' ')
        .split(RegExp(r'\s+'))
        .where((t) => t.isNotEmpty)
        .toList();
    if (tokens.isEmpty) return '""';
    return tokens.map((t) => '"$t"*').join(' OR ');
  }

  String _snippetAround(String body, String query) {
    final lower = body.toLowerCase();
    final needle = query.toLowerCase().split(' ').first;
    final i = lower.indexOf(needle);
    if (i < 0) return body.substring(0, math.min(body.length, 160));
    final start = math.max(0, i - 60);
    final end = math.min(body.length, i + 120);
    return body.substring(start, end);
  }

  static Uint8List _float32ToBlob(Float32List v) {
    final bd = ByteData(v.length * 4);
    for (var i = 0; i < v.length; i++) {
      bd.setFloat32(i * 4, v[i], Endian.little);
    }
    return bd.buffer.asUint8List();
  }

  static Float32List _blobToFloat32(Uint8List b) {
    final n = b.lengthInBytes ~/ 4;
    final bd = b.buffer.asByteData(b.offsetInBytes, b.lengthInBytes);
    final out = Float32List(n);
    for (var i = 0; i < n; i++) {
      out[i] = bd.getFloat32(i * 4, Endian.little);
    }
    return out;
  }

  static double _cosine(Float32List a, Float32List b) {
    if (a.length != b.length) return 0.0;
    var dot = 0.0, na = 0.0, nb = 0.0;
    for (var i = 0; i < a.length; i++) {
      dot += a[i] * b[i];
      na += a[i] * a[i];
      nb += b[i] * b[i];
    }
    if (na == 0 || nb == 0) return 0.0;
    return dot / (math.sqrt(na) * math.sqrt(nb));
  }

  Future<void> dispose() async {
    await _bump.close();
  }
}
