import 'package:core_kernel/core_kernel.dart';

import '../models/consent.dart';

abstract class ConsentService {
  Future<ConsentRecord?> currentGrant(String purpose, {String? scope});
  Future<bool> isGranted(String purpose, {String? scope});
  Future<ActionResult<ConsentRecord>> grant({
    required String purpose,
    String? scope,
    Duration? ttl,
    String? detail,
  });
  Future<ActionResult<void>> revoke(String purpose, {String? scope});
  Stream<List<ConsentRecord>> watchAll();
}
