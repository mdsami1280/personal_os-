import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:core_contracts/core_contracts.dart';
import 'package:core_events/core_events.dart';
import 'package:core_kernel/core_kernel.dart';
import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';
import 'package:rxdart/rxdart.dart';
import 'package:sqflite_common/sqlite_api.dart' show ConflictAlgorithm;

import '../database.dart';

/// Documents DAO. Files are stored on disk under `filesDir/vault/<ulid>.bin`.
/// The bytes are encrypted with the vault key derived via [KeystoreService].
///
/// The concrete encryption is delegated to the platform bridge so we can call
/// Jetpack Security's EncryptedFile on Android (StreamingAEAD). This DAO calls
/// out via the [VaultCipher] port.
class DocumentsDao implements DocumentsService {
  DocumentsDao(this._db, this._cipher, this._consent, this._bus, {Clock clock = const SystemClock()}) : _clock = clock;

  final Db _db;
  final VaultCipher _cipher;
  final ConsentService _consent;
  final EventBus _bus;
  final Clock _clock;
  final BehaviorSubject<int> _bump = BehaviorSubject<int>.seeded(0);

  Future<Directory> _vaultDir() async {
    final root = await getApplicationDocumentsDirectory();
    final dir = Directory(p.join(root.path, 'vault'));
    if (!await dir.exists()) await dir.create(recursive: true);
    return dir;
  }

  @override
  Stream<List<VaultDocument>> watchAll({DocumentKind? kind}) => _bump.stream.asyncMap((_) async {
        final where = kind == null ? null : 'kind = ?';
        final args = kind == null ? null : [kind.name];
        final rows = await _db.raw.query('documents',
            where: where, whereArgs: args, orderBy: 'updated_at DESC');
        return rows.map(_row).toList();
      });

  @override
  Stream<List<VaultDocument>> watchExpiringWithin(Duration horizon) =>
      _bump.stream.asyncMap((_) async {
        final now = _clock.nowMs();
        final until = _clock.now().add(horizon).millisecondsSinceEpoch;
        final rows = await _db.raw.rawQuery(
          'SELECT * FROM documents WHERE expires_at IS NOT NULL '
          'AND expires_at >= ? AND expires_at <= ? ORDER BY expires_at ASC',
          [now, until],
        );
        return rows.map(_row).toList();
      });

  @override
  Future<VaultDocument?> get(String id) async {
    final rows = await _db.raw.query('documents', where: 'id = ?', whereArgs: [id], limit: 1);
    if (rows.isEmpty) return null;
    return _row(rows.first);
  }

  @override
  Future<ActionResult<VaultDocument>> add({
    required DocumentKind kind,
    required String title,
    required String mime,
    required Uint8List bytes,
    Map<String, Object?> metadata = const {},
    List<String> tags = const [],
    DateTime? expiresAt,
  }) async {
    final id = Ulid.now();
    final dir = await _vaultDir();
    final relPath = '$id.bin';
    final absPath = p.join(dir.path, relPath);
    final encryptRes = await _cipher.encryptToFile(absPath, bytes);
    if (encryptRes.isFailure) return Failure_((encryptRes as Failure_<void>).failure);

    final now = _clock.now();
    final doc = VaultDocument(
      id: id,
      kind: kind,
      title: title,
      filePath: relPath,
      mime: mime,
      sizeBytes: bytes.length,
      metadata: metadata,
      tags: tags,
      expiresAt: expiresAt,
      createdAt: now,
      updatedAt: now,
    );
    await _db.raw.insert(
      'documents',
      {
        'id': doc.id,
        'kind': doc.kind.name,
        'title': doc.title,
        'file_path': doc.filePath,
        'mime': doc.mime,
        'size_bytes': doc.sizeBytes,
        'ocr_text': doc.ocrText,
        'metadata': jsonEncode(doc.metadata),
        'tags': jsonEncode(doc.tags),
        'expires_at': doc.expiresAt?.millisecondsSinceEpoch,
        'created_at': doc.createdAt.millisecondsSinceEpoch,
        'updated_at': doc.updatedAt.millisecondsSinceEpoch,
      },
    );
    _bus.publish(DocumentAdded(id, now));
    _bump.add(_bump.value + 1);
    return Success(doc, evidence: [Evidence(sourceUri: 'plos://documents/$id', snippet: title)]);
  }

