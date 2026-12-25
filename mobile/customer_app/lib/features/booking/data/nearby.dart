import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/location/location_service.dart';
import '../../../core/network/backend.dart';

/// A helper free near a place. The server sends no position, only how far.
typedef NearbyHelper = ({String name, double? rating, int metres});

typedef Nearby = ({
  bool serviceable,
  double radiusKm,
  List<NearbyHelper> helpers,
});

/// Whether these numbers can be a place at all. 0,0 is what a phone or a
/// form with no answer gives.
bool isPlace(double? latitude, double? longitude) =>
    latitude != null &&
    longitude != null &&
    latitude.isFinite &&
    longitude.isFinite &&
    latitude.abs() <= 90 &&
    longitude.abs() <= 180 &&
    (latitude != 0 || longitude != 0);

/// Asked once per place while something is watching; never on a timer, as the
/// server limits how often a customer may search.
final nearbyProvider = FutureProvider.autoDispose.family<Nearby, GeoPoint>((
  ref,
  at,
) async {
  final json =
      await ref
              .watch(backendProvider)!
              .get(
                '/customers/me/nearby-experts',
                query: {'latitude': at.latitude, 'longitude': at.longitude},
              )
          as Map<String, dynamic>;
  final serviceable = json['serviceable'] == true;
  return (
    serviceable: serviceable,
    radiusKm: (json['radiusKm'] as num).toDouble(),
    // Nobody is shown where a visit cannot be booked.
    helpers: [
      if (serviceable)
        for (final e in (json['experts'] as List).cast<Map<String, dynamic>>())
          (
            name: e['firstName'] as String? ?? 'Helper',
            rating: (e['rating'] as num?)?.toDouble(),
            metres: (e['distanceMeters'] as num).round(),
          ),
    ],
  );
}, retry: (_, _) => null);
