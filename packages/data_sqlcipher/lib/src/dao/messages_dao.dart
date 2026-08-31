import 'dart:async';
import 'dart:convert';

import 'package:core_contracts/core_contracts.dart';
import 'package:core_events/core_events.dart';
import 'package:core_kernel/core_kernel.dart';
import 'package:rxdart/rxdart.dart';
import 'package:sqflite_common/sqlite_api.dart' show ConflictAlgorithm;

import '../database.dart';

/// Port to the outbound channel adapters. A real WhatsApp send is a
/// `wa.me` intent; SMS via the default-handler role; email over SMTP; Telegram
/// via TDLib. This DAO calls out through the port so the concrete adapter is
/// swappable per channel.
abstract class MessageOutbound {
  Future<ActionResult<MessageDispatch>> handoff(MessageDraft draft);
}

class MessagesDao implements MessagesService {
  MessagesDao(this._db, this._outbound, this._bus, {Clock clock = const SystemClock()})
      : _clock = clock;

  final Db _db;
  final MessageOutbound _outbound;
  final EventBus _bus;
  final Clock _clock;
  final BehaviorSubject<int> _bump = BehaviorSubject<int>.seeded(0);

  @override
  Stream<List<Message>> watchThread(String threadKey) => _bump.stream.asyncMap((_) async {
        final rows = await _db.raw.query('messages',
            where: 'thread_key = ?', whereArgs: [threadKey], orderBy: 'received_at ASC');
        return rows.map(_row).toList();
      });

  @override
  Stream<List<Message>> watchInbox({Channel? channel, int limit = 50}) =>
      _bump.stream.asyncMap((_) async {
        final args = <Object?>[];
        final where = <String>[];
        if (channel != null) {
          where.add('channel = ?');
          args.add(channel.name);
        }
        final whereSql = where.isEmpty ? '' : 'WHERE ${where.join(' AND ')}';
        final rows = await _db.raw.rawQuery(
          'SELECT * FROM messages $whereSql ORDER BY received_at DESC LIMIT ?',
          [...args, limit],
        );
        return rows.map(_row).toList();
      });

  @override
  Future<Message?> get(String id) async {
    final rows = await _db.raw.query('messages', where: 'id = ?', whereArgs: [id], limit: 1);
    return rows.isEmpty ? null : _row(rows.first);
  }

  @override
  Future<ActionResult<MessageDraft>> draft({
    required Contact to,
    required Channel channel,
    required String body,
    String? subject,
  }) async {
    if (body.trim().isEmpty) {
      return Failure_(const Failure(FailureKind.precondition, 'The message body is empty.'));
    }
    final draft = MessageDraft(
      id: Ulid.now(),
      to: to,
      channel: channel,
      body: body,
      subject: subject,
    );
    return Success(draft);
  }

  @override
  Future<ActionResult<MessageDispatch>> handoff(MessageDraft draft) async {
    final dispatch = await _outbound.handoff(draft);
    return dispatch.when(
      success: (v, e) {
        _bus.publish(MessageHandedOff(draftId: draft.id, channel: draft.channel, at: _clock.now()));
        return Success(v, evidence: e);
      },
      failure: Failure_.new,
      pendingUser: PendingUser.new,
    );
  }

  @override
  Future<ActionResult<Message>> ingest(Message m) async {
    try {
      await _db.raw.insert('messages', _toRow(m), conflictAlgorithm: ConflictAlgorithm.ignore);
    } catch (e) {
      return Failure_(Failure(FailureKind.storage, 'Could not save this message.', cause: e));
    }
    _bus.publish(MessageIngested(m.id, _clock.now()));
    _bump.add(_bump.value + 1);
    return Success(m, evidence: [Evidence(sourceUri: 'plos://messages/${m.id}', snippet: m.body)]);
  }

  Map<String, Object?> _toRow(Message m) => {
        'id': m.id,
        'channel': m.channel.name,
        'direction': m.direction.name,
        'contact_id': m.contactId,
        'thread_key': m.threadKey,
        'subject': m.subject,
        'body': m.body,
        'received_at': m.receivedAt.millisecondsSinceEpoch,
        'status': m.status.name,
        'attachments': jsonEncode(m.attachments),
        'provenance': m.provenance.name,
        'raw_hash': m.rawHash,
      };

  Message _row(Map<String, Object?> r) => Message(
        id: r['id']! as String,
        channel: Channel.values.firstWhere((c) => c.name == r['channel']),
        direction: MessageDirection.values.firstWhere((d) => d.name == r['direction']),
        contactId: r['contact_id'] as String?,
        threadKey: r['thread_key']! as String,
        subject: r['subject'] as String?,
        body: r['body']! as String,
        receivedAt: DateTime.fromMillisecondsSinceEpoch(r['received_at']! as int),
        status: MessageStatus.values.firstWhere((s) => s.name == r['status']),
        attachments: r['attachments'] == null
            ? const []
            : (jsonDecode(r['attachments']! as String) as List).cast<String>(),
        provenance: MessageProvenance.values.firstWhere((p) => p.name == r['provenance']),
        rawHash: r['raw_hash']! as String,
      );

  Future<void> dispose() async {
    await _bump.close();
  }
}
