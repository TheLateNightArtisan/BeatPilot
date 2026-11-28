import 'package:flutter/material.dart';
import '../../../core/constants/app_constants.dart';
import '../../widgets/app_bottom_nav_bar.dart';
import '../../widgets/connectivity_banner.dart';
import '../../widgets/status_badge.dart';

class SyncCenterScreen extends StatelessWidget {
  final int pendingCount;
  final int syncedCount;
  final int conflictCount;
  final int failedCount;
  final bool isSyncing;
  final bool isOnline;
  final String? lastSyncTime;
  final VoidCallback onSyncNow;
  final Function(String opId)? onRetryOp;
  final List<Map<String, dynamic>> operations;

  const SyncCenterScreen({
    super.key,
    required this.pendingCount,
    required this.syncedCount,
    required this.conflictCount,
    required this.failedCount,
    required this.isSyncing,
    this.isOnline = true,
    this.lastSyncTime = 'Just now',
    required this.onSyncNow,
    this.onRetryOp,
    required this.operations,
  });

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      bottomNavigationBar: const AppBottomNavBar(currentIndex: 3),
      appBar: AppBar(
        title: const Text('Sync Center'),
      ),
      body: Column(
        children: [
          // Ambient Connectivity Banner
          ConnectivityBanner(
            state: isSyncing
                ? ConnectivityState.syncing
                : (!isOnline ? ConnectivityState.offline : ConnectivityState.online),
            pendingCount: pendingCount,
          ),

          // Sync Status & Metrics Header Card
          Container(
            padding: const EdgeInsets.all(16),
            color: context.cardBg,
            child: Column(
              children: [
                // 4 Status Counters
                Row(
                  children: [
                    Expanded(
                      child: _buildMetricPill(context, 'Pending', pendingCount, AppConstants.primaryOrange, AppConstants.softOrangeTint),
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: _buildMetricPill(context, 'Synced', syncedCount, AppConstants.successGreen, const Color(0xFFDCFCE7)),
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: _buildMetricPill(context, 'Conflict', conflictCount, AppConstants.errorRed, const Color(0xFFFEE2E2)),
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: _buildMetricPill(context, 'Failed', failedCount, AppConstants.errorRed, const Color(0xFFFEE2E2)),
                    ),
                  ],
                ),
                const SizedBox(height: 16),

                // Sync CTA Button
                ElevatedButton.icon(
                  onPressed: isSyncing ? null : onSyncNow,
                  icon: isSyncing
                      ? const SizedBox(
                          width: 18,
                          height: 18,
                          child: CircularProgressIndicator(color: Colors.white, strokeWidth: 2),
                        )
                      : const Icon(Icons.sync_rounded),
                  label: Text(
                    isSyncing ? 'Synchronizing Operations...' : 'Sync Outbox Now',
                    style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 15),
                  ),
                  style: ElevatedButton.styleFrom(
                    backgroundColor: context.brandPrimary,
                    padding: const EdgeInsets.symmetric(vertical: 14),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(AppConstants.buttonRadius),
                    ),
                  ),
                ),

                if (lastSyncTime != null) ...[
                  const SizedBox(height: 10),
                  Text(
                    'Last synchronized: $lastSyncTime',
                    style: TextStyle(fontSize: 12, color: context.textSecondary),
                  ),
                ],
              ],
            ),
          ),
          Divider(height: 1, color: context.cardBorder),

