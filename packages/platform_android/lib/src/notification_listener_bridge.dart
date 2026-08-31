import 'package:core_contracts/core_contracts.dart';
import 'package:core_kernel/core_kernel.dart';
import 'package:flutter/services.dart';

class AndroidNotificationListenerBridge implements NotificationListenerBridge {
  static const _method = MethodChannel('plos/notification_listener');
  static const _events = EventChannel('plos/notification_listener/events');

  @override
  Stream<IncomingNotification> stream() => _events
      .receiveBroadcastStream()
      .map((raw) {
        final m = (raw as Map).cast<String, Object?>();
        return IncomingNotification(
          id: Ulid.now(),
          package: m['package'] as String? ?? 'unknown',
          title: m['title'] as String?,
          content: m['content'] as String?,
          postedAt: DateTime.fromMillisecondsSinceEpoch(
              (m['posted_at'] as int?) ?? DateTime.now().millisecondsSinceEpoch),
          rawHash: (m['raw_hash'] as String?) ?? _fallbackHash(m),
        );
      });

  @override
  Future<bool> isEnabled() async {
    try {
      final r = await _method.invokeMethod<bool>('isEnabled');
      return r ?? false;
    } on PlatformException {
      return false;
    }
  }

  @override
  Future<void> openSettings() async {
    try {
      await _method.invokeMethod<void>('openSettings');
    } on PlatformException {
      // Ignore — UI shows a fallback banner.
    }
  }

  static String _fallbackHash(Map<String, Object?> m) {
    final s = '${m['package']}|${m['title']}|${m['content']}|${m['posted_at']}';
    var h = 0;
    for (final c in s.codeUnits) {
      h = ((h << 5) - h + c) & 0xffffffff;
    }
    return h.toRadixString(16);
  }
}
