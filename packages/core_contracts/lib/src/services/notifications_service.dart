import 'package:core_kernel/core_kernel.dart';

import '../models/notification.dart';

abstract class NotificationsService {
  Stream<List<IncomingNotification>> watchRecent({int limit = 100});
  Future<ActionResult<IncomingNotification>> record(IncomingNotification n);
  Future<List<IncomingNotification>> importantOvernight();
}
