import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../../app/app_theme.dart';
import '../../../shared/widgets/guard.dart';
import '../../../shared/widgets/ui.dart';
import '../data/customer_sharing.dart';

/// The worker's switch for being seen by the customer they are travelling to,
/// and the sign that they are being seen. Nothing while the feature is off.
class CustomerSharingCard extends ConsumerStatefulWidget {
  const CustomerSharingCard({super.key});

  @override
  ConsumerState<CustomerSharingCard> createState() =>
      _CustomerSharingCardState();
}

class _CustomerSharingCardState extends ConsumerState<CustomerSharingCard> {
  /// Sharing starts and stops on the server, so the sign asks for news.
  late final Timer _news = Timer.periodic(
    const Duration(seconds: 15),
    (_) => ref.read(customerSharingProvider.notifier).refresh(),
  );
  bool _busy = false;

  @override
  void initState() {
    super.initState();
    _news;
    Future.microtask(() {
      if (mounted) ref.read(customerSharingProvider.notifier).refresh();
    });
  }

  @override
  void dispose() {
    _news.cancel();
    super.dispose();
  }

  Future<void> _change(bool on) async {
    if (_busy) return;
    final store = ref.read(customerSharingProvider.notifier);
    if (on && !await _agrees()) return;
    if (!mounted) return;
    setState(() => _busy = true);
    await guard(context, on ? store.agree : store.withdraw);
    if (mounted) setState(() => _busy = false);
  }

  Future<bool> _agrees() async =>
      await showDialog<bool>(
        context: context,
        builder: (dialog) => AlertDialog(
          title: const Text('Let customers see you on the way?'),
          content: const SingleChildScrollView(
            child: Text(customerSharingTerms),
          ),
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
      ) ??
      false;

  @override
  Widget build(BuildContext context) {
    final sharing = ref.watch(customerSharingProvider).value;
    if (sharing == null || !sharing.available) return const SizedBox.shrink();
    return AppCard(
      child: Row(
        children: [
          Icon(
            sharing.visibleNow
                ? Icons.visibility_rounded
                : Icons.visibility_off_outlined,
            color: sharing.visibleNow ? AppColors.success : AppColors.textMuted,
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  sharing.visibleNow
                      ? 'Your customer can see your location'
                      : 'Show customers where I am',
                  style: const TextStyle(
                    fontSize: 15,
                    fontWeight: FontWeight.w700,
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  sharing.visibleNow
                      ? 'Until you arrive. Turn it off to stop now.'
                      : sharing.given
                      ? 'On. No customer can see you right now.'
                      : 'Off. No customer can see you.',
                  style: const TextStyle(
                    fontSize: 13,
                    color: AppColors.textMuted,
                  ),
                ),
              ],
            ),
          ),
          Switch(value: sharing.given, onChanged: _busy ? null : _change),
        ],
      ),
    );
  }
}
