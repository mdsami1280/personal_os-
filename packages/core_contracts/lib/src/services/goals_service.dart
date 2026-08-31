import 'package:core_kernel/core_kernel.dart';

import '../models/goal.dart';

abstract class GoalsService {
  Stream<List<Goal>> watchActive();
  Future<Goal?> get(String id);
  Future<List<Milestone>> milestonesOf(String goalId);
  Future<ActionResult<Goal>> create(Goal g);
  Future<ActionResult<Goal>> update(Goal g);
  Future<ActionResult<Milestone>> addMilestone(Milestone m);
  Future<ActionResult<Milestone>> updateMilestone(Milestone m);

  /// The daily recommender: what's the next best step across all active goals.
  Future<List<GoalRecommendation>> recommendationsForToday();
}

class GoalRecommendation {
  const GoalRecommendation({
    required this.goalId,
    required this.milestoneId,
    required this.rationale,
    required this.estMinutes,
  });

  final String goalId;
  final String? milestoneId;
  final String rationale;
  final int estMinutes;
}
