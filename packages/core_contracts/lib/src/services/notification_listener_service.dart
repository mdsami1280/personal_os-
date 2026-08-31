import '../models/notification.dart';

/// Bridge to Android's NotificationListenerService. Emits raw notification
/// events; the intake pipeline classifies and dispatches them.
abstract class NotificationListenerBridge {
  Stream<IncomingNotification> stream();
  Future<bool> isEnabled();
  Future<void> openSettings();
}
