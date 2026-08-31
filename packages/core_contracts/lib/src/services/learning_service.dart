import 'package:core_kernel/core_kernel.dart';

import '../models/learning.dart';

abstract class LearningService {
  Stream<List<LearningItem>> watchActive();
  Future<LearningItem?> get(String id);
  Future<ActionResult<LearningItem>> add(LearningItem item);
  Future<ActionResult<LearningItem>> updateProgress(String id, {required int newPct, String? resumeHint});
  Future<LearningItem?> nextSession();
}
