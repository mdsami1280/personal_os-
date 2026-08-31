import 'package:core_contracts/core_contracts.dart';
import 'package:core_kernel/core_kernel.dart';

/// A single interaction: input, planning trace, tool results, final outcome.
class Turn {
  Turn({
    required this.id,
    required this.utterance,
    required this.startedAt,
  });

  final String id;
  final String utterance;
  final DateTime startedAt;
  ActionEnvelope? envelope;
  final List<MemoryHit> retrieved = [];
  final List<PlannedStep> plan = [];
  ActionResult<Object?>? outcome;
  DateTime? endedAt;
  int totalLatencyMs = 0;

  Map<String, Object?> toAuditDetail() => {
        'turn_id': id,
        'utterance': utterance,
        if (envelope != null) 'envelope': envelope!.toJson(),
        'retrieved_uris': retrieved.map((h) => h.entry.sourceUri).toList(),
        'plan': plan.map((s) => s.toJson()).toList(),
        'latency_ms': totalLatencyMs,
        if (outcome != null) 'outcome': outcome!.when(
          success: (v, _) => 'success',
          failure: (f) => 'failure:${f.kind.name}',
          pendingUser: (_) => 'pending_user',
        ),
      };
}

class PlannedStep {
  PlannedStep({
    required this.toolId,
    required this.input,
    this.result,
  });

  final String toolId;
  final Map<String, Object?> input;
  ActionResult<Map<String, Object?>>? result;

  Map<String, Object?> toJson() => {
        'tool_id': toolId,
        'input_keys': input.keys.toList(),
        if (result != null) 'result': result!.when(
              success: (_, __) => 'success',
              failure: (f) => 'failure:${f.kind.name}',
              pendingUser: (_) => 'pending_user',
            ),
      };
}
