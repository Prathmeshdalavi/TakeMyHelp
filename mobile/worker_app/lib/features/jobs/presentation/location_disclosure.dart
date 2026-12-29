import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/location/location_consent.dart';
import '../../../core/network/backend.dart';
import '../../auth/data/session.dart';

/// Explains what is collected before the phone's permission question, as the
/// app stores require. True when the expert has agreed, now or earlier.
Future<bool> agreeToLocation(BuildContext context, WidgetRef ref) async {
  // The demo has no server and reads no location.
  if (ref.read(backendProvider) == null) return true;
  final phone = ref.read(sessionProvider).phone;
  if (phone == null) return true;
  final consent = ref.read(locationConsentProvider);
  if (await consent.given(phone)) return true;
  if (!context.mounted) return false;
  final agreed = await showDialog<bool>(
    context: context,
    builder: (context) => AlertDialog(
      title: const Text('Location sharing while online'),
      content: const SingleChildScrollView(
        child: Text(
          'TakeMyHelp Partner collects your location to offer you jobs nearby '
          'and to check that you have arrived at a job. This happens only while '
          'you are online, including when the app is minimised or your phone '
          'is locked.\n\nIt stops when you go offline or sign out.',
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context, false),
          child: const Text('Not now'),
        ),
        FilledButton(
          onPressed: () => Navigator.pop(context, true),
          child: const Text('Agree'),
        ),
      ],
    ),
  );
  if (agreed != true) return false;
  await consent.give(phone);
  return true;
}
