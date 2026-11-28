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
    Color borderColor;
    IconData icon;
    String label;

    switch (statusNormalized) {
      case 'pending':
        bgColor = context.softOrange;
        textColor = context.softOrangeText;
        borderColor = context.softOrangeBorder;
        icon = Icons.schedule_rounded;
        label = 'Pending sync';
        break;

      case 'syncing':
        bgColor = context.softBlue;
        textColor = context.softBlueText;
        borderColor = context.softBlueBorder;
        icon = Icons.sync_rounded;
        label = 'Syncing';
        break;

      case 'synced':
      case 'active':
        bgColor = context.softGreen;
        textColor = context.softGreenText;
        borderColor = context.softGreenBorder;
        icon = Icons.check_circle_outline_rounded;
        label = 'Synced';
        break;

      case 'failed':
        bgColor = context.softRed;
        textColor = context.softRedText;
        borderColor = context.softRedBorder;
        icon = Icons.error_outline_rounded;
        label = 'Failed';
        break;

      case 'conflict':
        bgColor = context.isDark ? context.softRed : Colors.white;
        textColor = context.softRedText;
        borderColor = context.softRedBorder;
        icon = Icons.warning_amber_rounded;
        label = 'Review needed';
        break;

      case 'cancelled':
        bgColor = context.surfaceBg;
        textColor = context.textSecondary;
        borderColor = context.cardBorder;
        icon = Icons.cancel_outlined;
        label = 'Cancelled';
        break;

      case 'processed':
        bgColor = context.softBlue;
        textColor = context.softBlueText;
        borderColor = context.softBlueBorder;
        icon = Icons.task_alt_rounded;
        label = 'Processed';
        break;

      case 'flagged':
        bgColor = context.softOrange;
        textColor = context.softOrangeText;
        borderColor = context.softOrangeBorder;
        icon = Icons.flag_outlined;
        label = 'Needs review';
        break;

      default:
        bgColor = context.surfaceBg;
        textColor = context.textSecondary;
        borderColor = context.cardBorder;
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
        border: Border.all(color: borderColor, width: 1),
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
