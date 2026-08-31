import 'dart:convert';

import 'package:core_contracts/core_contracts.dart';
import 'package:core_kernel/core_kernel.dart';

/// Deterministic LlmProvider that pattern-matches common phrases and returns
/// a valid Action Envelope. Lets the whole orchestration pipeline run before
/// any model file is on disk.
class FakeLlmProvider implements LlmProvider {
  FakeLlmProvider({this.tier = LlmTier.small});

  @override
  final LlmTier tier;

  @override
  bool get isAvailable => true;

  @override
  Future<ActionResult<LlmResponse>> complete(LlmRequest req) async {
    final u = req.userPrompt.toLowerCase();
    Map<String, Object?> envelope;

    if (u.contains('remind') || u.startsWith('remind ')) {
      envelope = {
        'intent': KnownIntents.createTask,
        'confidence': 0.86,
        'slots': {
          'title': req.userPrompt,
          'due_at': null,
          'priority': 3,
        },
        'needs_confirmation': true,
        'grounding': {'used_memory': [], 'assumptions': ['no due date parsed']},
      };
    } else if (u.contains('send') && (u.contains('whatsapp') || u.contains('message'))) {
      envelope = {
        'intent': KnownIntents.composeMessage,
        'confidence': 0.82,
        'slots': {
          'recipient_query': _extractName(req.userPrompt),
          'channel': u.contains('whatsapp') ? 'whatsapp' : null,
          'body_hint': req.userPrompt,
          'tone': 'casual',
        },
        'needs_confirmation': true,
        'grounding': {'used_memory': [], 'assumptions': []},
      };
    } else if (u.contains('schedule') || u.contains('meeting')) {
      envelope = {
        'intent': KnownIntents.scheduleEvent,
        'confidence': 0.78,
        'slots': {
          'title': req.userPrompt,
          'starts_at': null,
          'attendees_query': [],
        },
        'needs_confirmation': true,
        'grounding': {'used_memory': [], 'assumptions': ['time missing']},
      };
    } else if (u.contains('expire') || u.contains('passport') || u.contains('aadhaar')) {
      envelope = {
        'intent': KnownIntents.searchMemory,
        'confidence': 0.9,
        'slots': {'query': req.userPrompt},
        'needs_confirmation': false,
        'grounding': {
          'used_memory': req.contextBlocks.take(3).map((b) => b.sourceUri).toList(),
          'assumptions': [],
        },
      };
    } else if (u.contains('trip') || u.contains('travel')) {
      envelope = {
        'intent': KnownIntents.planTrip,
        'confidence': 0.72,
        'slots': {'destination_query': _extractPlace(req.userPrompt)},
        'needs_confirmation': true,
        'grounding': {'used_memory': [], 'assumptions': []},
      };
    } else if (u.contains('study') || u.contains('learn')) {
      envelope = {
        'intent': KnownIntents.startLearningSession,
        'confidence': 0.75,
        'slots': {'topic': req.userPrompt},
        'needs_confirmation': false,
        'grounding': {'used_memory': [], 'assumptions': []},
      };
    } else if (u.contains('inbox') || u.contains('unread')) {
      envelope = {
        'intent': KnownIntents.summariseInbox,
        'confidence': 0.82,
        'slots': {'since_hours': 24},
        'needs_confirmation': false,
        'grounding': {'used_memory': [], 'assumptions': []},
      };
    } else {
      envelope = {
        'intent': KnownIntents.searchMemory,
        'confidence': 0.6,
        'slots': {'query': req.userPrompt},
        'needs_confirmation': false,
        'grounding': {'used_memory': [], 'assumptions': ['low confidence fallback']},
      };
    }

    return Success(
      LlmResponse(
        text: jsonEncode(envelope),
        tier: tier,
        latencyMs: 12,
        tokensIn: req.userPrompt.length ~/ 4,
        tokensOut: 96,
      ),
    );
  }

  static String? _extractName(String s) {
    final m = RegExp(r'\b(?:to|tell)\s+([A-Z][a-zA-Z]+)').firstMatch(s);
    return m?.group(1);
  }

  static String? _extractPlace(String s) {
    final m = RegExp(r'\bto\s+([A-Z][a-zA-Z]+)').firstMatch(s);
    return m?.group(1);
  }
}
