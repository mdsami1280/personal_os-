import 'package:core_kernel/core_kernel.dart';

import '../models/graph.dart';

abstract class GraphService {
  Future<List<GraphNode>> neighboursOf(String nodeId);
  Future<List<GraphEdge>> edgesOf(String nodeId);
  Future<ActionResult<GraphNode>> upsertNode(GraphNode n);
  Future<ActionResult<GraphEdge>> upsertEdge(GraphEdge e);
  Future<List<GraphNode>> findByLabel(String query, {NodeKind? kind});
}
