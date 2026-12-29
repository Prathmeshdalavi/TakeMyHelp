import 'package:flutter_riverpod/flutter_riverpod.dart';

/// Whether this build shows real maps. Off by default: the job screen then draws a picture of a map.
/// Turn it on with `"MAPS_ENABLED": "true"` in env/*.json. The Google key is never put here: it comes from
/// the platform settings (see docs/maps-integration-setup.md).
abstract final class MapsConfig {
  static const enabled = bool.fromEnvironment('MAPS_ENABLED');
}

/// [MapsConfig.enabled], which tests replace.
final mapsEnabledProvider = Provider<bool>((ref) => MapsConfig.enabled);
