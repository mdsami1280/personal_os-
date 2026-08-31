/// Domain layer for domain_notifications.
///
/// This package exists so cross-cutting domain logic (planners, heuristics,
/// aggregation) can live outside the DAOs without leaking into UI or data
/// layers. The MVP scaffold delegates to DAO implementations that satisfy
/// the same contract; add planner classes here as the module grows.
library domain_notifications;

export 'package:core_contracts/core_contracts.dart';
