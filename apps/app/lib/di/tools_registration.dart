import 'package:ai_orchestration/ai_orchestration.dart';
import 'package:core_contracts/core_contracts.dart';
import 'package:core_kernel/core_kernel.dart';
import 'package:get_it/get_it.dart';
import 'package:platform_android/platform_android.dart';

/// Registers every core tool the assistant can invoke.
void registerCoreTools(ToolRegistry registry, GetIt gi) {
  // Memory search — read.
  registry.register(Tool(
    id: 'memory.search',
    description: 'Search personal memory for facts, notes, and past conversations.',
    inputKeys: const ['query'],
    sideEffects: SideEffects.read,
    handler: (input) async {
      final q = (input['query'] as String?) ?? '';
      final hits = await gi<MemoryService>().retrieve(MemoryQuery(text: q));
      return Success(<String, Object?>{
        'hits': hits
            .map((h) => {
                  'source_uri': h.entry.sourceUri,
                  'snippet': h.matched,
                  'score': h.score,
                })
            .toList(),
      });
    },
  ));

  // Task creation — execute (writes a new task after explicit approval).
  registry.register(Tool(
    id: 'tasks.create',
    description: 'Create a task the user has asked about.',
    inputKeys: const ['title', 'due_at', 'priority'],
    sideEffects: SideEffects.execute,
    handler: (input) async {
      final title = (input['title'] as String?)?.trim();
      if (title == null || title.isEmpty) {
        return Failure_(const Failure(FailureKind.precondition, 'Task title is missing.'));
      }
      final res = await gi<TasksService>().create(
        title: title,
        priority: (input['priority'] as int?) ?? 3,
        dueAt: (input['due_at'] as String?) == null
            ? null
            : DateTime.tryParse(input['due_at']! as String),
      );
      return res.mapSuccess<Map<String, Object?>>(
        (t) => {'task_id': t.id, 'title': t.title},
      );
    },
  ));

  // Event creation — execute (writes to device calendar via bridge).
  registry.register(Tool(
    id: 'events.create',
    description: 'Create a calendar event on the local calendar.',
    inputKeys: const ['title', 'starts_at', 'ends_at'],
    sideEffects: SideEffects.execute,
    handler: (input) async {
      final title = (input['title'] as String?)?.trim();
      final start = DateTime.tryParse((input['starts_at'] as String?) ?? '');
      if (title == null || title.isEmpty || start == null) {
        return Failure_(const Failure(FailureKind.precondition,
            'I need both a title and a start time.'));
      }
      final end = DateTime.tryParse((input['ends_at'] as String?) ?? '') ??
          start.add(const Duration(hours: 1));
      final res = await gi<EventsService>().create(CalendarEvent(
        id: '',
        title: title,
        startsAt: start,
        endsAt: end,
        allDay: false,
        updatedAt: DateTime.now(),
      ));
      return res.mapSuccess<Map<String, Object?>>((e) => {'event_id': e.id});
    },
  ));

  // Document find — read.
  registry.register(Tool(
    id: 'documents.find',
    description: 'Find documents matching a title or kind.',
    inputKeys: const ['query', 'kind'],
    sideEffects: SideEffects.read,
    handler: (input) async {
      final kindName = input['kind'] as String?;
      final kind = kindName == null
          ? null
          : DocumentKind.values.firstWhere((k) => k.name == kindName,
              orElse: () => DocumentKind.other);
      // Filter by kind through the stream's first emission.
      final stream = gi<DocumentsService>().watchAll(kind: kind);
      final all = await stream.first;
      final q = (input['query'] as String?)?.toLowerCase() ?? '';
      final matched = all.where((d) => d.title.toLowerCase().contains(q)).toList();
      return Success(<String, Object?>{
        'documents': matched
            .map((d) => {
                  'id': d.id,
                  'title': d.title,
                  'kind': d.kind.name,
                  'expires_at': d.expiresAt?.toIso8601String(),
                })
            .toList(),
      });
    },
  ));

  // Document share — execute, requires consent.
  registry.register(Tool(
    id: 'documents.share',
    description: 'Prepare a time-limited shareable copy of a document.',
    inputKeys: const ['document_id'],
    sideEffects: SideEffects.execute,
    needsConsent: ConsentPurpose.shareDocument,
    handler: (input) async {
      final id = (input['document_id'] as String?)?.trim();
      if (id == null || id.isEmpty) {
        return Failure_(const Failure(FailureKind.precondition, 'Document id missing.'));
      }
      final res = await gi<DocumentsService>().prepareShare(id);
      return res.mapSuccess<Map<String, Object?>>((uri) => {'uri': uri.toString()});
    },
  ));

  // Message resolve contact — read.
  registry.register(Tool(
    id: 'messages.resolve_contact',
    description: 'Resolve a recipient string to a contact.',
    inputKeys: const ['recipient_query'],
    sideEffects: SideEffects.read,
    handler: (input) async {
      final q = (input['recipient_query'] as String?)?.trim();
      if (q == null || q.isEmpty) {
        return Failure_(const Failure(FailureKind.precondition, 'Who should I send this to?'));
      }
      final matches = await gi<ContactsService>().search(q, limit: 5);
      if (matches.isEmpty) {
        return Failure_(Failure(FailureKind.notFound, 'No contact named "$q".'));
      }
      if (matches.length > 1) {
        return Failure_(Failure(FailureKind.ambiguous, 'Several contacts match "$q".'));
      }
      return Success(<String, Object?>{
        'contact_id': matches.first.id,
        'display_name': matches.first.displayName,
      });
    },
  ));

  // Message draft — compose.
  registry.register(Tool(
    id: 'messages.draft',
    description: 'Draft a message body from a hint. User reviews.',
    inputKeys: const ['body_hint', 'contact_id', 'channel', 'tone'],
    sideEffects: SideEffects.compose,
    handler: (input) async {
      final hint = (input['body_hint'] as String?)?.trim() ?? '';
      // In MVP we return the hint as-is; the M-tier drafter is added in phase 2.
      final draftBody = hint.isEmpty ? '' : hint;
      return Success(<String, Object?>{'body': draftBody});
    },
  ));

  // Message handoff — execute.
  registry.register(Tool(
    id: 'messages.handoff',
    description: 'Hand off a drafted message to the target app via intent.',
    inputKeys: const ['contact_id', 'channel', 'body'],
    sideEffects: SideEffects.execute,
    handler: (input) async {
      final channelName = input['channel'] as String?;
      final channel = channelName == null
          ? Channel.whatsapp
          : Channel.values.firstWhere((c) => c.name == channelName, orElse: () => Channel.whatsapp);
      final contactId = input['contact_id'] as String?;
      if (contactId == null) {
        return Failure_(const Failure(FailureKind.precondition, 'Contact missing.'));
      }
      final contact = await gi<ContactsService>().get(contactId);
      if (contact == null) {
        return Failure_(const Failure(FailureKind.notFound, 'That contact no longer exists.'));
      }
      final body = (input['body'] as String?) ?? '';
      final draftRes = await gi<MessagesService>().draft(to: contact, channel: channel, body: body);
      return draftRes.flatMapAsync<Map<String, Object?>>((draft) async {
        final r = await gi<MessagesService>().handoff(draft);
        return r.mapSuccess<Map<String, Object?>>((d) => {
              'draft_id': d.draftId,
              'method': d.method,
              'at': d.handoffAt.toIso8601String(),
            });
      });
    },
  ));

  // Open app — execute.
  registry.register(Tool(
    id: 'device.open_app',
    description: 'Launch an app on the device by its package name.',
    inputKeys: const ['package'],
    sideEffects: SideEffects.execute,
    handler: (input) async {
      final pkg = (input['package'] as String?)?.trim();
      if (pkg == null || pkg.isEmpty) {
        return Failure_(const Failure(FailureKind.precondition, 'Which app?'));
      }
      final res = await LauncherIntent.openApp(pkg);
      return res.mapSuccess<Map<String, Object?>>((_) => {'opened': pkg});
    },
  ));

  // Expense record — execute (persists a financial record after approval).
  registry.register(Tool(
    id: 'expenses.record',
    description: 'Record a user-entered expense.',
    inputKeys: const ['amount_paise', 'merchant', 'category'],
    sideEffects: SideEffects.execute,
    handler: (input) async {
      final amount = input['amount_paise'] as int?;
      if (amount == null || amount <= 0) {
        return Failure_(const Failure(FailureKind.precondition, 'Amount is missing.'));
      }
      final res = await gi<ExpensesService>().record(Expense(
        id: '',
        amountPaise: amount,
        currency: 'INR',
        merchant: input['merchant'] as String?,
        category: input['category'] as String?,
        occurredAt: DateTime.now(),
        source: ExpenseSource.manual,
        status: ExpenseStatus.confirmed,
      ));
      return res.mapSuccess<Map<String, Object?>>((e) => {'expense_id': e.id});
    },
  ));

  // Learning next — read.
  registry.register(Tool(
    id: 'learning.next',
    description: 'Get the next study session recommendation.',
    inputKeys: const [],
    sideEffects: SideEffects.read,
    handler: (input) async {
      final next = await gi<LearningService>().nextSession();
      if (next == null) {
        return Success(<String, Object?>{'next': null});
      }
      return Success(<String, Object?>{
        'id': next.id,
        'title': next.title,
        'resume_hint': next.resumeHint,
      });
    },
  ));

  // Travel plan — execute (persists a trip shell after approval).
  registry.register(Tool(
    id: 'travel.plan',
    description: 'Create a trip shell for a destination.',
    inputKeys: const ['destination_query'],
    sideEffects: SideEffects.execute,
    handler: (input) async {
      final dest = (input['destination_query'] as String?)?.trim();
      if (dest == null || dest.isEmpty) {
        return Failure_(const Failure(FailureKind.precondition, 'Which destination?'));
      }
      final res = await gi<TravelService>().createTrip(Trip(
        id: '',
        title: 'Trip to $dest',
        destination: dest,
        status: TripStatus.planning,
      ));
      return res.mapSuccess<Map<String, Object?>>((t) => {'trip_id': t.id});
    },
  ));

  // Summarise inbox — read (LLM-backed in phase 2; MVP counts unread).
  registry.register(Tool(
    id: 'messages.summarise',
    description: 'Produce a short summary of recent messages.',
    inputKeys: const ['since_hours'],
    sideEffects: SideEffects.read,
    handler: (input) async {
      final all = await gi<MessagesService>().watchInbox(limit: 100).first;
      final cut = DateTime.now().subtract(
          Duration(hours: (input['since_hours'] as int?) ?? 24));
      final recent = all.where((m) => m.receivedAt.isAfter(cut)).toList();
      return Success(<String, Object?>{
        'count': recent.length,
        'sample_uris': recent.take(5).map((m) => 'plos://messages/${m.id}').toList(),
      });
    },
  ));
}
