import 'package:flutter/material.dart';
import '../../../core/constants/app_constants.dart';

class ExecutiveHomeScreen extends StatelessWidget {
  final int todayBookingsCount;
  final int todayTotalQty;
  final int pendingSyncCount;
  final VoidCallback onNewBookingPressed;
  final VoidCallback onSyncCenterPressed;

  const ExecutiveHomeScreen({
    super.key,
    required this.todayBookingsCount,
    required this.todayTotalQty,
    required this.pendingSyncCount,
    required this.onNewBookingPressed,
    required this.onSyncCenterPressed,
  });

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('BeatBook'),
        actions: [
          // Sync Outbox Action with Badge
          Stack(
            alignment: Alignment.center,
            children: [
              IconButton(
                icon: const Icon(Icons.sync_rounded),
                onPressed: onSyncCenterPressed,
                tooltip: 'Sync Center',
              ),
              if (pendingSyncCount > 0)
                Positioned(
                  right: 8,
                  top: 8,
                  child: Container(
                    padding: const EdgeInsets.all(4),
                    decoration: const BoxDecoration(
                      color: AppConstants.accentAmber,
                      shape: BoxShape.circle,
                    ),
                    child: Text(
                      '$pendingSyncCount',
                      style: const TextStyle(
                        color: Colors.white,
                        fontSize: 10,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                  ),
                ),
            ],
          ),
        ],
      ),
      body: SingleChildScrollView(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            // Daily Summary Card
            Card(
              child: Padding(
                padding: const EdgeInsets.all(18),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Text(
                      "Today's Activity",
                      style: TextStyle(
                        fontSize: 16,
                        fontWeight: FontWeight.w600,
                        color: AppConstants.textPrimary,
                      ),
                    ),
                    const SizedBox(height: 16),
                    Row(
                      children: [
                        Expanded(
                          child: _buildMetricTile(
                            label: 'Bookings',
                            value: '$todayBookingsCount',
                            icon: Icons.receipt_long_rounded,
                            color: AppConstants.primaryTeal,
                          ),
                        ),
                        const SizedBox(width: 12),
                        Expanded(
                          child: _buildMetricTile(
                            label: 'Total Qty',
                            value: '$todayTotalQty',
                            icon: Icons.inventory_2_rounded,
                            color: AppConstants.accentAmber,
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
            ),
            const SizedBox(height: 20),

            // Prominent "New Booking" Action Button
            ElevatedButton.icon(
              onPressed: onNewBookingPressed,
              icon: const Icon(Icons.add_circle_outline_rounded, size: 24),
              label: const Text('Create New Booking', style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold)),
              style: ElevatedButton.styleFrom(
                backgroundColor: AppConstants.primaryTeal,
                padding: const EdgeInsets.symmetric(vertical: 16),
              ),
            ),
            const SizedBox(height: 24),

            // Sync Status Banner
            InkWell(
              onTap: onSyncCenterPressed,
              borderRadius: BorderRadius.circular(10),
              child: Container(
                padding: const EdgeInsets.all(14),
                decoration: BoxDecoration(
                  color: pendingSyncCount > 0
                      ? AppConstants.accentAmber.withOpacity(0.12)
                      : AppConstants.successGreen.withOpacity(0.12),
                  borderRadius: BorderRadius.circular(10),
                  border: Border.all(
                    color: pendingSyncCount > 0
                        ? AppConstants.accentAmber
                        : AppConstants.successGreen,
                  ),
                ),
                child: Row(
                  children: [
                    Icon(
                      pendingSyncCount > 0 ? Icons.cloud_upload_outlined : Icons.cloud_done_rounded,
                      color: pendingSyncCount > 0 ? AppConstants.accentAmber : AppConstants.successGreen,
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            pendingSyncCount > 0
                                ? '$pendingSyncCount pending offline bookings'
                                : 'All bookings fully synced',
                            style: const TextStyle(fontWeight: FontWeight.w600, fontSize: 14),
                          ),
                          Text(
                            pendingSyncCount > 0 ? 'Tap to view Sync Center' : 'System up to date',
                            style: const TextStyle(fontSize: 12, color: AppConstants.textSecondary),
                          ),
                        ],
                      ),
                    ),
                    const Icon(Icons.chevron_right_rounded, color: AppConstants.textSecondary),
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildMetricTile({
    required String label,
    required String value,
    required IconData icon,
    required Color color,
  }) {
    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: color.withOpacity(0.08),
        borderRadius: BorderRadius.circular(8),
      ),
      child: Row(
        children: [
          Icon(icon, color: color, size: 28),
          const SizedBox(width: 12),
          Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                value,
                style: TextStyle(
                  fontSize: 22,
                  fontWeight: FontWeight.bold,
                  color: color,
                ),
              ),
              Text(
                label,
                style: const TextStyle(
                  fontSize: 12,
                  color: AppConstants.textSecondary,
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}
