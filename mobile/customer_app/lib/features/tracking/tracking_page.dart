import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:geolocator/geolocator.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';
import 'package:takemyhelp_tracking/takemyhelp_tracking.dart';

import '../../app/router/routes.dart';
import '../../core/config/remote_config.dart';
import '../../core/errors/app_exception.dart';
import '../../core/location/location_service.dart';
import '../../core/maps/maps_config.dart';
import '../../core/network/backend.dart';
import 'booking_tracking_source.dart';

/// Off unless this build has Maps and the server's `live-tracking` switch is on.
/// The server checks its switch and the helper's agreement again on each request.
final trackingEnabledProvider = Provider<bool>(
  (ref) =>
      MapsConfig.enabled &&
      (ref
              .watch(remoteConfigProvider)
              .value
              ?.flag('live-tracking', fallback: false) ??
          false),
);

/// The tracking screen for one booking. Give it a key of the booking id.
class TrackingPage extends ConsumerStatefulWidget {
  const TrackingPage({
    super.key,
    required this.bookingId,
    this.mapBuilder = googleTrackingMap,
  });

  final String bookingId;

  /// Replaced in tests, which have no native map.
  final TrackingMapBuilder mapBuilder;

  @override
  ConsumerState<TrackingPage> createState() => _TrackingPageState();
}

class _TrackingPageState extends ConsumerState<TrackingPage> {
  // Made once. A new source in build() would restart tracking on each rebuild.
  // Null without a server, or while tracking is switched off.
  BookingTrackingSource? _source;

  @override
  void initState() {
    super.initState();
    final backend = ref.read(backendProvider);
    if (!ref.read(trackingEnabledProvider) || backend == null) return;
    _source = BookingTrackingSource(
      () => backend.get('/bookings/${widget.bookingId}/tracking'),
    );
  }

  @override
  void dispose() {
    _source?.dispose();
    super.dispose();
  }

  void _leave() => context.canPop() ? context.pop() : context.go(Routes.home);

  @override
  Widget build(BuildContext context) {
    final source = _source;
    if (source == null) {
      return Scaffold(
        appBar: AppBar(),
        body: const Center(child: Text("Tracking isn't available")),
      );
    }
    return Scaffold(
      body: TrackingScreen(
        source: source,
        mapBuilder: widget.mapBuilder,
        onBack: _leave,
        onViewBooking: _leave,
        onHelp: () => context.push(Routes.help),
        // The customer's own position, read the way the rest of the app does.
        locate: () => myPosition(ref.read(currentLocationProvider)),
        onOpenSettings: Geolocator.openAppSettings,
        onOpenLocationSettings: Geolocator.openLocationSettings,
      ),
    );
  }
}

/// The app's location reading, with its failure told apart for the screen.
///
/// The app gives one error code for every reason, so the words are matched. A
/// test runs the app's real reader, to catch any change of them.
Future<LatLng> myPosition(Future<GeoPoint> Function() read) async {
  try {
    final at = await read();
    return LatLng(at.latitude, at.longitude);
  } on AppException catch (e) {
    throw TrackingLocationException(
      e.message.startsWith('Turn on location')
          ? TrackingLocationProblem.serviceOff
          : e.message.startsWith('Location is blocked')
          ? TrackingLocationProblem.blocked
          : e.message.startsWith('Location permission')
          ? TrackingLocationProblem.denied
          : TrackingLocationProblem.unavailable,
    );
  }
}
