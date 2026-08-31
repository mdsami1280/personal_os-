import 'dart:typed_data';

import 'package:core_contracts/core_contracts.dart';
import 'package:core_kernel/core_kernel.dart';
import 'package:flutter/services.dart';

/// Bridges to Kotlin `KeystoreBridge` under `com.samyak.plos`.
/// The Kotlin side uses AndroidKeystore + StrongBox where available.
class AndroidKeystoreService implements KeystoreService {
  static const _ch = MethodChannel('plos/keystore');

  Uint8List? _dbKeyCached;
  Uint8List? _vaultKeyCached;

  @override
  Future<ActionResult<void>> ensureMasterKey() async {
    try {
      await _ch.invokeMethod<void>('ensureMasterKey');
      return const Success(null);
    } on PlatformException catch (e) {
      return Failure_(Failure(FailureKind.crypto, 'Could not initialise secure storage.', cause: e));
    }
  }

  @override
  Future<ActionResult<Uint8List>> databaseKey() async {
    if (_dbKeyCached != null) return Success(_dbKeyCached!);
    try {
      final r = await _ch.invokeMethod<Uint8List>('databaseKey');
      if (r == null || r.length != 32) {
        return Failure_(const Failure(FailureKind.crypto, 'Bad DB key material.'));
      }
      _dbKeyCached = r;
      return Success(r);
    } on PlatformException catch (e) {
      return Failure_(Failure(FailureKind.crypto, 'Database key unavailable.', cause: e));
    }
  }

  @override
  Future<ActionResult<Uint8List>> vaultKey() async {
    if (_vaultKeyCached != null) return Success(_vaultKeyCached!);
    try {
      final r = await _ch.invokeMethod<Uint8List>('vaultKey');
      if (r == null || r.length != 32) {
        return Failure_(const Failure(FailureKind.crypto, 'Bad vault key material.'));
      }
      _vaultKeyCached = r;
      return Success(r);
    } on PlatformException catch (e) {
      return Failure_(Failure(FailureKind.crypto, 'Vault key unavailable.', cause: e));
    }
  }

  @override
  Future<ActionResult<Uint8List>> unwrap(Uint8List wrapped) async {
    try {
      final r = await _ch.invokeMethod<Uint8List>('unwrap', {'wrapped': wrapped});
      if (r == null) return Failure_(const Failure(FailureKind.crypto, 'Unwrap returned null.'));
      return Success(r);
    } on PlatformException catch (e) {
      return Failure_(Failure(FailureKind.crypto, 'Could not unwrap secret.', cause: e));
    }
  }

  @override
  Future<ActionResult<Uint8List>> wrap(Uint8List plaintext) async {
    try {
      final r = await _ch.invokeMethod<Uint8List>('wrap', {'plaintext': plaintext});
      if (r == null) return Failure_(const Failure(FailureKind.crypto, 'Wrap returned null.'));
      return Success(r);
    } on PlatformException catch (e) {
      return Failure_(Failure(FailureKind.crypto, 'Could not wrap secret.', cause: e));
    }
  }

  @override
  Future<ActionResult<void>> rotateDatabaseKey() async {
    try {
      await _ch.invokeMethod<void>('rotateDatabaseKey');
      _dbKeyCached = null;
      return const Success(null);
    } on PlatformException catch (e) {
      return Failure_(Failure(FailureKind.crypto, 'Database key rotation failed.', cause: e));
    }
  }

  @override
  Future<ActionResult<void>> rotateVaultKey() async {
    try {
      await _ch.invokeMethod<void>('rotateVaultKey');
      _vaultKeyCached = null;
      return const Success(null);
    } on PlatformException catch (e) {
      return Failure_(Failure(FailureKind.crypto, 'Vault key rotation failed.', cause: e));
    }
  }
}
