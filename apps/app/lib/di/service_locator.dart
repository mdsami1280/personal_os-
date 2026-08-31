import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:get_it/get_it.dart';
import 'package:plos_providers/plos_providers.dart';

import 'package:ai_orchestration/ai_orchestration.dart';
import 'package:core_contracts/core_contracts.dart';
import 'package:core_events/core_events.dart';

/// Bridges GetIt (used inside services and the orchestrator) to Riverpod
/// (used by UI). GetIt owns the concrete implementations; Riverpod hands
/// them to the widget tree via overrides.
List<Override> locatorOverrides(GetIt gi) => [
      memoryServiceProvider.overrideWithValue(gi<MemoryService>()),
      tasksServiceProvider.overrideWithValue(gi<TasksService>()),
      eventsServiceProvider.overrideWithValue(gi<EventsService>()),
      messagesServiceProvider.overrideWithValue(gi<MessagesService>()),
      documentsServiceProvider.overrideWithValue(gi<DocumentsService>()),
      expensesServiceProvider.overrideWithValue(gi<ExpensesService>()),
      goalsServiceProvider.overrideWithValue(gi<GoalsService>()),
      learningServiceProvider.overrideWithValue(gi<LearningService>()),
      travelServiceProvider.overrideWithValue(gi<TravelService>()),
      notificationsServiceProvider.overrideWithValue(gi<NotificationsService>()),
      graphServiceProvider.overrideWithValue(gi<GraphService>()),
      contactsServiceProvider.overrideWithValue(gi<ContactsService>()),
      auditServiceProvider.overrideWithValue(gi<AuditService>()),
      consentServiceProvider.overrideWithValue(gi<ConsentService>()),
      biometricServiceProvider.overrideWithValue(gi<BiometricService>()),
      notificationListenerProvider.overrideWithValue(gi<NotificationListenerBridge>()),
      orchestratorProvider.overrideWithValue(gi<Orchestrator>()),
      eventBusProvider.overrideWithValue(gi<EventBus>()),
    ];
