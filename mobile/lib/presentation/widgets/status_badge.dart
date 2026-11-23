import 'package:flutter/material.dart';
import '../../core/constants/app_constants.dart';

enum BookingStatusType {
  pending,
  syncing,
  synced,
  failed,
  conflict,
  cancelled,
  processed,
  flagged,
  active,
}

class StatusBadge extends StatelessWidget {
  final String status;
  final bool compact;

  const StatusBadge({
    super.key,
    required this.status,
    this.compact = false,
  });

  @override
  Widget build(BuildContext context) {
    final statusNormalized = status.toLowerCase().trim();

    Color bgColor;
    Color textColor;
    Color? borderColor;
    IconData icon;
    String label;

    switch (statusNormalized) {
      case 'pending':
        bgColor = const Color(0xFFFEF3C7);
        textColor = const Color(0xFFB45309);
        borderColor = const Color(0xFFFDE68A);
        icon = Icons.schedule_rounded;
        label = 'Pending sync';
        break;

      case 'syncing':
        bgColor = const Color(0xFFCCFBF1);
        textColor = AppConstants.primaryTealDark;
        borderColor = AppConstants.primaryTeal;
        icon = Icons.sync_rounded;
        label = 'Syncing';
        break;

      case 'synced':
      case 'active':
        bgColor = const Color(0xFFDCFCE7);
        textColor = const Color(0xFF15803D);
        borderColor = const Color(0xFFBBF7D0);
        icon = Icons.check_circle_outline_rounded;
        label = 'Synced';
        break;

      case 'failed':
        bgColor = const Color(0xFFFEE2E2);
        textColor = AppConstants.errorRed;
        borderColor = const Color(0xFFFECACA);
        icon = Icons.error_outline_rounded;
        label = 'Failed';
        break;

      case 'conflict':
        bgColor = Colors.white;
        textColor = AppConstants.errorRed;
        borderColor = AppConstants.errorRed;
        icon = Icons.warning_amber_rounded;
        label = 'Review needed';
        break;

      case 'cancelled':
        bgColor = const Color(0xFFF1F5F9);
        textColor = const Color(0xFF64748B);
        borderColor = const Color(0xFFE2E8F0);
        icon = Icons.cancel_outlined;
        label = 'Cancelled';
        break;

      case 'processed':
        bgColor = const Color(0xFFDBEAFE);
        textColor = const Color(0xFF1D4ED8);
        borderColor = const Color(0xFFBFDBFE);
        icon = Icons.task_alt_rounded;
        label = 'Processed';
        break;

      case 'flagged':
        bgColor = Colors.white;
        textColor = AppConstants.warningOrange;
        borderColor = AppConstants.warningOrange;
        icon = Icons.flag_outlined;
        label = 'Needs review';
        break;

      default:
        bgColor = const Color(0xFFF3F4F6);
        textColor = AppConstants.textSecondary;
        borderColor = AppConstants.borderLight;
        icon = Icons.info_outline_rounded;
        label = status.toUpperCase();
    }

    return Container(
      padding: EdgeInsets.symmetric(
        horizontal: compact ? 8 : 10,
        vertical: compact ? 3 : 5,
      ),
      decoration: BoxDecoration(
        color: bgColor,
        borderRadius: BorderRadius.circular(AppConstants.chipRadius),
        border: Border.all(color: borderColor ?? bgColor, width: 1),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: compact ? 12 : 14, color: textColor),
          const SizedBox(width: 4),
          Text(
            label,
            style: TextStyle(
              fontSize: compact ? 11 : 12,
              fontWeight: FontWeight.w600,
              color: textColor,
            ),
          ),
        ],
      ),
    );
  }
}
