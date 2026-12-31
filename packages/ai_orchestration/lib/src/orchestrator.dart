import 'dart:async';
import 'dart:convert';

import 'package:core_contracts/core_contracts.dart';
import 'package:core_kernel/core_kernel.dart';

import 'prompts.dart';
import 'tool.dart';
import 'tool_registry.dart';
import 'turn.dart';

/// Orchestrates a single user turn: parse → retrieve → plan → confirm → execute.
///
/// A returned [Turn] carries the full trace; the caller (UI or audit
/// interceptor) can inspect it. The outcome is one of the three [ActionResult]
/// variants — no exceptions escape.
class Orchestrator {
  Orchestrator({
    required LlmRouter router,
    required MemoryService memory,
    required ToolRegistry tools,
    Clock clock = const SystemClock(),
  })  : _router = router,
        _memory = memory,
        _tools = tools,
        _clock = clock;

  final LlmRouter _router;
  final MemoryService _memory;
  final ToolRegistry _tools;
  final Clock _clock;

  static const double intentConfidenceThreshold = 0.70;

  /// Run one turn. When [onNeedsConfirmation] is provided, planned steps with
  /// external effect pause until the callback returns Success(true) — that's
  /// the confirmation gate.
  Future<Turn> run(
    String utterance, {
    Future<bool> Function(PlannedStep step)? onNeedsConfirmation,
  }) async {
    final t0 = _clock.now();
    final turn = Turn(id: Ulid.now(), utterance: utterance, startedAt: t0);

    // 1. Retrieve context.
    final hits = await _memory.retrieve(MemoryQuery(text: utterance, topK: 8));
    turn.retrieved.addAll(hits);
    final contextBlocks = hits
        .map((h) => LlmContextBlock(
              sourceUri: h.entry.sourceUri,
              body: h.matched,
            ))
        .toList();

    // 2. Parse intent.
    final parseTier = _router.classify(utterance);
    final provider = _router.providerFor(parseTier);
    if (!provider.isAvailable) {
      turn.outcome = Failure_(const Failure(FailureKind.precondition,
          'The assistant is not ready — please wait for model warm-up.'));
      turn.endedAt = _clock.now();
      turn.totalLatencyMs =
          turn.endedAt!.difference(turn.startedAt).inMilliseconds;
      return turn;
    }

    final llmRes = await provider.complete(LlmRequest(
      systemPrompt: intentSystemPrompt,
      userPrompt: utterance,
      contextBlocks: contextBlocks,
      jsonSchemaGbnf: actionEnvelopeGbnf,
      maxTokens: 384,
    ));
    if (!llmRes.isSuccess) {
      turn.outcome = llmRes;
      turn.endedAt = _clock.now();
      turn.totalLatencyMs =
          turn.endedAt!.difference(turn.startedAt).inMilliseconds;
      return turn;
    }
    final rawText = (llmRes as Success<LlmResponse>).data.text;

    final envelope = _tryParse(rawText);
    if (envelope == null) {
      turn.outcome = Failure_(const Failure(
        FailureKind.invalidLlmOutput,
        'I could not understand that — could you say it again in different words?',
      ));
      turn.endedAt = _clock.now();
      return turn;
    }
    turn.envelope = envelope;

    // 3. Enforce fabrication check on retrieved-context grounding.
    final citedUris = envelope.grounding.usedMemory.toSet();
    final retrievedUris = hits.map((h) => h.entry.sourceUri).toSet();
    if (citedUris.difference(retrievedUris).isNotEmpty) {
      turn.outcome = Failure_(const Failure(
        FailureKind.fabricationRejected,
        'I cited a source I do not actually have.',
      ));
      turn.endedAt = _clock.now();
      return turn;
    }

    // 4. Low confidence → clarify.
    if (envelope.confidence < intentConfidenceThreshold) {
      turn.outcome = PendingUser(
        ChoiceAsk(
          prompt: 'I am not sure what you meant. Which of these fits?',
          options: [
            Choice(id: envelope.intent, label: _describeIntent(envelope.intent)),
            const Choice(id: 'search_memory', label: 'Search my memory'),
            const Choice(id: 'unknown', label: 'None of these — I will retype'),
          ],
        ),
      );
      turn.endedAt = _clock.now();
      return turn;
    }

    // 5. Plan.
    final steps = _planFrom(envelope);
    turn.plan.addAll(steps);
    if (steps.isEmpty) {
      turn.outcome = Success(<String, Object?>{'intent': envelope.intent});
      turn.endedAt = _clock.now();
      return turn;
    }

    // 6. Execute with a fail-closed confirmation gate and explicit step
    // output hand-off. A missing UI confirmation callback must never be
    // interpreted as approval.
    final priorOutputs = <String, Object?>{};
    for (final step in steps) {
      final tool = _tools.byId(step.toolId);
      if (tool == null) {
        step.result = Failure_(Failure(
          FailureKind.notFound,
          'Missing capability: ${step.toolId}',
        ));
        turn.outcome = step.result;
        break;
      }

      // Each step receives its own declared inputs plus successful outputs
      // from earlier steps (e.g. resolved contact_id and drafted message body).
      final effectiveInput = <String, Object?>{
        ...step.input,
        ...priorOutputs,
      };

      if (tool.sideEffects == SideEffects.execute) {
        if (onNeedsConfirmation == null) {
          step.result = PendingUser(
            ConfirmAsk(
              prompt: 'Approval is required before this action can run.',
              payload: {
                'tool_id': step.toolId,
                'input': effectiveInput,
              },
            ),
          );
          turn.outcome = step.result;
          break;
        }

        final approvalStep = PlannedStep(
          toolId: step.toolId,
          input: effectiveInput,
        );
        final approved = await onNeedsConfirmation(approvalStep);
        if (!approved) {
          step.result = PendingUser(
            const ConfirmAsk(prompt: 'You cancelled this step.', payload: {}),
          );
          turn.outcome = step.result;
          break;
        }
      }

      final res = await _tools.invoke(step.toolId, effectiveInput);
      step.result = res;
      if (!res.isSuccess) {
        turn.outcome = res;
        break;
      }
      if (res is Success<Map<String, Object?>>) {
        priorOutputs.addAll(res.data);
      }
    }

    turn.outcome ??= steps.last.result;
    turn.endedAt = _clock.now();
    turn.totalLatencyMs =
        turn.endedAt!.difference(turn.startedAt).inMilliseconds;
    return turn;
  }

