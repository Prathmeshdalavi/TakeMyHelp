import 'dart:async';
import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:google_maps_flutter/google_maps_flutter.dart';
import 'package:material_ui/material_ui.dart';

import '../../../app/app_theme.dart';
import '../../../core/maps/maps_config.dart';
import '../../../shared/widgets/art.dart';
import '../../../shared/widgets/ui.dart';
import '../data/job_route.dart';
import '../data/location_sharing.dart';
import '../domain/job.dart';

/// The TakeMyHelp orange and ink of the customer's tracking map
/// (`TrackingTheme` in the Maps repository), so both sides see one design.
const _orange = Color(0xFFFF6200);
const _ink = Color(0xFF111111);
const _white = Color(0xFFFFFFFF);

/// The worker, the customer's home and the road between them. On the job page
/// ([full] off) it frames them by itself and does not take drags, so the page
/// still scrolls; a button opens it over the whole screen. Without maps in this
/// build or a known home it is only a picture.
class JobMap extends ConsumerStatefulWidget {
  const JobMap({
    super.key,
    required this.job,
    this.full = false,
    this.surface = _native,
  });

  final Job job;
  final bool full;

  /// Tests replace the native view, which they cannot draw.
  final Widget Function(GoogleMap map) surface;

  static Widget _native(GoogleMap map) => map;

  @override
  ConsumerState<JobMap> createState() => _JobMapState();
}

class _JobMapState extends ConsumerState<JobMap> {
  GoogleMapController? _map;
  BitmapDescriptor? _homeIcon;
  BitmapDescriptor? _maidIcon;
  bool _drawing = false;
  bool _framed = false;
  bool _framedRoad = false;

