import 'dart:convert';

import 'package:core_contracts/core_contracts.dart';
import 'package:core_kernel/core_kernel.dart';
import 'package:sqflite_common/sqlite_api.dart' show ConflictAlgorithm;

import '../database.dart';

class GraphDao implements GraphService {
  GraphDao(this._db);
  final Db _db;

  @override
  Future<List<GraphNode>> neighboursOf(String nodeId) async {
    final rows = await _db.raw.rawQuery(
      'SELECT n.* FROM graph_nodes n '
      'JOIN graph_edges e ON (e.src = ? AND e.dst = n.id) OR (e.dst = ? AND e.src = n.id) '
      'GROUP BY n.id',
      [nodeId, nodeId],
    );
    return rows.map(_nodeRow).toList();
  }

  @override
  Future<List<GraphEdge>> edgesOf(String nodeId) async {
    final rows = await _db.raw.query('graph_edges',
        where: 'src = ? OR dst = ?', whereArgs: [nodeId, nodeId]);
    return rows.map(_edgeRow).toList();
  }

  @override
  Future<ActionResult<GraphNode>> upsertNode(GraphNode n) async {
    final id = n.id.isEmpty ? Ulid.now() : n.id;
    await _db.raw.insert('graph_nodes', {
      'id': id,
      'kind': n.kind.name,
      'ref_id': n.refId,
      'label': n.label,
      'metadata': jsonEncode(n.metadata),
    }, conflictAlgorithm: ConflictAlgorithm.replace);
    return Success(GraphNode(
      id: id,
      kind: n.kind,
      label: n.label,
      refId: n.refId,
      metadata: n.metadata,
    ));
  }

  @override
  Future<ActionResult<GraphEdge>> upsertEdge(GraphEdge e) async {
    final id = e.id.isEmpty ? Ulid.now() : e.id;
    await _db.raw.insert('graph_edges', {
      'id': id,
      'src': e.src,
      'dst': e.dst,
      'relation': e.relation,
      'weight': e.weight,
      'since': e.since?.millisecondsSinceEpoch,
    }, conflictAlgorithm: ConflictAlgorithm.replace);
    return Success(GraphEdge(
      id: id,
      src: e.src,
      dst: e.dst,
      relation: e.relation,
      weight: e.weight,
      since: e.since,
    ));
  }

  @override
  Future<List<GraphNode>> findByLabel(String query, {NodeKind? kind}) async {
    final q = '%${query.trim()}%';
    final where = <String>['label LIKE ? COLLATE NOCASE'];
    final args = <Object?>[q];
    if (kind != null) {
      where.add('kind = ?');
      args.add(kind.name);
    }
    final rows = await _db.raw.rawQuery(
      'SELECT * FROM graph_nodes WHERE ${where.join(' AND ')} ORDER BY label ASC LIMIT 50',
      args,
    );
    return rows.map(_nodeRow).toList();
  }

  GraphNode _nodeRow(Map<String, Object?> r) => GraphNode(
        id: r['id']! as String,
        kind: NodeKind.values.firstWhere((k) => k.name == r['kind']),
        refId: r['ref_id'] as String?,
        label: r['label']! as String,
        metadata: r['metadata'] == null
            ? const {}
            : (jsonDecode(r['metadata']! as String) as Map).cast<String, Object?>(),
      );

  GraphEdge _edgeRow(Map<String, Object?> r) => GraphEdge(
        id: r['id']! as String,
        src: r['src']! as String,
        dst: r['dst']! as String,
        relation: r['relation']! as String,
        weight: (r['weight']! as num).toDouble(),
        since: r['since'] == null ? null : DateTime.fromMillisecondsSinceEpoch(r['since']! as int),
      );
}
