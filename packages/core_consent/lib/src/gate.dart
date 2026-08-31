import 'package:core_contracts/core_contracts.dart';
import 'package:core_kernel/core_kernel.dart';

/// Wrapping helper: call [ConsentGate.checked] to run a block only if the
/// corresponding consent is granted, otherwise return Failure(consentRequired).
class ConsentGate {
  ConsentGate(this._consent);
  final ConsentService _consent;

  Future<ActionResult<T>> checked<T>({
    required String purpose,
    String? scope,
    required Future<ActionResult<T>> Function() body,
  }) async {
    final ok = await _consent.isGranted(purpose, scope: scope);
    if (!ok) {
      return Failure_(Failure(
        FailureKind.consentRequired,
        'This action needs your permission: $purpose.',
      ));
    }
    return body();
  }
}
