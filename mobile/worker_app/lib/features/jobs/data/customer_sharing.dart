import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/config/remote_config.dart';
import '../../../core/errors/app_exception.dart';
import '../../../core/network/backend.dart';
import '../../auth/data/session.dart';

/// The version of the words in [customerSharingTerms]. The server records it
/// and refuses any other, so new wording means a new version here and there.
const customerSharingVersion = '2026-12';

/// What a worker agrees to. Separate from the location disclosure for job
/// offers, which does not cover customers.
const customerSharingTerms =
    'While you travel to a booking, that customer can see where you are on a '
    'map. This starts at most 1 hour before the visit and only while you are '
    'online.\n\nIt stops when you arrive, cancel, go offline or sign out. Only '
    'the customer of that booking can see it, and never where you were before. '
    'Your positions are deleted after 30 days.\n\nThis is your choice. You can '
    'turn it off at any time, here or in your profile.';

/// [available] while the server offers the feature. [given] once the worker has
/// agreed. [visibleNow] while a customer can see them.
typedef CustomerSharing = ({bool available, bool given, bool visibleNow});

const CustomerSharing _none = (
  available: false,
  given: false,
  visibleNow: false,
);

/// The server decides all three; this never guesses that someone is hidden.
class CustomerSharingStore extends AsyncNotifier<CustomerSharing> {
  /// Changes with every choice, so that an answer from before it is dropped.
  int _choice = 0;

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
          (json['version'] == customerSharingVersion || json['given'] == true),
      given: json['given'] == true,
      visibleNow: json['visibleNow'] == true,
    );
  }

  Future<void> agree() => _choose(
    (backend) => backend.put(_path, {'version': customerSharingVersion}),
  );

  Future<void> withdraw() => _choose((backend) => backend.delete(_path));

  Future<void> _choose(Future<Object?> Function(Backend) tell) async {
    _choice++;
    final answer = await tell(ref.read(backendProvider)!);
    _choice++;
    if (ref.mounted) state = AsyncData(_read(answer));
  }

  /// Asks again without showing a loading state. A failure keeps what is shown.
  Future<void> refresh() async {
    if (state.hasError) return ref.invalidateSelf();
    if (state.value?.available != true) return;
    final choice = _choice;
    try {
      final answer = await ref.read(backendProvider)!.get(_path);
      if (ref.mounted && choice == _choice) state = AsyncData(_read(answer));
    } on AppException {
      // The next refresh tries again.
    }
  }
}

final customerSharingProvider =
    AsyncNotifierProvider<CustomerSharingStore, CustomerSharing>(
      CustomerSharingStore.new,
      retry: (_, _) => null,
    );