  LatLng? get _home => switch (widget.job.home) {
    final home? when ref.read(mapsEnabledProvider) => LatLng(
      home.latitude,
      home.longitude,
    ),
    _ => null,
  };

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_home != null && !_drawing) {
      _drawing = true;
      unawaited(_drawIcons(MediaQuery.devicePixelRatioOf(context)));
    }
  }

  Future<void> _drawIcons(double ratio) async {
    final home = await _icon(_homeSize, _paintHome, ratio);
    final maid = await _icon(_maidSize, _paintMaid, ratio);
    if (mounted) {
      setState(() {
        _homeIcon = home;
        _maidIcon = maid;
      });
    }
  }

  static Future<BitmapDescriptor> _icon(
    Size size,
    void Function(Canvas) paint,
    double ratio,
  ) async {
    final recorder = ui.PictureRecorder();
    paint(Canvas(recorder)..scale(ratio));
    final picture = recorder.endRecording();
    final image = await picture.toImage(
      (size.width * ratio).ceil(),
      (size.height * ratio).ceil(),
    );
    final png = await image.toByteData(format: ui.ImageByteFormat.png);
    picture.dispose();
    image.dispose();
    return BitmapDescriptor.bytes(
      png!.buffer.asUint8List(),
      width: size.width,
      height: size.height,
    );
  }

  LatLng? get _me => switch (ref.read(myPositionProvider)) {
    final at? => LatLng(at.fix.latitude, at.fix.longitude),
    null => null,
  };

  Future<void> _frame() async {
    final map = _map;
    final home = _home;
    final me = _me;
    final ahead = ref.read(jobTripProvider)?.ahead ?? const [];
    // Over the whole screen the worker moves the map, so it is framed only at
    // first and once the road is known.
    final done = _framed && (_framedRoad || ahead.isEmpty);
    if (map == null || home == null || me == null || widget.full && done) {
      return;
    }
    _framed = true;
    _framedRoad = ahead.isNotEmpty;
    final way = [me, ..._line(ahead), home];
    final latitudes = way.map((p) => p.latitude);
    final longitudes = way.map((p) => p.longitude);
    try {
      await map.animateCamera(
        CameraUpdate.newLatLngBounds(
          LatLngBounds(
            southwest: LatLng(
              latitudes.reduce(math.min),
              longitudes.reduce(math.min),
            ),
            northeast: LatLng(
              latitudes.reduce(math.max),
              longitudes.reduce(math.max),
            ),
          ),
          28,
        ),
      );
    } on PlatformException {
      // Not laid out yet, or just gone. The next position frames it.
      _framed = false;
    }
  }

  void _open() => Navigator.of(context).push(
    MaterialPageRoute<void>(
      fullscreenDialog: true,
      builder: (_) => Scaffold(
        body: JobMap(job: widget.job, full: true, surface: widget.surface),
      ),
    ),
  );

  @override
  Widget build(BuildContext context) {
    final home = _home;
    ref.listen(myPositionProvider, (_, _) => unawaited(_frame()));
    ref.listen(jobTripProvider.select((t) => t?.ahead.isNotEmpty), (_, _) {
      unawaited(_frame());
    });
    final at = ref.watch(myPositionProvider);
    final me = at == null ? null : LatLng(at.fix.latitude, at.fix.longitude);
    final trip = ref.watch(jobTripProvider);
    final map = Semantics(
      label: 'Map of the route to ${widget.job.area}',
      child: home == null
          ? TweenAnimationBuilder<double>(
              tween: Tween(begin: 0, end: 0.82),
              duration: const Duration(seconds: 9),
              builder: (context, v, _) => CustomPaint(
                size: Size.infinite,
                painter: MapPainter(route: true, progress: v),
              ),
            )
          : widget.surface(_google(home, me, _line(trip?.ahead ?? const []))),
    );
    final button = Material(
      color: _white,
      shape: const CircleBorder(),
      elevation: 3,
      child: IconButton(
        tooltip: widget.full ? 'Close the map' : 'Open the map',
        onPressed: widget.full ? () => Navigator.pop(context) : _open,
        icon: Icon(
          widget.full
              ? Icons.close_fullscreen_rounded
              : Icons.open_in_full_rounded,
          size: 20,
          color: _ink,
        ),
      ),
    );
    final stack = Stack(
      children: [
        Positioned.fill(child: map),
        if (home != null)
          Positioned(
            top: widget.full ? MediaQuery.paddingOf(context).top + 12 : 12,
            right: 12,
            child: button,
          ),
      ],
    );
    final strip = home == null || trip == null ? null : TripStrip(trip: trip);
    if (widget.full) {
      return Stack(
        children: [
          Positioned.fill(child: stack),
          if (strip != null)
            Positioned(
              left: 16,
              right: 16,
              bottom: MediaQuery.paddingOf(context).bottom + 16,
              child: strip,
            ),
        ],
      );
    }
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        ClipRRect(
          borderRadius: BorderRadius.circular(24),
          child: SizedBox(height: 240, child: stack),
        ),
        if (strip != null) ...[const SizedBox(height: 12), strip],
      ],
    );
  }

  static List<LatLng> _line(List<RoutePoint> points) => [
    for (final p in points) LatLng(p.latitude, p.longitude),
  ];

  GoogleMap _google(LatLng home, LatLng? me, List<LatLng> way) {
    return GoogleMap(
      initialCameraPosition: CameraPosition(target: home, zoom: 15),
      style: _style,
      buildingsEnabled: false,
      // Room for the markers, which stand above their points.
      padding: EdgeInsets.fromLTRB(
        12,
        widget.full ? MediaQuery.paddingOf(context).top + 64 : 48,
        12,
        widget.full ? MediaQuery.paddingOf(context).bottom + 120 : 8,
      ),
      // Two places next to each other would otherwise fill the box with a roof.
      minMaxZoomPreference: widget.full
          ? MinMaxZoomPreference.unbounded
          : const MinMaxZoomPreference(null, 17),
      onMapCreated: (map) {
        _map = map;
        unawaited(_frame());
      },
      markers: {
        Marker(
          markerId: const MarkerId('home'),
          position: home,
          // The middle of the spot on the ground.
          anchor: Offset(0.5, 1 - 5 / _homeSize.height),
          icon: _homeIcon ?? BitmapDescriptor.defaultMarker,
          consumeTapEvents: true,
        ),
        if (me != null)
          Marker(
            markerId: const MarkerId('me'),
            position: me,
            anchor: const Offset(0.5, 1),
            zIndexInt: 1,
            icon:
                _maidIcon ??
                BitmapDescriptor.defaultMarkerWithHue(
                  BitmapDescriptor.hueOrange,
                ),
            consumeTapEvents: true,
          ),
      },
      polylines: {
        // Only a road from the server is drawn, never a straight line.
        if (way.length > 1) ...[
          Polyline(
            polylineId: const PolylineId('casing'),
            points: way,
            color: _white,
            width: 9,
            jointType: JointType.round,
            startCap: Cap.roundCap,
            endCap: Cap.roundCap,
          ),
          Polyline(
            polylineId: const PolylineId('way'),
            points: way,
            color: _orange,
            width: 5,
            zIndex: 1,
            jointType: JointType.round,
            startCap: Cap.roundCap,
            endCap: Cap.roundCap,
          ),
        ],
      },
      scrollGesturesEnabled: widget.full,
      zoomGesturesEnabled: widget.full,
      rotateGesturesEnabled: false,
      tiltGesturesEnabled: false,
      zoomControlsEnabled: false,
      mapToolbarEnabled: false,
      myLocationButtonEnabled: false,
      compassEnabled: false,
    );
  }
}

/// When the worker gets there, how far it still is and how much is done, or what
/// stands in the way of knowing.
class TripStrip extends ConsumerWidget {
  const TripStrip({super.key, required this.trip});

  final JobTrip trip;

