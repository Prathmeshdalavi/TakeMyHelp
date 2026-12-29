/// Switches for the Maps Module. Off by default: the app works exactly as before.
/// Turn it on with `"MAPS_ENABLED": "true"` in env/*.json once the Maps package is a dependency
/// (see docs/maps-integration-setup.md). Never put a Google key here: the app binary is public, and the
/// Maps package gets its own restricted client key from its own configuration.
abstract final class MapsConfig {
  static const enabled = bool.fromEnvironment('MAPS_ENABLED');
}
