import 'dart:convert';

import 'package:crypto/crypto.dart';

/// Stable hash of an inbound event used for deduplication across intake paths.
/// Same message via SMS and via NotificationListener must produce the same
/// raw_hash so it is stored once.
String rawHash({
  required String channel,
  required String sender,
  required String body,
  required int postedAtMs,
}) {
  // Round the timestamp to the nearest 5 seconds to absorb tiny clock skew
  // between intake sources.
  final t = (postedAtMs / 5000).round() * 5000;
  final key = '$channel|$sender|${body.trim()}|$t';
  return sha256.convert(utf8.encode(key)).toString();
}
