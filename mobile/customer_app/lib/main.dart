import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'app/app.dart';
import 'core/config/app_config.dart';
import 'core/network/api_client.dart';
import 'core/network/backend.dart';
import 'core/storage/token_storage.dart';

void main() {
  WidgetsFlutterBinding.ensureInitialized();
  final unsafe = AppConfig.transportProblem(
    AppConfig.env,
    AppConfig.apiBaseUrl,
  );
  if (unsafe != null) throw StateError(unsafe);
  runApp(
    ProviderScope(
      overrides: [
        // MSG91 test-only runs without a server, on the bundled demo data.
        if (!AppConfig.msg91TestOnly || AppConfig.isProd)
          backendProvider.overrideWith(
            (ref) => Backend(
              ref.watch(dioProvider),
              ref.watch(tokenStorageProvider),
            ),
          ),
      ],
      child: const CustomerApp(),
    ),
  );
}
