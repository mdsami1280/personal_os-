import 'package:ai_orchestration/ai_orchestration.dart';
import 'package:core_contracts/core_contracts.dart';
import 'package:core_events/core_events.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

/// The Riverpod provider tokens every UI package depends on. Their values are
/// injected by `apps/app` via `ProviderScope(overrides: ...)` at bootstrap.

final memoryServiceProvider = Provider<MemoryService>((_) => throw UnimplementedError());
final tasksServiceProvider = Provider<TasksService>((_) => throw UnimplementedError());
final eventsServiceProvider = Provider<EventsService>((_) => throw UnimplementedError());
final messagesServiceProvider = Provider<MessagesService>((_) => throw UnimplementedError());
final documentsServiceProvider = Provider<DocumentsService>((_) => throw UnimplementedError());
final expensesServiceProvider = Provider<ExpensesService>((_) => throw UnimplementedError());
final goalsServiceProvider = Provider<GoalsService>((_) => throw UnimplementedError());
final learningServiceProvider = Provider<LearningService>((_) => throw UnimplementedError());
final travelServiceProvider = Provider<TravelService>((_) => throw UnimplementedError());
final notificationsServiceProvider = Provider<NotificationsService>((_) => throw UnimplementedError());
final graphServiceProvider = Provider<GraphService>((_) => throw UnimplementedError());
final contactsServiceProvider = Provider<ContactsService>((_) => throw UnimplementedError());
final auditServiceProvider = Provider<AuditService>((_) => throw UnimplementedError());
final consentServiceProvider = Provider<ConsentService>((_) => throw UnimplementedError());
final biometricServiceProvider = Provider<BiometricService>((_) => throw UnimplementedError());
final notificationListenerProvider = Provider<NotificationListenerBridge>((_) => throw UnimplementedError());
final orchestratorProvider = Provider<Orchestrator>((_) => throw UnimplementedError());
final eventBusProvider = Provider<EventBus>((_) => throw UnimplementedError());
