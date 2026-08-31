import 'package:core_kernel/core_kernel.dart';

import '../models/contact.dart';

abstract class ContactsService {
  Future<Contact?> get(String id);
  Future<List<Contact>> search(String query, {int limit = 10});
  Future<ActionResult<Contact>> upsert(Contact c);

  /// Import from device contacts (requires READ_CONTACTS). Merges into local
  /// contacts using phone/email as identity, preserving user overrides.
  Future<ActionResult<int>> importFromDevice();
}
