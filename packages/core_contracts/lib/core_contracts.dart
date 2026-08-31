/// Public interfaces and value types for every domain service.
///
/// Nothing in this package has a concrete implementation. Implementations
/// live in `data_*`, `domain_*`, or `platform_*` packages and are wired in
/// `apps/app/lib/di`.
library core_contracts;

export 'src/models/audit_entry.dart';
export 'src/models/consent.dart';
export 'src/models/contact.dart';
export 'src/models/document.dart';
export 'src/models/event.dart';
export 'src/models/expense.dart';
export 'src/models/goal.dart';
export 'src/models/graph.dart';
export 'src/models/learning.dart';
export 'src/models/memory.dart';
export 'src/models/message.dart';
export 'src/models/notification.dart';
export 'src/models/task.dart';
export 'src/models/travel.dart';

export 'src/services/audit_service.dart';
export 'src/services/biometric_service.dart';
export 'src/services/consent_service.dart';
export 'src/services/contacts_service.dart';
export 'src/services/documents_service.dart';
export 'src/services/embedding_service.dart';
export 'src/services/events_service.dart';
export 'src/services/expenses_service.dart';
export 'src/services/goals_service.dart';
export 'src/services/graph_service.dart';
export 'src/services/keystore_service.dart';
export 'src/services/learning_service.dart';
export 'src/services/llm_service.dart';
export 'src/services/memory_service.dart';
export 'src/services/messages_service.dart';
export 'src/services/notification_listener_service.dart';
export 'src/services/notifications_service.dart';
export 'src/services/ocr_service.dart';
export 'src/services/stt_service.dart';
export 'src/services/tasks_service.dart';
export 'src/services/travel_service.dart';
