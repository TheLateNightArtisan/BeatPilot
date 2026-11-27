import 'package:flutter/material.dart';
import '../../../core/constants/app_constants.dart';
import '../../widgets/connectivity_banner.dart';

class ManagerDashboardScreen extends StatelessWidget {
  final String vendorName;
  final int todayBookings;
  final int todayCancelled;
  final int todayQty;
  final int activeExecutives;
  final int pendingSyncs;
  final bool isOnline;
  final List<Map<String, dynamic>> topProducts;
  final VoidCallback onNewBookingPressed;
  final VoidCallback onViewBookingsPressed;
  final VoidCallback onSyncCenterPressed;

  const ManagerDashboardScreen({
    super.key,
    required this.vendorName,
    required this.todayBookings,
    required this.todayCancelled,
    required this.todayQty,
    required this.activeExecutives,
    required this.pendingSyncs,
    this.isOnline = true,
    required this.topProducts,
    required this.onNewBookingPressed,
    required this.onViewBookingsPressed,
    required this.onSyncCenterPressed,
  });

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: Text(vendorName),
        actions: [
          IconButton(
            icon: const Icon(Icons.sync_rounded),
            onPressed: onSyncCenterPressed,
            tooltip: 'Sync Center',
          ),
        ],
      ),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: onNewBookingPressed,
        backgroundColor: AppConstants.primaryOrange,
        icon: const Icon(Icons.add_shopping_cart_rounded, color: Colors.white),
        label: const Text('New Booking', style: TextStyle(color: Colors.white, fontWeight: FontWeight.bold)),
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
                  // Vendor Overview Header
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      const Text(
                        'Distributor Operations',
                        style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold, color: AppConstants.textPrimary),
                      ),
                      TextButton(
                        onPressed: onViewBookingsPressed,
                        child: const Text('All Bookings'),
                      ),
                    ],
                  ),
                  const SizedBox(height: 12),

                  // 4 High-Contrast KPI Cards
                  Row(
                    children: [
                      Expanded(
                        child: _buildKpiCard(
                          label: "Today's Orders",
                          value: '$todayBookings',
                          icon: Icons.receipt_long_rounded,
                          color: AppConstants.royalBlue,
                          bgLight: AppConstants.softBlueTint,
                        ),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: _buildKpiCard(
                          label: 'Units Booked',
                          value: '$todayQty',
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
                        child: _buildKpiCard(
                          label: 'Active Execs',
                          value: '$activeExecutives',
                          icon: Icons.people_outline_rounded,
                          color: const Color(0xFF2563EB),
                          bgLight: const Color(0xFFDBEAFE),
                        ),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: _buildKpiCard(
                          label: 'Cancelled',
                          value: '$todayCancelled',
                          icon: Icons.cancel_outlined,
                          color: AppConstants.errorRed,
                          bgLight: const Color(0xFFFEE2E2),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 24),

                  // Top Selling Products Horizontal Bar List
                  Card(
                    child: Padding(
                      padding: const EdgeInsets.all(16),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Row(
                            mainAxisAlignment: MainAxisAlignment.spaceBetween,
                            children: [
                              const Text(
                                'Top 5 Products Today',
                                style: TextStyle(fontSize: 15, fontWeight: FontWeight.bold, color: AppConstants.textPrimary),
                              ),
                              const Icon(Icons.bar_chart_rounded, color: AppConstants.royalBlue, size: 20),
                            ],
                          ),
                          const SizedBox(height: 14),
                          if (topProducts.isEmpty) ...[
                            const Padding(
                              padding: EdgeInsets.symmetric(vertical: 20),
                              child: Center(
                                child: Text('No orders recorded today yet', style: TextStyle(color: AppConstants.textSecondary, fontSize: 13)),
                              ),
                            ),
                          ] else ...[
                            ...topProducts.take(5).map((p) {
                              final name = p['name'] as String? ?? 'Product';
                              final qty = p['qty'] as int? ?? 0;
                              final maxQty = topProducts.first['qty'] as int? ?? 1;
                              final ratio = maxQty > 0 ? (qty / maxQty).clamp(0.05, 1.0) : 0.05;

                              return Padding(
                                padding: const EdgeInsets.only(bottom: 12),
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Row(
                                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                                      children: [
                                        Expanded(
                                          child: Text(
                                            name,
                                            style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w600, color: AppConstants.textPrimary),
                                            maxLines: 1,
                                            overflow: TextOverflow.ellipsis,
                                          ),
                                        ),
                                        Text(
                                          '$qty units',
                                          style: const TextStyle(fontSize: 13, fontWeight: FontWeight.bold, color: AppConstants.deepBlue),
                                        ),
                                      ],
                                    ),
                                    const SizedBox(height: 6),
                                    ClipRRect(
                                      borderRadius: BorderRadius.circular(3),
                                      child: LinearProgressIndicator(
                                        value: ratio,
                                        minHeight: 6,
                                        backgroundColor: AppConstants.surfaceLight,
                                        valueColor: const AlwaysStoppedAnimation(AppConstants.royalBlue),
                                      ),
                                    ),
                                  ],
                                ),
                              );
                            }),
                          ],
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

  Widget _buildKpiCard({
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
