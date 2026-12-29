import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/config/remote_config.dart';
import '../../../core/errors/app_exception.dart';
import '../../../core/network/backend.dart';
import '../../../shared/widgets/guard.dart';
import '../data/customer_sharing.dart';

/// Tells the worker, once, that the customer they travel to can see them. While
/// live tracking is on they have to agree to this to go online, which the
/// server enforces. True when nothing stands in the way of going online.
Future<bool> agreeToBeSeen(BuildContext context, WidgetRef ref) async {
  if (ref.read(backendProvider) == null) return true;
  final CustomerSharing sharing;
  try {
    await ref.read(remoteConfigProvider.future);
    if (!context.mounted) return false;
    if (ref.read(customerSharingProvider).hasError) {
      ref.invalidate(customerSharingProvider);
    }
    sharing = await ref.read(customerSharingProvider.future);
  } on AppException {
    // The server decides, and says why when it refuses.
    return true;
  }
  if (!sharing.available || sharing.given) return true;
  if (!context.mounted) return false;
  final agreed = await showDialog<bool>(
    context: context,
    builder: (dialog) => AlertDialog(
      title: const Text('Customers can see you on the way'),
      content: const SingleChildScrollView(child: Text(customerSharingTerms)),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(dialog, false),
          child: const Text('Not now'),
        ),
        FilledButton(
          onPressed: () => Navigator.pop(dialog, true),
          child: const Text('Agree'),
        ),
      ],
    ),
  );
  if (agreed != true || !context.mounted) return false;
  return guard(context, ref.read(customerSharingProvider.notifier).agree);
}
