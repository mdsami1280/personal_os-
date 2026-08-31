import 'package:core_kernel/core_kernel.dart';

import '../models/contact.dart';
import '../models/message.dart';

abstract class MessagesService {
  Stream<List<Message>> watchThread(String threadKey);
  Stream<List<Message>> watchInbox({Channel? channel, int limit = 50});
  Future<Message?> get(String id);

  Future<ActionResult<MessageDraft>> draft({
    required Contact to,
    required Channel channel,
    required String body,
    String? subject,
  });

  /// Hand off to the target app. Never claims Sent success; success is
  /// observed via the intake path (§3.2).
  Future<ActionResult<MessageDispatch>> handoff(MessageDraft draft);

  /// Record an inbound message. Used by intake adapters.
  Future<ActionResult<Message>> ingest(Message m);
}
