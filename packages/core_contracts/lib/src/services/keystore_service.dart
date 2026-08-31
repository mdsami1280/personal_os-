import 'dart:typed_data';

import 'package:core_kernel/core_kernel.dart';

/// Wrapper around Android Keystore. All keys are hardware-backed where the
/// device supports StrongBox.
abstract class KeystoreService {
  /// Ensure the master key exists, generating it if not. The key is
  /// biometric-bound.
  Future<ActionResult<void>> ensureMasterKey();

  /// Unwrap a wrapped secret using the master key.
  Future<ActionResult<Uint8List>> unwrap(Uint8List wrapped);

  /// Wrap a plaintext secret with the master key.
  Future<ActionResult<Uint8List>> wrap(Uint8List plaintext);

  /// Derive or fetch the SQLCipher database key. Cached in-process only.
  Future<ActionResult<Uint8List>> databaseKey();

  /// Derive or fetch the vault master key.
  Future<ActionResult<Uint8List>> vaultKey();

  Future<ActionResult<void>> rotateDatabaseKey();
  Future<ActionResult<void>> rotateVaultKey();
}
