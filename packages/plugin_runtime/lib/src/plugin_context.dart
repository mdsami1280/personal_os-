import 'package:core_contracts/core_contracts.dart';

/// Handed to a plugin's `register` entrypoint. Exposes only capability-scoped
/// facades — plugins have no access to raw DAOs, Keystore, or platform
/// channels. Cross-boundary calls are proxied through this context so
/// the audit interceptor can attribute them to `plugin:<id>`.
class PluginContext {
  PluginContext({
    required this.pluginId,
    required this.memory,
    required this.tasks,
    required this.goals,
    required this.learning,
    required this.notifications,
  });

  final String pluginId;
  final MemoryService memory;
  final TasksService tasks;
  final GoalsService goals;
  final LearningService learning;
  final NotificationsService notifications;
}
