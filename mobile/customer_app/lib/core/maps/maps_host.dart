import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:takemyhelp_maps_host/takemyhelp_maps_host.dart';

import '../errors/app_exception.dart';
import '../network/backend.dart';

/// The only backend paths the Maps package may read in this app. Read-only.
const customerMapsReadablePaths = ['/zones/check', '/customers/me/nearby-experts'];

/// What the Maps package receives instead of the app's [Backend]: the same authenticated client (it adds
/// the token and refreshes it itself), narrowed to [customerMapsReadablePaths]. The token is never passed on.
/// Null until the app has signed in, and always null while [MapsConfig.enabled] is off in the caller.
final mapsHostApiProvider = Provider<MapsHostApi?>((ref) {
  final backend = ref.watch(backendProvider);
  if (backend == null) return null;
  return AllowlistedMapsHostApi(
    allowedPaths: customerMapsReadablePaths,
    get: (path, query) => backend.get(path, query: query),
    shapeError: (error) => error is AppException
        ? MapsApiException(0, error.code, error.message)
        : null,
  );
});
