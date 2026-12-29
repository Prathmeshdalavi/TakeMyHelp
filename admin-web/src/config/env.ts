export const env = {
  apiBaseUrl: import.meta.env.VITE_API_BASE_URL || "/api/v1",
  // Empty turns the Maps integration off. See docs/maps-integration-setup.md.
  mapsRemoteUrl: import.meta.env.VITE_MAPS_REMOTE_URL || "",
};
