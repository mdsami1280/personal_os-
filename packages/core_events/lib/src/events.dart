import 'package:core_contracts/core_contracts.dart';
import 'package:meta/meta.dart';

@immutable
abstract class DomainEvent {
  const DomainEvent(this.at);
  final DateTime at;
  bool get consequential; // whether the audit interceptor should record it
}

class MessageIngested extends DomainEvent {
  const MessageIngested(this.messageId, DateTime at) : super(at);
  final String messageId;
  @override
  bool get consequential => true;
}

class MessageHandedOff extends DomainEvent {
  const MessageHandedOff({
    required this.draftId,
    required this.channel,
    required DateTime at,
  }) : super(at);
  final String draftId;
  final Channel channel;
  @override
  bool get consequential => true;
}

class ExpenseInferred extends DomainEvent {
  const ExpenseInferred(this.expenseId, this.confidence, DateTime at) : super(at);
  final String expenseId;
  final double confidence;
  @override
  bool get consequential => true;
}

class TaskCreated extends DomainEvent {
  const TaskCreated(this.taskId, DateTime at) : super(at);
  final String taskId;
  @override
  bool get consequential => true;
}

class TaskCompleted extends DomainEvent {
  const TaskCompleted(this.taskId, DateTime at) : super(at);
  final String taskId;
  @override
  bool get consequential => true;
}

class DocumentAdded extends DomainEvent {
  const DocumentAdded(this.documentId, DateTime at) : super(at);
  final String documentId;
  @override
  bool get consequential => true;
}

class DocumentExpiryApproaching extends DomainEvent {
  const DocumentExpiryApproaching(this.documentId, this.daysLeft, DateTime at) : super(at);
  final String documentId;
  final int daysLeft;
  @override
  bool get consequential => false;
}

class ConsentGranted extends DomainEvent {
  const ConsentGranted(this.purpose, this.scope, DateTime at) : super(at);
  final String purpose;
  final String? scope;
  @override
  bool get consequential => true;
}

class ConsentRevoked extends DomainEvent {
  const ConsentRevoked(this.purpose, this.scope, DateTime at) : super(at);
  final String purpose;
  final String? scope;
  @override
  bool get consequential => true;
}

class MemoryWritten extends DomainEvent {
  const MemoryWritten(this.memoryId, DateTime at) : super(at);
  final String memoryId;
  @override
  bool get consequential => false;
}

class MemoryForgotten extends DomainEvent {
  const MemoryForgotten(this.memoryId, DateTime at) : super(at);
  final String memoryId;
  @override
  bool get consequential => true;
}

class NotificationCaptured extends DomainEvent {
  const NotificationCaptured(this.notificationId, this.package, DateTime at) : super(at);
  final String notificationId;
  final String package;
  @override
  bool get consequential => false;
}
