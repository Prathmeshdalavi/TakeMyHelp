import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:takemyhelp_maps/takemyhelp_maps.dart';

import '../../../core/maps/maps_config.dart';
import '../../../core/location/location_service.dart';
import '../../../core/maps/maps_host.dart';
import '../../../shared/widgets/premium.dart';

/// Replaced in tests, which have no native map and no build settings.
final mapsEnabledProvider = Provider<bool>((ref) => MapsConfig.enabled);
final mapSurfaceProvider = Provider<MapSurfaceBuilder>(
  (ref) => googleMapSurface,
);

/// What the map may read, or null when there is no map to offer: the build has
/// Maps off, there is no server, or the package speaks another contract version.
final addressMapHostProvider = Provider<MapsHostApi?>((ref) {
  if (!ref.watch(mapsEnabledProvider) || !isMapsContractCompatible) return null;
  return ref.watch(mapsHostApiProvider);
});

/// Lets the customer choose a place on the map. Returns it only when confirmed.
/// [start] is selected; [near] only says where to open the map.
Future<GeoPoint?> pickOnMap(
  BuildContext context, {
  required MapsHostApi host,
  GeoPoint? start,
  GeoPoint? near,
}) => Navigator.of(context, rootNavigator: true).push<GeoPoint>(
  MaterialPageRoute(
    builder: (_) => _MapPickerPage(host: host, start: start, near: near),
  ),
);

LatLng? _toLatLng(GeoPoint? at) =>
    at == null ? null : LatLng(at.latitude, at.longitude);

class _MapPickerPage extends ConsumerStatefulWidget {
  const _MapPickerPage({required this.host, this.start, this.near});

  final MapsHostApi host;
  final GeoPoint? start;
  final GeoPoint? near;

  @override
  ConsumerState<_MapPickerPage> createState() => _MapPickerPageState();
}

class _MapPickerPageState extends ConsumerState<_MapPickerPage> {
  late LatLng? _value = _toLatLng(widget.start);

  @override
  Widget build(BuildContext context) {
    final at = _value;
    return Scaffold(
      appBar: AppBar(title: const Text('Choose location')),
      body: SafeArea(
        child: Column(
          children: [
            Expanded(
              child: TmhLocationPicker(
                host: widget.host,
                value: at,
                initialCenter: _toLatLng(widget.near),
                onChanged: (next) => setState(() => _value = next),
                surfaceBuilder: ref.watch(mapSurfaceProvider),
              ),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 0, 20, 16),
              child: PrimaryButton(
                label: 'Use this location',
                onPressed: at == null
                    ? null
                    : () => Navigator.of(
                        context,
                      ).pop((latitude: at.latitude, longitude: at.longitude)),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
