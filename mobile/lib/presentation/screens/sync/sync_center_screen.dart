import 'package:flutter/material.dart';
import '../../../core/constants/app_constants.dart';

class SyncCenterScreen extends StatelessWidget {
  final int pendingCount;
  final int syncedCount;
  final int conflictCount;
  final int failedCount;
  final bool isSyncing;
  final VoidCallback onSyncNow;
  final List<Map<String, dynamic>> operations;

  const SyncCenterScreen({
    super.key,
    required this.pendingCount,
    required this.syncedCount,
    required this.conflictCount,
    required this.failedCount,
    required this.isSyncing,
    required this.onSyncNow,
    required this.operations,
  });

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Sync Center'),
      ),
      body: Column(
        children: [
          // Metrics Header
          Container(
            padding: const EdgeInsets.all(16),
            color: Colors.white,
            child: Column(
              children: [
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceAround,
                  children: [
                    _buildStatusChip('Pending', pendingCount, AppConstants.statusPending),
                    _buildStatusChip('Synced', syncedCount, AppConstants.statusSynced),
                    _buildStatusChip('Conflict', conflictCount, AppConstants.statusConflict),
                    _buildStatusChip('Failed', failedCount, AppConstants.statusFailed),
                  ],
                ),
                const SizedBox(height: 16),
                ElevatedButton.icon(
                  onPressed: isSyncing ? null : onSyncNow,
                  icon: isSyncing
                      ? const SizedBox(
                          width: 18,
                          height: 18,
                          child: CircularProgressIndicator(color: Colors.white, strokeWidth: 2),
                        )
                      : const Icon(Icons.sync_rounded),
                  label: Text(isSyncing ? 'Syncing...' : 'Sync Now'),
                ),
              ],
            ),
          ),
          const Divider(height: 1),

          // Outbox Items List
          Expanded(
            child: operations.isEmpty
                ? const Center(
                    child: Text(
                      'Outbox is empty. All operations synced.',
                      style: TextStyle(color: AppConstants.textSecondary),
                    ),
                  )
                : ListView.separated(
                    padding: const EdgeInsets.all(16),
                    itemCount: operations.length,
                    separatorBuilder: (_, __) => const SizedBox(height: 10),
                    itemBuilder: (context, index) {
                      final op = operations[index];
                      final status = op['status'] ?? 'pending';
                      final type = op['type'] ?? 'booking.create';
                      final bookingId = op['booking_id'] ?? '';

                      return Card(
                        child: ListTile(
                          leading: _buildOpIcon(status),
                          title: Text(
                            type,
                            style: const TextStyle(fontWeight: FontWeight.w600, fontSize: 14),
                          ),
                          subtitle: Text(
                            'Booking: ${bookingId.length > 8 ? bookingId.substring(0, 8) : bookingId}',
                            style: const TextStyle(fontSize: 12),
                          ),
                          trailing: Chip(
                            label: Text(
                              status.toUpperCase(),
                              style: const TextStyle(fontSize: 10, fontWeight: FontWeight.bold, color: Colors.white),
                            ),
                            backgroundColor: _getStatusColor(status),
                            padding: EdgeInsets.zero,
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

  Widget _buildStatusChip(String label, int count, Color color) {
    return Column(
      children: [
        Text(
          '$count',
          style: TextStyle(fontSize: 20, fontWeight: FontWeight.bold, color: color),
        ),
        Text(
          label,
          style: const TextStyle(fontSize: 12, color: AppConstants.textSecondary),
        ),
      ],
    );
  }

  Widget _buildOpIcon(String status) {
    return switch (status) {
      'synced' => const Icon(Icons.check_circle_rounded, color: AppConstants.statusSynced),
      'conflict' => const Icon(Icons.warning_amber_rounded, color: AppConstants.statusConflict),
      'failed' => const Icon(Icons.error_outline_rounded, color: AppConstants.statusFailed),
      _ => const Icon(Icons.schedule_rounded, color: AppConstants.statusPending),
    };
  }

  Color _getStatusColor(String status) {
    return switch (status) {
      'synced' => AppConstants.statusSynced,
      'conflict' => AppConstants.statusConflict,
      'failed' => AppConstants.statusFailed,
      _ => AppConstants.statusPending,
    };
  }
}
