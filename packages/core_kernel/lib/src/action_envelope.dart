import 'package:meta/meta.dart';

/// The structured intent shape the LLM must return. All planner input is a
/// validated [ActionEnvelope] — free-form text never reaches the tool router.
@immutable
class ActionEnvelope {
  const ActionEnvelope({
    required this.intent,
    required this.confidence,
    required this.slots,
    this.needsConfirmation = true,
    this.grounding = const Grounding(),
  });

  final String intent;
  final double confidence;
  final Map<String, Object?> slots;
  final bool needsConfirmation;
  final Grounding grounding;

  factory ActionEnvelope.fromJson(Map<String, Object?> json) {
    final intent = json['intent'];
    final conf = json['confidence'];
    if (intent is! String || conf is! num) {
      throw const FormatException('ActionEnvelope: intent/confidence missing');
    }
    return ActionEnvelope(
      intent: intent,
      confidence: conf.toDouble(),
      slots: (json['slots'] as Map?)?.cast<String, Object?>() ?? const {},
      needsConfirmation: json['needs_confirmation'] as bool? ?? true,
      grounding: Grounding.fromJson(
          (json['grounding'] as Map?)?.cast<String, Object?>() ?? const {}),
    );
  }

  Map<String, Object?> toJson() => {
        'intent': intent,
        'confidence': confidence,
        'slots': slots,
        'needs_confirmation': needsConfirmation,
        'grounding': grounding.toJson(),
      };
}

@immutable
class Grounding {
  const Grounding({
    this.usedMemory = const [],
    this.assumptions = const [],
  });

  final List<String> usedMemory;
  final List<String> assumptions;

  factory Grounding.fromJson(Map<String, Object?> json) => Grounding(
        usedMemory: (json['used_memory'] as List?)?.cast<String>() ?? const [],
        assumptions:
            (json['assumptions'] as List?)?.cast<String>() ?? const [],
      );

  Map<String, Object?> toJson() => {
        'used_memory': usedMemory,
        'assumptions': assumptions,
      };
}

/// Well-known intent identifiers. Keeping them centralised lets the planner
/// pattern-match without brittle stringly-typed comparisons throughout.
class KnownIntents {
  KnownIntents._();
  static const composeMessage = 'compose_message';
  static const createTask = 'create_task';
  static const scheduleEvent = 'schedule_event';
  static const searchMemory = 'search_memory';
  static const readDocument = 'read_document';
  static const shareDocument = 'share_document';
  static const recordExpense = 'record_expense';
  static const planTrip = 'plan_trip';
  static const startLearningSession = 'start_learning_session';
  static const openApp = 'open_app';
  static const summariseInbox = 'summarise_inbox';
  static const unknown = 'unknown';
}
