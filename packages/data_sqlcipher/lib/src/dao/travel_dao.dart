import 'dart:convert';

import 'package:core_contracts/core_contracts.dart';
import 'package:core_kernel/core_kernel.dart';
import 'package:rxdart/rxdart.dart';
import 'package:sqflite_common/sqlite_api.dart' show ConflictAlgorithm;

import '../database.dart';

class TravelDao implements TravelService {
  TravelDao(this._db, {Clock clock = const SystemClock()}) : _clock = clock;
  final Db _db;
  final Clock _clock;
  final BehaviorSubject<int> _bump = BehaviorSubject<int>.seeded(0);

  @override
  Stream<List<Trip>> watchTrips() => _bump.stream.asyncMap((_) async {
        final rows = await _db.raw.query('trips', orderBy: 'starts_at ASC');
        return rows.map(_tripRow).toList();
      });

  @override
  Future<Trip?> getTrip(String id) async {
    final rows = await _db.raw.query('trips', where: 'id = ?', whereArgs: [id], limit: 1);
    return rows.isEmpty ? null : _tripRow(rows.first);
  }

  @override
  Future<List<TravelSegment>> segmentsOf(String tripId) async {
    final rows = await _db.raw.query('travel_segments',
        where: 'trip_id = ?', whereArgs: [tripId], orderBy: 'starts_at ASC');
    return rows.map(_segmentRow).toList();
  }

  @override
  Future<ActionResult<Trip>> createTrip(Trip t) async {
    final id = t.id.isEmpty ? Ulid.now() : t.id;
    await _db.raw.insert('trips', {
      'id': id,
      'title': t.title,
      'origin': t.origin,
      'destination': t.destination,
      'starts_at': t.startsAt?.millisecondsSinceEpoch,
      'ends_at': t.endsAt?.millisecondsSinceEpoch,
      'status': t.status.name,
      'budget_paise': t.budgetPaise,
      'notes': t.notes,
    }, conflictAlgorithm: ConflictAlgorithm.replace);
    _bump.add(_bump.value + 1);
    return Success(Trip(
      id: id,
      title: t.title,
      origin: t.origin,
      destination: t.destination,
      startsAt: t.startsAt,
      endsAt: t.endsAt,
      status: t.status,
      budgetPaise: t.budgetPaise,
      notes: t.notes,
    ));
  }

  @override
  Future<ActionResult<TravelSegment>> shortlist(TravelSegment s) async {
    final id = s.id.isEmpty ? Ulid.now() : s.id;
    // A shortlisted segment MUST NOT have a reference; that's an invariant of
    // the non-fabrication rule.
    final safe = TravelSegment(
      id: id,
      tripId: s.tripId,
      kind: s.kind,
      status: SegmentStatus.shortlisted,
      provider: s.provider,
      reference: null,
      startsAt: s.startsAt,
      endsAt: s.endsAt,
      fromPlace: s.fromPlace,
      toPlace: s.toPlace,
      pricePaise: s.pricePaise,
      metadata: s.metadata,
    );
    await _insertSegment(safe);
    _bump.add(_bump.value + 1);
    return Success(safe);
  }

  @override
  Future<ActionResult<TravelSegment>> confirmFromEmail({
    required String tripId,
    required String rawEmailBody,
  }) async {
    // Very small parser for a common airline confirmation shape.
    // Real implementation wires in provider-specific parsers.
    final pnrMatch = RegExp(r'PNR[:\s]*([A-Z0-9]{6,10})').firstMatch(rawEmailBody);
    if (pnrMatch == null) {
      return Failure_(const Failure(FailureKind.notFound,
          'I could not find a PNR in that email. Paste it in and I will save it.'));
    }
    final pnr = pnrMatch.group(1)!;
    final id = Ulid.now();
    final seg = TravelSegment(
      id: id,
      tripId: tripId,
      kind: SegmentKind.flight,
      status: SegmentStatus.confirmed,
      reference: pnr,
      metadata: {'raw_hash': rawEmailBody.hashCode.toString()},
    );
    await _insertSegment(seg);
    _bump.add(_bump.value + 1);
    return Success(seg,
        evidence: [Evidence(sourceUri: 'plos://travel_segments/$id', snippet: 'PNR $pnr')]);
  }

  Future<void> _insertSegment(TravelSegment s) async {
    await _db.raw.insert('travel_segments', {
      'id': s.id,
      'trip_id': s.tripId,
      'kind': s.kind.name,
      'status': s.status.name,
      'provider': s.provider,
      'reference': s.reference,
      'starts_at': s.startsAt?.millisecondsSinceEpoch,
      'ends_at': s.endsAt?.millisecondsSinceEpoch,
      'from_place': s.fromPlace,
      'to_place': s.toPlace,
      'price_paise': s.pricePaise,
      'metadata': jsonEncode(s.metadata),
    }, conflictAlgorithm: ConflictAlgorithm.replace);
  }

  Trip _tripRow(Map<String, Object?> r) => Trip(
        id: r['id']! as String,
        title: r['title']! as String,
        origin: r['origin'] as String?,
        destination: r['destination']! as String,
        startsAt: r['starts_at'] == null
            ? null
            : DateTime.fromMillisecondsSinceEpoch(r['starts_at']! as int),
        endsAt: r['ends_at'] == null
            ? null
            : DateTime.fromMillisecondsSinceEpoch(r['ends_at']! as int),
        status: TripStatus.values.firstWhere((s) => s.name == r['status']),
        budgetPaise: r['budget_paise'] as int?,
        notes: r['notes'] as String?,
      );

  TravelSegment _segmentRow(Map<String, Object?> r) => TravelSegment(
        id: r['id']! as String,
        tripId: r['trip_id']! as String,
        kind: SegmentKind.values.firstWhere((k) => k.name == r['kind']),
        status: SegmentStatus.values.firstWhere((s) => s.name == r['status']),
        provider: r['provider'] as String?,
        reference: r['reference'] as String?,
        startsAt: r['starts_at'] == null
            ? null
            : DateTime.fromMillisecondsSinceEpoch(r['starts_at']! as int),
        endsAt: r['ends_at'] == null
            ? null
            : DateTime.fromMillisecondsSinceEpoch(r['ends_at']! as int),
        fromPlace: r['from_place'] as String?,
        toPlace: r['to_place'] as String?,
        pricePaise: r['price_paise'] as int?,
        metadata: r['metadata'] == null
            ? const {}
            : (jsonDecode(r['metadata']! as String) as Map).cast<String, Object?>(),
      );

  Future<void> dispose() async {
    await _bump.close();
  }
}
