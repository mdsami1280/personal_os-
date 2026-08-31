import 'package:core_kernel/core_kernel.dart';

import '../models/memory.dart';

abstract class MemoryService {
  Future<List<MemoryHit>> retrieve(MemoryQuery q);
  Future<ActionResult<MemoryEntry>> record(MemoryEntry entry);
  Future<ActionResult<void>> forget(String id);
  Future<MemoryEntry?> get(String id);
  Stream<MemoryEntry> watchByTag(String tag);
}
