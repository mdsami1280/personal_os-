import 'package:core_kernel/core_kernel.dart';

enum BiometricStrength { none, weak, strong }

class BiometricCapability {
  const BiometricCapability({required this.strength, required this.hasStrongBox});
  final BiometricStrength strength;
  final bool hasStrongBox;
}

abstract class BiometricService {
  Future<BiometricCapability> capability();

  /// Prompt the user. Returns Success(true) if authenticated, Failure otherwise.
  /// [purpose] is the plain-language reason shown on the system prompt.
  Future<ActionResult<bool>> authenticate({required String purpose, bool allowDeviceCredential = true});
}
