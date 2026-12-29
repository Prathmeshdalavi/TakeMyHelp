import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../app/app_theme.dart';
import '../../app/router/routes.dart';
import '../../shared/widgets/premium.dart';
import '../booking/domain/booking.dart';

/// Following an expert makes sense only from when they are assigned until they
/// arrive. [enabled] is `trackingEnabledProvider`.
bool canTrackExpert(Booking b, {required bool enabled}) =>
    enabled && b.expert != null && b.serverStatus == 'ASSIGNED';

/// Opens the live map of the booking's expert.
class TrackExpertButton extends StatelessWidget {
  const TrackExpertButton({super.key, required this.bookingId});

  final String bookingId;

  @override
  Widget build(BuildContext context) => PrimaryButton(
    label: 'Track your expert',
    icon: Icons.near_me_rounded,
    color: AppColors.lavender,
    onPressed: () => context.push(Routes.bookingTracking(bookingId)),
  );
}
