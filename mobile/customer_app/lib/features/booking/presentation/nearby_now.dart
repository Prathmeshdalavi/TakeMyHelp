import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../../app/app_theme.dart';
import '../../../core/errors/app_exception.dart';
import '../../../core/location/location_service.dart';
import '../../../core/network/backend.dart';
import '../../account/data/address_store.dart';
import '../data/nearby.dart';

/// Who is free around the place the visit is for: the selected address, or,
/// for an address saved without a location, where the phone says it is once
/// the customer asks. Nothing without a server.
class NearbyNow extends ConsumerStatefulWidget {
  const NearbyNow({super.key});

  @override
  ConsumerState<NearbyNow> createState() => _NearbyNowState();
}

class _NearbyNowState extends ConsumerState<NearbyNow> {
  /// The phone's place, and the address that was selected when it was read.
  ({String address, GeoPoint at})? _here;
  bool _locating = false;
  String? _problem;

  Future<void> _locate(String address) async {
    setState(() {
      _locating = true;
      _problem = null;
    });
    try {
      final at = await ref.read(currentLocationProvider)();
      if (!mounted) return;
      setState(() {
        if (isPlace(at.latitude, at.longitude)) {
          _here = (address: address, at: at);
        } else {
          _problem = 'Could not get your location. Try again.';
        }
      });
    } on AppException catch (e) {
      if (mounted) setState(() => _problem = e.message);
    } finally {
      if (mounted) setState(() => _locating = false);
    }
  }

  static const _note = TextStyle(
    fontSize: 12.5,
    height: 1.4,
    color: AppInk.muted,
  );

  @override
  Widget build(BuildContext context) {
    if (ref.watch(backendProvider) == null) return const SizedBox.shrink();
    final address = ref.watch(selectedAddressProvider);
    final GeoPoint? at = isPlace(address.latitude, address.longitude)
        ? (latitude: address.latitude!, longitude: address.longitude!)
        : (_here?.address == address.id ? _here?.at : null);
    final result = at == null ? null : ref.watch(nearbyProvider(at));

    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 22, 16, 0),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              const Expanded(
                child: Text(
                  'Nearby now',
                  style: TextStyle(fontSize: 15, fontWeight: FontWeight.w600),
                ),
              ),
              if (at != null)
                IconButton(
                  tooltip: 'Refresh nearby helpers',
                  visualDensity: VisualDensity.compact,
                  onPressed: result!.isLoading
                      ? null
                      : () => ref.invalidate(nearbyProvider(at)),
                  icon: const Icon(Icons.refresh_rounded, size: 19),
                ),
            ],
          ),
          if (result == null) ...[
            const Text(
              'This address has no location. Use your phone\'s, if you are '
              'there now, to see who is around.',
              style: _note,
            ),
            if (_problem != null)
              Text(
                _problem!,
                style: _note.copyWith(color: const Color(0xFFB3261E)),
              ),
            TextButton(
              onPressed: _locating ? null : () => _locate(address.id),
              child: Text(
                _locating ? 'Finding you…' : 'Use my current location',
              ),
            ),
          ] else
            ...result.when(
              skipLoadingOnRefresh: false,
              loading: () => const [Text('Looking around…', style: _note)],
              error: (e, _) => [
                Text(
                  e is AppException
                      ? e.message
                      : 'Could not look for helpers. Try again.',
                  style: _note.copyWith(color: const Color(0xFFB3261E)),
                ),
              ],
              data: (nearby) => [
                if (!nearby.serviceable)
                  const Text('We do not serve this location yet.', style: _note)
                else if (nearby.helpers.isEmpty)
                  Text(
                    'No helper is within ${_km(nearby.radiusKm)} right now.',
                    style: _note,
                  )
                else
                  for (final h in nearby.helpers) _Row(h),
              ],
            ),
        ],
      ),
    );
  }
}

String _km(double km) =>
    '${km == km.roundToDouble() ? km.round() : km.toStringAsFixed(1)} km';

class _Row extends StatelessWidget {
  const _Row(this.helper);

  final NearbyHelper helper;

  @override
  Widget build(BuildContext context) {
    final rating = helper.rating;
    final metres = helper.metres;
    return Padding(
      padding: const EdgeInsets.only(top: 8),
      child: Row(
        children: [
          Expanded(
            child: Text(
              helper.name,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: const TextStyle(fontSize: 13.5),
            ),
          ),
          Text(
            [
              if (rating != null) '★ ${rating.toStringAsFixed(1)}',
              // The server rounds up, so this is the furthest it can be.
              'within ${metres < 1000 ? '$metres m' : _km(metres / 1000)}',
            ].join('  ·  '),
            style: const TextStyle(fontSize: 12.5, color: AppInk.muted),
          ),
        ],
      ),
    );
  }
}
