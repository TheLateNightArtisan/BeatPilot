import 'package:flutter/material.dart';
import '../../core/constants/app_constants.dart';

enum ConnectivityState {
  online,
  offline,
  syncing,
}

class ConnectivityBanner extends StatelessWidget {
  final ConnectivityState state;
  final int pendingCount;
  final VoidCallback? onTap;

  const ConnectivityBanner({
    super.key,
    required this.state,
    this.pendingCount = 0,
    this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    if (state == ConnectivityState.online && pendingCount == 0) {
      return const SizedBox.shrink();
    }

    final Color bgColor;
    final Color textColor;
    final IconData icon;
    final String message;

    switch (state) {
      case ConnectivityState.offline:
        bgColor = AppConstants.accentAmber;
        textColor = const Color(0xFF78350F);
        icon = Icons.cloud_off_rounded;
        message = pendingCount > 0
            ? 'Offline: $pendingCount booking${pendingCount == 1 ? '' : 's'} will sync automatically'
            : 'Offline: bookings will sync automatically';
        break;

      case ConnectivityState.syncing:
        bgColor = AppConstants.primaryTeal.withOpacity(0.15);
        textColor = AppConstants.primaryTealDark;
        icon = Icons.sync_rounded;
        message = pendingCount > 0
            ? 'Syncing $pendingCount booking${pendingCount == 1 ? '' : 's'}...'
            : 'Syncing data with server...';
        break;

      case ConnectivityState.online:
        bgColor = AppConstants.accentAmber.withOpacity(0.15);
        textColor = const Color(0xFF92400E);
        icon = Icons.cloud_upload_outlined;
        message = '$pendingCount booking${pendingCount == 1 ? '' : 's'} waiting to sync';
        break;
    }

    return Material(
      color: bgColor,
      child: InkWell(
        onTap: onTap,
        child: Container(
          width: double.infinity,
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
          child: Row(
            children: [
              if (state == ConnectivityState.syncing)
                SizedBox(
                  width: 14,
                  height: 14,
                  child: CircularProgressIndicator(
                    strokeWidth: 2,
                    valueColor: AlwaysStoppedAnimation<Color>(textColor),
                  ),
                )
              else
                Icon(icon, size: 16, color: textColor),
              const SizedBox(width: 10),
              Expanded(
                child: Text(
                  message,
                  style: TextStyle(
                    fontSize: 13,
                    fontWeight: FontWeight.w600,
                    color: textColor,
                  ),
                ),
              ),
              if (onTap != null) ...[
                Text(
                  'VIEW',
                  style: TextStyle(
                    fontSize: 11,
                    fontWeight: FontWeight.bold,
                    color: textColor,
                    letterSpacing: 0.5,
                  ),
                ),
                const SizedBox(width: 2),
                Icon(Icons.chevron_right_rounded, size: 16, color: textColor),
              ],
            ],
          ),
        ),
      ),
    );
  }
}
