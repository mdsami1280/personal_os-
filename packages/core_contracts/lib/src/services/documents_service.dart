import 'dart:typed_data';

import 'package:core_kernel/core_kernel.dart';

import '../models/document.dart';

abstract class DocumentsService {
  Stream<List<VaultDocument>> watchAll({DocumentKind? kind});
  Stream<List<VaultDocument>> watchExpiringWithin(Duration horizon);
  Future<VaultDocument?> get(String id);

  /// Store an encrypted document into the vault.
  Future<ActionResult<VaultDocument>> add({
    required DocumentKind kind,
    required String title,
    required String mime,
    required Uint8List bytes,
    Map<String, Object?> metadata = const {},
    List<String> tags = const [],
    DateTime? expiresAt,
  });

  /// Read decrypted bytes. Requires a fresh biometric prompt.
  Future<ActionResult<Uint8List>> read(String id);

  /// Prepare an ephemeral share URI. Emits a Failure(consentRequired) unless
  /// a matching ConsentRecord is present.
  Future<ActionResult<Uri>> prepareShare(String id, {Duration ttl = const Duration(minutes: 10)});

  Future<ActionResult<void>> delete(String id);
}
