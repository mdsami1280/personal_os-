import 'package:core_kernel/core_kernel.dart';

/// A capability the assistant can invoke. Every tool has a manifest visible
/// to the planner and a handler that runs it.
///
/// Tools declare side-effect class so the confirmation gate can decide whether
/// to prompt the user before execution.
class Tool {
  const Tool({
    required this.id,
    required this.description,
    required this.inputKeys,
    required this.sideEffects,
    required this.handler,
    this.needsConsent,
    this.idempotencyKey,
  });

  final String id;
  final String description;
  final List<String> inputKeys;
  final SideEffects sideEffects;
  final Future<ActionResult<Map<String, Object?>>> Function(Map<String, Object?> input) handler;

  /// If set, the ConsentGate will block the call unless a matching
  /// ConsentRecord exists.
  final String? needsConsent;

  /// Optional idempotency key generator: the router deduplicates concurrent
  /// invocations with the same key so a double-tap does not send twice.
  final String Function(Map<String, Object?>)? idempotencyKey;

  Map<String, Object?> manifest() => {
        'id': id,
        'description': description,
        'input_keys': inputKeys,
        'side_effects': sideEffects.name,
        'needs_consent': needsConsent,
      };
}

enum SideEffects {
  /// Reads local state; safe.
  read,

  /// Prepares a draft — no consequence until [execute] runs on it.
  compose,

  /// Has an external effect: dispatches an intent, writes to the vault
  /// share tmp dir, moves money, etc.
  execute,
}
