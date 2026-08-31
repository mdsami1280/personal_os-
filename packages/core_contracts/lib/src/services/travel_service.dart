import 'package:core_kernel/core_kernel.dart';

import '../models/travel.dart';

abstract class TravelService {
  Stream<List<Trip>> watchTrips();
  Future<Trip?> getTrip(String id);
  Future<List<TravelSegment>> segmentsOf(String tripId);

  Future<ActionResult<Trip>> createTrip(Trip trip);
  Future<ActionResult<TravelSegment>> shortlist(TravelSegment s);
  Future<ActionResult<TravelSegment>> confirmFromEmail({
    required String tripId,
    required String rawEmailBody,
  });
}