  ActionEnvelope? _tryParse(String raw) {
    try {
      // Trim to the first { ... } block in case the model added anything.
      final start = raw.indexOf('{');
      final end = raw.lastIndexOf('}');
      if (start < 0 || end < 0 || end < start) return null;
      final j = jsonDecode(raw.substring(start, end + 1));
      return ActionEnvelope.fromJson((j as Map).cast<String, Object?>());
    } catch (_) {
      return null;
    }
  }

  List<PlannedStep> _planFrom(ActionEnvelope e) {
    // A small deterministic planner. In phase 3 this becomes an LLM-driven
    // multi-step planner; MVP handles the common intents directly.
    switch (e.intent) {
      case KnownIntents.composeMessage:
        return [
          PlannedStep(toolId: 'messages.resolve_contact', input: e.slots),
          PlannedStep(toolId: 'messages.draft', input: e.slots),
          PlannedStep(toolId: 'messages.handoff', input: e.slots),
        ];
      case KnownIntents.createTask:
        return [PlannedStep(toolId: 'tasks.create', input: e.slots)];
      case KnownIntents.scheduleEvent:
        return [PlannedStep(toolId: 'events.create', input: e.slots)];
      case KnownIntents.searchMemory:
        return [PlannedStep(toolId: 'memory.search', input: e.slots)];
      case KnownIntents.readDocument:
        return [PlannedStep(toolId: 'documents.find', input: e.slots)];
      case KnownIntents.shareDocument:
        return [PlannedStep(toolId: 'documents.share', input: e.slots)];
      case KnownIntents.recordExpense:
        return [PlannedStep(toolId: 'expenses.record', input: e.slots)];
      case KnownIntents.planTrip:
        return [PlannedStep(toolId: 'travel.plan', input: e.slots)];
      case KnownIntents.startLearningSession:
        return [PlannedStep(toolId: 'learning.next', input: e.slots)];
      case KnownIntents.openApp:
        return [PlannedStep(toolId: 'device.open_app', input: e.slots)];
      case KnownIntents.summariseInbox:
        return [PlannedStep(toolId: 'messages.summarise', input: e.slots)];
      default:
        return const [];
    }
  }

  String _describeIntent(String i) => switch (i) {
        KnownIntents.composeMessage => 'Send a message',
        KnownIntents.createTask => 'Create a task',
        KnownIntents.scheduleEvent => 'Schedule an event',
        KnownIntents.searchMemory => 'Search my memory',
        KnownIntents.readDocument => 'Open a document',
        KnownIntents.shareDocument => 'Share a document',
        KnownIntents.recordExpense => 'Record an expense',
        KnownIntents.planTrip => 'Plan travel',
        KnownIntents.startLearningSession => 'Start a study session',
        KnownIntents.openApp => 'Open an app',
        KnownIntents.summariseInbox => 'Summarise my inbox',
        _ => 'Something else',
      };
}
