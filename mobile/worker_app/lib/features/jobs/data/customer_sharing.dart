import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/config/remote_config.dart';
import '../../../core/network/backend.dart';
import '../../auth/data/session.dart';

/// The version of the words in [customerSharingTerms]. The server records it
/// and refuses any other, so new wording means a new version here and there.
const customerSharingVersion = '2026-12b';

/// What a worker agrees to. Separate from the location disclosure for job
/// offers, which does not cover customers.
const customerSharingTerms =
    'While you travel to a booking, that customer can see where you are on a '
    'map. This starts at most 1 hour before the visit and only while you are '
    'online.\n\nIt stops when you arrive, cancel, go offline or sign out. Only '
    'the customer of that booking can see it, and never where you were before. '
    'Your positions are deleted after 30 days.\n\nYou need to agree to this '
    'to go online and get jobs. To stop sharing, go offline.';

/// [available] while the server offers the feature. [given] once the worker has
/// agreed.
typedef CustomerSharing = ({bool available, bool given});

const CustomerSharing _none = (available: false, given: false);

/// The server decides both, and lets nobody go online without agreeing.
class CustomerSharingStore extends AsyncNotifier<CustomerSharing> {
  static const _path = '/experts/me/location-sharing';

  @override
  Future<CustomerSharing> build() async {
    final backend = ref.watch(backendProvider);
    final on = ref.watch(
      remoteConfigProvider.select(
        (c) => c.value?.flag('live-tracking', fallback: false) ?? false,
      ),
    );
    if (backend == null ||
        !on ||
        !ref.watch(sessionProvider.select((s) => s.signedIn))) {
      return _none;
    }
    return _read(await backend.get(_path));
  }

  static CustomerSharing _read(Object? data) {
    final json = data! as Map<String, dynamic>;
    return (
      // Newer words than this app has cannot be shown, so not agreed to either.
      available:
          json['available'] == true &&
          json['version'] == customerSharingVersion,
      given: json['given'] == true,
    );
  }

  Future<void> agree() async {
    final answer = await ref.read(backendProvider)!.put(_path, {
      'version': customerSharingVersion,
    });
    if (ref.mounted) state = AsyncData(_read(answer));
  }
}

final customerSharingProvider =
    AsyncNotifierProvider<CustomerSharingStore, CustomerSharing>(
      CustomerSharingStore.new,
      retry: (_, _) => null,
    );
