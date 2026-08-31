import 'package:core_contracts/core_contracts.dart';
import 'package:core_kernel/core_kernel.dart';
import 'package:data_sqlcipher/data_sqlcipher.dart';
import 'package:flutter/services.dart';

/// Outbound adapter that hands drafts off to the target app via Android intents.
/// Never claims sent success — the DAO records PENDING_USER until intake sees
/// the outgoing message.
class IntentMessageOutbound implements MessageOutbound {
  static const _ch = MethodChannel('plos/intents');

  @override
  Future<ActionResult<MessageDispatch>> handoff(MessageDraft draft) async {
    switch (draft.channel) {
      case Channel.whatsapp:
        final phone = draft.to.phones.isNotEmpty ? draft.to.phones.first : null;
        if (phone == null) {
          return Failure_(const Failure(FailureKind.precondition,
              'That contact has no phone number saved.'));
        }
        try {
          await _ch.invokeMethod<void>('openWhatsApp', {
            'phone': phone.replaceAll(RegExp(r'[^0-9]'), ''),
            'body': draft.body,
          });
        } on PlatformException catch (e) {
          return Failure_(Failure(FailureKind.notFound,
              'WhatsApp is not installed or refused to open.',
              cause: e));
        }
      case Channel.sms:
        final phone = draft.to.phones.isNotEmpty ? draft.to.phones.first : null;
        if (phone == null) {
          return Failure_(const Failure(FailureKind.precondition,
              'That contact has no phone number.'));
        }
        try {
          await _ch.invokeMethod<void>('openSms', {
            'phone': phone,
            'body': draft.body,
          });
        } on PlatformException catch (e) {
          return Failure_(Failure(FailureKind.platform, 'Could not open SMS.', cause: e));
        }
      case Channel.email:
        final email = draft.to.emails.isNotEmpty ? draft.to.emails.first : null;
        if (email == null) {
          return Failure_(const Failure(FailureKind.precondition,
              'That contact has no email saved.'));
        }
        try {
          await _ch.invokeMethod<void>('openEmail', {
            'to': email,
            'subject': draft.subject ?? '',
            'body': draft.body,
          });
        } on PlatformException catch (e) {
          return Failure_(Failure(FailureKind.platform, 'Could not open email.', cause: e));
        }
      case Channel.telegram:
      case Channel.voice:
        return Failure_(const Failure(FailureKind.precondition,
            'Not implemented in this build.'));
    }
    return Success(
      MessageDispatch(
        draftId: draft.id,
        channel: draft.channel,
        handoffAt: DateTime.now(),
        method: 'intent',
      ),
    );
  }
}

/// Open a UPI payment intent. Never completes the payment.
class UpiIntent {
  static const _ch = MethodChannel('plos/intents');

  static Future<ActionResult<void>> pay({
    required String payeeVpa,
    required int amountPaise,
    String? note,
  }) async {
    try {
      await _ch.invokeMethod<void>('openUpi', {
        'pa': payeeVpa,
        'am': (amountPaise / 100).toStringAsFixed(2),
        'tn': note ?? '',
      });
      return const Success(null);
    } on PlatformException catch (e) {
      return Failure_(Failure(FailureKind.notFound, 'No UPI app registered.', cause: e));
    }
  }
}

class LauncherIntent {
  static const _ch = MethodChannel('plos/intents');
  static Future<ActionResult<void>> openApp(String packageName) async {
    try {
      final ok = await _ch.invokeMethod<bool>('openApp', {'pkg': packageName});
      if (ok == true) return const Success(null);
      return Failure_(Failure(FailureKind.notFound, 'That app is not installed.'));
    } on PlatformException catch (e) {
      return Failure_(Failure(FailureKind.platform, 'Could not open app.', cause: e));
    }
  }
}