  static String _distance(double metres) => metres < 1000
      ? '${math.max(10, (metres / 10).round() * 10)} m'
      : '${(metres / 1000).toStringAsFixed(1)} km';

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final metres = trip.metersLeft;
    final left = metres == null ? null : '${_distance(metres)} left';
    final (icon, title, detail) = switch (trip) {
      JobTrip(problem: TripProblem.noGps) => (
        Icons.gps_off_rounded,
        'GPS signal lost',
        left == null ? 'Waiting for your location' : 'Last known: $left',
      ),
      JobTrip(problem: TripProblem.weakGps) => (
        Icons.gps_not_fixed_rounded,
        'GPS signal is weak',
        left == null ? 'Waiting for your exact location' : 'Last known: $left',
      ),
      JobTrip(problem: TripProblem.searching) => (
        Icons.route_rounded,
        'Finding the fastest road…',
        null,
      ),
      JobTrip(problem: TripProblem.unavailable || TripProblem.failed) => (
        Icons.route_rounded,
        'No road route right now',
        'We keep trying',
      ),
      _ => (
        Icons.schedule_rounded,
        'Arriving ${TimeOfDay.fromDateTime(ref.read(nowProvider)().add(Duration(seconds: trip.secondsLeft!.round()))).format(context)}',
        '${trip.minutes} min · $left'
            '${trip.traffic ? ' · Live traffic' : ' · Without traffic'}',
      ),
    };
    return AppCard(
      child: Column(
        children: [
          Row(
            children: [
              Icon(icon, color: _orange),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      title,
                      style: const TextStyle(
                        fontSize: 16,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    if (detail != null)
                      Text(
                        detail,
                        style: const TextStyle(
                          fontSize: 13,
                          color: AppColors.textMuted,
                        ),
                      ),
                  ],
                ),
              ),
            ],
          ),
          if (metres != null) ...[
            const SizedBox(height: 10),
            TweenAnimationBuilder<double>(
              tween: Tween(end: trip.progress),
              duration: const Duration(milliseconds: 600),
              builder: (_, value, _) => LinearProgressIndicator(
                value: value,
                minHeight: 6,
                borderRadius: BorderRadius.circular(3),
                color: _orange,
                backgroundColor: const Color(0xFFFFF2EB),
                semanticsLabel: 'Part of the way done',
              ),
            ),
          ],
        ],
      ),
    );
  }
}

const _maidSize = Size(52, 62);

/// The app's helper in an orange ring, with a point on where she is.
void _paintMaid(Canvas canvas) {
  const middle = Offset(26, 26);
  final orange = Paint()..color = _orange;
  canvas
    ..drawPath(
      Path()
        ..moveTo(16, 46)
        ..lineTo(26, 62)
        ..lineTo(36, 46)
        ..close(),
      orange,
    )
    ..drawCircle(middle, 26, orange)
    ..drawCircle(middle, 22, Paint()..color = const Color(0xFFFFF2EB))
    ..save()
    ..clipPath(Path()..addOval(Rect.fromCircle(center: middle, radius: 22)))
    ..translate(4, 5)
    ..scale(0.44);
  drawExpert(canvas, top: _orange);
  canvas.restore();
}

const _homeSize = Size(44, 60);

/// A house on a pole, standing on an orange spot.
void _paintHome(Canvas canvas) {
  const middle = Offset(22, 22);
  canvas
    ..drawOval(
      Rect.fromCenter(center: const Offset(22, 55), width: 26, height: 10),
      Paint()..color = _orange,
    )
    ..drawLine(
      const Offset(22, 42),
      const Offset(22, 55),
      Paint()
        ..color = _ink
        ..strokeWidth = 3
        ..strokeCap = StrokeCap.round,
    )
    ..drawCircle(middle, 22, Paint()..color = _ink)
    ..drawCircle(middle, 19, Paint()..color = _white)
    ..drawPath(
      Path()
        ..moveTo(10.5, 22)
        ..lineTo(22, 11.5)
        ..lineTo(33.5, 22)
        ..lineTo(30.5, 22)
        ..lineTo(30.5, 32)
        ..lineTo(13.5, 32)
        ..lineTo(13.5, 22)
        ..close(),
      Paint()..color = _orange,
    )
    ..drawRRect(
      RRect.fromRectAndRadius(
        const Rect.fromLTWH(19, 24, 6, 8),
        const Radius.circular(1.5),
      ),
      Paint()..color = _white,
    );
}

/// Quiet grey ground and white roads with their names, so that the route and
/// the two markers stand out. Shops are hidden.
const _style = '''
[
  {"elementType":"geometry","stylers":[{"color":"#E6E7EC"}]},
  {"elementType":"labels.icon","stylers":[{"visibility":"off"}]},
  {"elementType":"labels.text.fill","stylers":[{"color":"#7B8090"}]},
  {"elementType":"labels.text.stroke","stylers":[{"color":"#FFFFFF"}]},
  {"featureType":"poi","stylers":[{"visibility":"off"}]},
  {"featureType":"poi.park","elementType":"geometry","stylers":[{"visibility":"on"},{"color":"#DDEBDD"}]},
  {"featureType":"road","elementType":"geometry.fill","stylers":[{"color":"#FFFFFF"}]},
  {"featureType":"road","elementType":"geometry.stroke","stylers":[{"color":"#D3D6DF"}]},
  {"featureType":"transit.station","stylers":[{"visibility":"off"}]},
  {"featureType":"water","elementType":"geometry","stylers":[{"color":"#A9D8F7"}]}
]
''';
