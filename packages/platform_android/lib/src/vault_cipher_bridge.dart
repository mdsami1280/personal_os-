import 'dart:typed_data';

import 'package:core_kernel/core_kernel.dart';
import 'package:data_sqlcipher/data_sqlcipher.dart';
import 'package:flutter/services.dart';

/// [VaultCipher] backed by Jetpack Security's EncryptedFile on Android.
class AndroidVaultCipher implements VaultCipher {
  static const _ch = MethodChannel('plos/vault_cipher');

  @override
  Future<ActionResult<void>> encryptToFile(String absPath, Uint8List plaintext) async {
    try {
      await _ch.invokeMethod<void>('encrypt', {
        'path': absPath,
        'bytes': plaintext,
      });
      return const Success(null);
    } on PlatformException catch (e) {
      return Failure_(Failure(FailureKind.crypto, 'Could not encrypt document.', cause: e));
    }
  }

  @override
  Future<ActionResult<Uint8List>> decryptFromFile(String absPath) async {
    try {
      final r = await _ch.invokeMethod<Uint8List>('decrypt', {'path': absPath});
      if (r == null) return Failure_(const Failure(FailureKind.crypto, 'Decrypt returned null.'));
      return Success(r);
    } on PlatformException catch (e) {
      return Failure_(Failure(FailureKind.crypto, 'Could not decrypt document.', cause: e));
    }
  }
}