  @override
  Future<ActionResult<Uint8List>> read(String id) async {
    final doc = await get(id);
    if (doc == null) return Failure_(const Failure(FailureKind.notFound, 'That document is gone.'));
    final dir = await _vaultDir();
    final absPath = p.join(dir.path, doc.filePath);
    return _cipher.decryptFromFile(absPath);
  }

  @override
  Future<ActionResult<Uri>> prepareShare(String id, {Duration ttl = const Duration(minutes: 10)}) async {
    final ok = await _consent.isGranted(ConsentPurpose.shareDocument, scope: id);
    if (!ok) {
      return Failure_(const Failure(FailureKind.consentRequired, 'Sharing needs your permission.'));
    }
    final doc = await get(id);
    if (doc == null) return Failure_(const Failure(FailureKind.notFound, 'That document is gone.'));
    // Materialise a temp decrypted copy that expires at ttl. Handed to the
    // platform bridge via a file:// URI + FileProvider on Android.
    final dir = await getTemporaryDirectory();
    final tmp = File(p.join(dir.path, 'share_${Ulid.now()}.bin'));
    final bytes = await read(id);
    if (bytes.isFailure) return Failure_((bytes as Failure_<Uint8List>).failure);
    final data = (bytes as Success<Uint8List>).data;
    await tmp.writeAsBytes(data, flush: true);
    // Schedule auto-delete.
    Future<void>.delayed(ttl, () async {
      try {
        if (await tmp.exists()) await tmp.delete();
      } catch (_) {}
    });
    return Success(Uri.file(tmp.path), evidence: [Evidence(sourceUri: 'plos://documents/$id', snippet: doc.title)]);
  }

  @override
  Future<ActionResult<void>> delete(String id) async {
    final doc = await get(id);
    if (doc == null) return Failure_(const Failure(FailureKind.notFound, 'That document is gone.'));
    final dir = await _vaultDir();
    final f = File(p.join(dir.path, doc.filePath));
    if (await f.exists()) {
      await f.delete();
    }
    await _db.raw.delete('documents', where: 'id = ?', whereArgs: [id]);
    _bump.add(_bump.value + 1);
    return const Success(null);
  }

  VaultDocument _row(Map<String, Object?> r) => VaultDocument(
        id: r['id']! as String,
        kind: DocumentKind.values.firstWhere((k) => k.name == r['kind']),
        title: r['title']! as String,
        filePath: r['file_path']! as String,
        mime: r['mime']! as String,
        sizeBytes: r['size_bytes']! as int,
        ocrText: r['ocr_text'] as String?,
        metadata: r['metadata'] == null
            ? const {}
            : (jsonDecode(r['metadata']! as String) as Map).cast<String, Object?>(),
        tags: r['tags'] == null ? const [] : (jsonDecode(r['tags']! as String) as List).cast<String>(),
        expiresAt: r['expires_at'] == null
            ? null
            : DateTime.fromMillisecondsSinceEpoch(r['expires_at']! as int),
        createdAt: DateTime.fromMillisecondsSinceEpoch(r['created_at']! as int),
        updatedAt: DateTime.fromMillisecondsSinceEpoch(r['updated_at']! as int),
      );

  Future<void> dispose() async {
    await _bump.close();
  }
}

/// Port for the vault cipher. Implemented by the Android platform bridge over
/// EncryptedFile. In tests, a plain-file implementation is used.
abstract class VaultCipher {
  Future<ActionResult<void>> encryptToFile(String absPath, Uint8List plaintext);
  Future<ActionResult<Uint8List>> decryptFromFile(String absPath);
}
