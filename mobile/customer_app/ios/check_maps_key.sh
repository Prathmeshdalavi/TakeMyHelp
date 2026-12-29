#!/bin/sh
# Xcode build phase: a build with the map switched on and no key would ship a map that cannot work.
# Flutter passes --dart-define values as comma-separated base64 in DART_DEFINES. The key is never printed.
enabled=no
for item in $(printf '%s' "$DART_DEFINES" | tr ',' ' '); do
  if [ "$(printf '%s' "$item" | base64 --decode 2>/dev/null)" = "MAPS_ENABLED=true" ]; then enabled=yes; fi
done
if [ "$enabled" = yes ] && [ -z "$MAPS_IOS_KEY" ]; then
  echo "error: MAPS_ENABLED is true but there is no Maps key. Set MAPS_IOS_KEY in ios/Flutter/Secrets.xcconfig (docs/maps-integration-setup.md)."
  exit 1
fi
