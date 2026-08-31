import 'dart:math';

/// ULID generator — 26-char Crockford Base32, time-ordered.
///
/// We use ULIDs for every primary key so ordering is preserved and IDs are
/// URL-safe. `Ulid.now()` is monotonic within a single isolate.
class Ulid {
  Ulid._();

  static const _alphabet = '0123456789ABCDEFGHJKMNPQRSTVWXYZ';
  static final _rand = Random.secure();

  static int _lastMs = 0;
  static final List<int> _lastRand = List<int>.filled(10, 0);

  /// Generate a new ULID at [DateTime.now].
  static String now() => atMillis(DateTime.now().millisecondsSinceEpoch);

  /// Generate a ULID at the given epoch millis. Monotonic: consecutive calls
  /// with the same [ms] produce lexicographically increasing IDs.
  static String atMillis(int ms) {
    // 48-bit time (10 chars), 80-bit randomness (16 chars).
    final buf = StringBuffer();

    // Encode time.
    var t = ms;
    final tChars = List<String>.filled(10, '0');
    for (var i = 9; i >= 0; i--) {
      tChars[i] = _alphabet[t & 0x1F];
      t >>= 5;
    }
    for (final c in tChars) {
      buf.write(c);
    }

    // Randomness: 10 bytes. Monotonic within same ms.
    final rand = List<int>.filled(10, 0);
    if (ms == _lastMs) {
      // Increment last randomness by 1.
      var carry = 1;
      for (var i = 9; i >= 0 && carry > 0; i--) {
        final sum = _lastRand[i] + carry;
        rand[i] = sum & 0xFF;
        carry = sum >> 8;
      }
      for (var i = 0; i < 10 - 10; i++) {
        rand[i] = _lastRand[i];
      }
      // If carry overflowed, fall back to fresh random.
      if (carry > 0) {
        for (var i = 0; i < 10; i++) {
          rand[i] = _rand.nextInt(256);
        }
      }
    } else {
      for (var i = 0; i < 10; i++) {
        rand[i] = _rand.nextInt(256);
      }
    }

    _lastMs = ms;
    for (var i = 0; i < 10; i++) {
      _lastRand[i] = rand[i];
    }

    // Encode 80 bits as 16 Crockford Base32 chars.
    // Concatenate bytes into a big int, then peel off 5-bit groups.
    var big = BigInt.zero;
    for (final b in rand) {
      big = (big << 8) | BigInt.from(b);
    }
    final rChars = List<String>.filled(16, '0');
    for (var i = 15; i >= 0; i--) {
      rChars[i] = _alphabet[(big & BigInt.from(0x1F)).toInt()];
      big = big >> 5;
    }
    for (final c in rChars) {
      buf.write(c);
    }
    return buf.toString();
  }

  /// Extract the millisecond timestamp encoded in a ULID.
  static int millisFrom(String ulid) {
    if (ulid.length != 26) {
      throw ArgumentError.value(ulid, 'ulid', 'Must be 26 chars');
    }
    var t = 0;
    for (var i = 0; i < 10; i++) {
      final v = _alphabet.indexOf(ulid[i]);
      if (v < 0) throw ArgumentError.value(ulid, 'ulid', 'Bad char at $i');
      t = (t << 5) | v;
    }
    return t;
  }
}
