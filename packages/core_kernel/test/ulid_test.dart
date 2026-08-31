import 'package:core_kernel/core_kernel.dart';
import 'package:test/test.dart';

void main() {
  group('Ulid', () {
    test('is 26 chars and Crockford Base32', () {
      final id = Ulid.now();
      expect(id.length, 26);
      expect(RegExp(r'^[0-9A-HJKMNPQRSTVWXYZ]{26}$').hasMatch(id), isTrue);
    });

    test('is monotonic within one millisecond', () {
      const ms = 1893456000000; // some fixed epoch ms
      final a = Ulid.atMillis(ms);
      final b = Ulid.atMillis(ms);
      expect(b.compareTo(a), greaterThan(0));
    });

    test('roundtrips timestamp', () {
      const ms = 1893456000000;
      final id = Ulid.atMillis(ms);
      expect(Ulid.millisFrom(id), ms);
    });
  });

  group('ActionResult', () {
    test('Success.value returns data', () {
      const r = Success<int>(42);
      expect(r.value, 42);
      expect(r.isSuccess, isTrue);
    });

    test('Failure_.value throws', () {
      final r = Failure_<int>(const Failure(FailureKind.notFound, 'nope'));
      expect(() => r.value, throwsStateError);
    });
  });
}
