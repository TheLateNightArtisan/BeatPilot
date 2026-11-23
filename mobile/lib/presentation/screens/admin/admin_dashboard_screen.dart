import 'package:flutter/material.dart';
import '../../../core/constants/app_constants.dart';

class AdminDashboardScreen extends StatelessWidget {
  final int totalBookings;
  final int totalQty;
  final int activeVendors;
  final String activeFy;
  final VoidCallback onSyncCenterPressed;

  const AdminDashboardScreen({
    super.key,
    required this.totalBookings,
    required this.totalQty,
    required this.activeVendors,
    required this.activeFy,
    required this.onSyncCenterPressed,
  });

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('BeatBook Client Admin'),
        actions: [
          IconButton(
            icon: const Icon(Icons.sync_rounded),
            onPressed: onSyncCenterPressed,
          ),
        ],
      ),
      body: SingleChildScrollView(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            // Head Office Overview
            Card(
              child: Padding(
                padding: const EdgeInsets.all(16),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Text('Platform Activity Today', style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold)),
                    const SizedBox(height: 16),
                    Row(
                      children: [
                        Expanded(
                          child: _buildMetricTile('Total Orders', '$totalBookings', AppConstants.primaryTeal),
                        ),
                        const SizedBox(width: 8),
                        Expanded(
                          child: _buildMetricTile('Total Units', '$totalQty', AppConstants.accentAmber),
                        ),
                      ],
                    ),
                    const SizedBox(height: 8),
                    Row(
                      children: [
                        Expanded(
                          child: _buildMetricTile('Active Vendors', '$activeVendors', const Color(0xFF3B82F6)),
                        ),
                        const SizedBox(width: 8),
                        Expanded(
                          child: _buildMetricTile('Financial Year', activeFy, AppConstants.successGreen),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
            ),
            const SizedBox(height: 20),

            // Super Admin Notice Card
            Card(
              color: AppConstants.primaryTeal.withOpacity(0.04),
              child: const Padding(
                padding: EdgeInsets.all(16),
                child: Row(
                  children: [
                    Icon(Icons.info_outline, color: AppConstants.primaryTeal),
                    SizedBox(width: 12),
                    Expanded(
                      child: Text(
                        'Full vendor management, products lock tooling, and database close controls are available in the Web Admin Panel.',
                        style: TextStyle(fontSize: 13, color: AppConstants.textPrimary),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildMetricTile(String label, String value, Color color) {
    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: color.withOpacity(0.08),
        borderRadius: BorderRadius.circular(8),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(value, style: TextStyle(fontSize: 20, fontWeight: FontWeight.bold, color: color)),
          Text(label, style: const TextStyle(fontSize: 12, color: AppConstants.textSecondary)),
        ],
      ),
    );
  }
}
