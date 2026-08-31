import '../models/audit_entry.dart';

abstract class AuditService {
  Future<void> write(AuditEntry entry);
  Stream<List<AuditEntry>> watchRecent({int limit = 200});
  Future<List<AuditEntry>> forRef(String refId);
  Future<List<AuditEntry>> forRange(DateTime from, DateTime to);
}
