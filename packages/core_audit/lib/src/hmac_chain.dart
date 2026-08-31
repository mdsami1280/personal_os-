import 'dart:convert';

import 'package:crypto/crypto.dart';

/// Rolling HMAC-chain over a sequence of serialised audit entries. Used by
/// the weekly compaction job: given `previousMac`, updating with a new entry
/// yields a new MAC. Any tampering with a middle entry breaks the chain.
class HmacChain {
  HmacChain({required List<int> key}) : _hmac = Hmac(sha256, key);
  final Hmac _hmac;
  List<int> _mac = List<int>.filled(32, 0);

  List<int> get mac => List<int>.unmodifiable(_mac);
  String get macHex => _mac.map((b) => b.toRadixString(16).padLeft(2, '0')).join();

  void seed(List<int> seed) {
    _mac = List<int>.from(seed);
  }

  void update(Map<String, Object?> entry) {
    final payload = utf8.encode('${_hexOf(_mac)}|${jsonEncode(entry)}');
    _mac = _hmac.convert(payload).bytes;
  }

  static String _hexOf(List<int> b) =>
      b.map((x) => x.toRadixString(16).padLeft(2, '0')).join();
}
