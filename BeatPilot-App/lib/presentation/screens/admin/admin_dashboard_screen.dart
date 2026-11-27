import 'package:flutter/material.dart';
import '../../../core/constants/app_constants.dart';
import '../../widgets/connectivity_banner.dart';

class AdminDashboardScreen extends StatelessWidget {
  final int totalBookings;
  final int totalQty;
  final int activeVendors;
  final String activeFy;
  final int pendingSyncs;
  final bool isOnline;
  final VoidCallback onSyncCenterPressed;

  const AdminDashboardScreen({
    super.key,
    required this.totalBookings,
    required this.totalQty,
    required this.activeVendors,
    required this.activeFy,
    this.pendingSyncs = 0,
    this.isOnline = true,
    required this.onSyncCenterPressed,
  });

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('BeatPilot Head Office'),
        actions: [
          IconButton(
            icon: const Icon(Icons.sync_rounded),
            onPressed: onSyncCenterPressed,
            tooltip: 'Sync Monitor',
          ),
        ],
      ),
      body: Column(
        children: [
          ConnectivityBanner(
            state: isOnline ? ConnectivityState.online : ConnectivityState.offline,
            pendingCount: pendingSyncs,
            onTap: onSyncCenterPressed,
          ),
          Expanded(
            child: SingleChildScrollView(
              padding: const EdgeInsets.all(16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  // Client Head Office Overview
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      const Text(
                        'Enterprise Overview',
                        style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold, color: AppConstants.textPrimary),
                      ),
                      Container(
                        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                        decoration: BoxDecoration(
                          color: AppConstants.softBlueTint,
                          borderRadius: BorderRadius.circular(AppConstants.chipRadius),
                        ),
                        child: Text(
                          'FY $activeFy',
                          style: const TextStyle(fontSize: 12, fontWeight: FontWeight.bold, color: AppConstants.deepBlue),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 14),

                  // KPI Metric Grid
                  Row(
                    children: [
                      Expanded(
                        child: _buildMetricTile(
                          label: 'Platform Orders',
                          value: '$totalBookings',
                          icon: Icons.receipt_long_rounded,
                          color: AppConstants.royalBlue,
                          bgLight: AppConstants.softBlueTint,
                        ),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: _buildMetricTile(
                          label: 'Total Units',
                          value: '$totalQty',
                          icon: Icons.inventory_2_rounded,
                          color: AppConstants.primaryOrange,
                          bgLight: AppConstants.softOrangeTint,
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 12),
                  Row(
                    children: [
                      Expanded(
                        child: _buildMetricTile(
                          label: 'Active Vendors',
                          value: '$activeVendors',
                          icon: Icons.business_rounded,
                          color: const Color(0xFF2563EB),
                          bgLight: const Color(0xFFDBEAFE),
                        ),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: _buildMetricTile(
                          label: 'Sync Outbox',
                          value: '$pendingSyncs',
                          icon: Icons.cloud_sync_rounded,
                          color: AppConstants.successGreen,
                          bgLight: const Color(0xFFDCFCE7),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 24),

                  // Web Admin Guidance Card
                  Card(
                    color: const Color(0xFFF8FAFC),
                    child: Padding(
                      padding: const EdgeInsets.all(16),
                      child: Row(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Container(
                            padding: const EdgeInsets.all(8),
                            decoration: const BoxDecoration(
                              color: AppConstants.softBlueTint,
                              shape: BoxShape.circle,
                            ),
                            child: const Icon(Icons.laptop_chromebook_rounded, color: AppConstants.royalBlue, size: 22),
                          ),
                          const SizedBox(width: 12),
                          const Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  'Web Admin Panel Available',
                                  style: TextStyle(fontSize: 14, fontWeight: FontWeight.bold, color: AppConstants.textPrimary),
                                ),
                                SizedBox(height: 4),
                                Text(
                                  'For complete distributor onboarding, financial year close wizards, user roles, and Excel/PDF reporting, access the web panel at https://beatpilothost.yagneshbhanani.com/admin.',
                                  style: TextStyle(fontSize: 12, color: AppConstants.textSecondary, height: 1.3),
                                ),
                              ],
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildMetricTile({
    required String label,
    required String value,
    required IconData icon,
    required Color color,
    required Color bgLight,
  }) {
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(14),
        child: Row(
          children: [
            Container(
              padding: const EdgeInsets.all(10),
              decoration: BoxDecoration(
                color: bgLight,
                borderRadius: BorderRadius.circular(10),
              ),
              child: Icon(icon, color: color, size: 22),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    value,
                    style: const TextStyle(fontSize: 18, fontWeight: FontWeight.bold, color: AppConstants.textPrimary),
                  ),
                  Text(
                    label,
                    style: const TextStyle(fontSize: 11, color: AppConstants.textSecondary),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}
