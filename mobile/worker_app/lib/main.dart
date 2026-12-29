import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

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
  SystemChrome.setPreferredOrientations([DeviceOrientation.portraitUp]);
  runApp(
    ProviderScope(
      overrides: [
        backendProvider.overrideWith(
          (ref) =>
              Backend(ref.watch(dioProvider), ref.watch(tokenStorageProvider)),
        ),
      ],
      child: const WorkerApp(),
    ),
  );
}
