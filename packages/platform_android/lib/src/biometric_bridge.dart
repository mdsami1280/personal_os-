import 'package:core_contracts/core_contracts.dart';
import 'package:core_kernel/core_kernel.dart';
import 'package:flutter/services.dart';

class AndroidBiometricService implements BiometricService {
  static const _ch = MethodChannel('plos/biometric');

  @override
  Future<BiometricCapability> capability() async {
    try {
      final r = await _ch.invokeMapMethod<String, Object?>('capability');
      final strengthName = (r?['strength'] as String?) ?? 'none';
      final hasStrongBox = (r?['strongbox'] as bool?) ?? false;
      return BiometricCapability(
        strength: BiometricStrength.values.firstWhere(
          (s) => s.name == strengthName,
          orElse: () => BiometricStrength.none,
        ),
        hasStrongBox: hasStrongBox,
      );
    } on PlatformException {
      return const BiometricCapability(strength: BiometricStrength.none, hasStrongBox: false);
    }
  }

  @override
  Future<ActionResult<bool>> authenticate({
    required String purpose,
    bool allowDeviceCredential = true,
  }) async {
    try {
      final ok = await _ch.invokeMethod<bool>('authenticate', {
        'purpose': purpose,
        'allowDeviceCredential': allowDeviceCredential,
      });
      if (ok == true) return const Success(true);
      return Failure_(const Failure(FailureKind.crypto, 'Authentication was declined or failed.'));
    } on PlatformException catch (e) {
      return Failure_(Failure(FailureKind.crypto, 'Biometric prompt could not run.', cause: e));
    }
  }
}