          // Outbox Operations Queue
          Expanded(
            child: operations.isEmpty
                ? Center(
                    child: Padding(
                      padding: const EdgeInsets.all(32),
                      child: Column(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          Container(
                            padding: const EdgeInsets.all(16),
                            decoration: BoxDecoration(
                              color: context.softGreen,
                              shape: BoxShape.circle,
                              border: Border.all(color: context.softGreenBorder),
                            ),
                            child: Icon(Icons.cloud_done_rounded, size: 48, color: context.softGreenText),
                          ),
                          const SizedBox(height: 16),
                          Text(
                            'All operations synchronized',
                            style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold, color: context.textPrimary),
                          ),
                          const SizedBox(height: 6),
                          Text(
                            'Your offline outbox is empty. All field bookings and edits are saved on the central server.',
                            textAlign: TextAlign.center,
                            style: TextStyle(fontSize: 13, color: context.textSecondary),
                          ),
                        ],
                      ),
                    ),
                  )
                : ListView.separated(
                    padding: const EdgeInsets.all(16),
                    itemCount: operations.length,
                    separatorBuilder: (_, __) => const SizedBox(height: 10),
                    itemBuilder: (context, index) {
                      final op = operations[index];
                      final opId = op['id'] as String? ?? '';
                      final status = op['status'] as String? ?? 'pending';
                      final type = op['type'] as String? ?? 'booking.create';
                      final bookingId = op['booking_id'] as String? ?? '';
                      final errorMessage = op['error_message'] as String?;

                      return Card(
                        color: context.cardBg,
                        child: Padding(
                          padding: const EdgeInsets.all(14),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Row(
                                children: [
                                  Container(
                                    padding: const EdgeInsets.all(8),
                                    decoration: BoxDecoration(
                                      color: context.softBlue,
                                      borderRadius: BorderRadius.circular(8),
                                      border: Border.all(color: context.softBlueBorder),
                                    ),
                                    child: Icon(
                                      type.contains('cancel') ? Icons.cancel_outlined : Icons.receipt_long_rounded,
                                      size: 20,
                                      color: context.softBlueText,
                                    ),
                                  ),
                                  const SizedBox(width: 12),
                                  Expanded(
                                    child: Column(
                                      crossAxisAlignment: CrossAxisAlignment.start,
                                      children: [
                                        Text(
                                          type.toUpperCase(),
                                          style: TextStyle(fontWeight: FontWeight.bold, fontSize: 13, color: context.textPrimary),
                                        ),
                                        Text(
                                          'Booking ID: ${bookingId.length > 8 ? bookingId.substring(0, 8) : bookingId}',
                                          style: TextStyle(fontSize: 12, color: context.textSecondary),
                                        ),
                                      ],
                                    ),
                                  ),
                                  StatusBadge(status: status, compact: true),
                                ],
                              ),
                              if (errorMessage != null && errorMessage.isNotEmpty) ...[
                                const SizedBox(height: 10),
                                Container(
                                  padding: const EdgeInsets.all(8),
                                  decoration: BoxDecoration(
                                    color: const Color(0xFFFEE2E2),
                                    borderRadius: BorderRadius.circular(6),
                                  ),
                                  child: Row(
                                    children: [
                                      const Icon(Icons.info_outline_rounded, size: 14, color: AppConstants.errorRed),
                                      const SizedBox(width: 6),
                                      Expanded(
                                        child: Text(
                                          errorMessage,
                                          style: const TextStyle(fontSize: 12, color: AppConstants.errorRed),
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                              ],
                              if (status == 'failed' && onRetryOp != null) ...[
                                const SizedBox(height: 8),
                                Align(
                                  alignment: Alignment.centerRight,
                                  child: TextButton.icon(
                                    onPressed: () => onRetryOp!(opId),
                                    icon: const Icon(Icons.replay_rounded, size: 16),
                                    label: const Text('Retry Operation'),
                                  ),
                                ),
                              ],
                            ],
                          ),
                        ),
                      );
                    },
                  ),
          ),
        ],
      ),
    );
  }

  Widget _buildMetricPill(BuildContext context, String label, int count, Color color, Color bgColor) {
    return Container(
      padding: const EdgeInsets.symmetric(vertical: 10, horizontal: 8),
      decoration: BoxDecoration(
        color: context.isDark ? color.withOpacity(0.18) : bgColor,
        borderRadius: BorderRadius.circular(10),
      ),
      child: Column(
        children: [
          Text(
            '$count',
            style: TextStyle(
              fontSize: 18,
              fontWeight: FontWeight.bold,
              color: color,
            ),
          ),
          const SizedBox(height: 2),
          Text(
            label,
            style: TextStyle(
              fontSize: 11,
              fontWeight: FontWeight.w600,
              color: color,
            ),
          ),
        ],
      ),
    );
  }
}
