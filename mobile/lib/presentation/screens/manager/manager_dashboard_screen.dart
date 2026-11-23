import 'package:flutter/material.dart';
import '../../../core/constants/app_constants.dart';

class ManagerDashboardScreen extends StatelessWidget {
  final String vendorName;
  final int todayBookings;
  final int todayCancelled;
  final int todayQty;
  final int activeExecutives;
  final int pendingSyncs;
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
        backgroundColor: AppConstants.primaryTeal,
        icon: const Icon(Icons.add, color: Colors.white),
        label: const Text('New Booking', style: TextStyle(color: Colors.white, fontWeight: FontWeight.bold)),
      ),
      body: SingleChildScrollView(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            // Vendor Overview Card
            Card(
              child: Padding(
                padding: const EdgeInsets.all(16),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Text("Today's Summary", style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold)),
                    const SizedBox(height: 16),
                    Row(
                      children: [
                        Expanded(
                          child: _buildKpiTile('Bookings', '$todayBookings', AppConstants.primaryTeal),
                        ),
                        const SizedBox(width: 8),
                        Expanded(
                          child: _buildKpiTile('Units Booked', '$todayQty', AppConstants.accentAmber),
                        ),
                      ],
                    ),
                    const SizedBox(height: 8),
                    Row(
                      children: [
                        Expanded(
                          child: _buildKpiTile('Active Execs', '$activeExecutives', const Color(0xFF3B82F6)),
                        ),
                        const SizedBox(width: 8),
                        Expanded(
                          child: _buildKpiTile('Cancelled', '$todayCancelled', AppConstants.errorRed),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
            ),
            const SizedBox(height: 20),

            // Top Products Today
            Card(
              child: Padding(
                padding: const EdgeInsets.all(16),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Text('Top Selling Products', style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold)),
                    const SizedBox(height: 12),
                    if (topProducts.isEmpty)
                      const Text('No bookings recorded yet today.', style: TextStyle(color: AppConstants.textSecondary))
                    else
                      ListView.separated(
                        shrinkWrap: true,
                        physics: const NeverScrollableScrollPhysics(),
                        itemCount: topProducts.length,
                        separatorBuilder: (_, __) => const Divider(height: 12),
                        itemBuilder: (context, idx) {
                          final prod = topProducts[idx];
                          return Row(
                            children: [
                              CircleAvatar(
                                radius: 12,
                                backgroundColor: AppConstants.primaryTeal.withOpacity(0.1),
                                child: Text('${idx + 1}', style: const TextStyle(fontSize: 11, fontWeight: FontWeight.bold, color: AppConstants.primaryTeal)),
                              ),
                              const SizedBox(width: 10),
                              Expanded(
                                child: Text(prod['name'] as String, style: const TextStyle(fontWeight: FontWeight.w600)),
                              ),
                              Text(
                                '${prod['total_qty']} ${prod['unit'] ?? 'pcs'}',
                                style: const TextStyle(fontWeight: FontWeight.bold, color: AppConstants.primaryTeal),
                              ),
                            ],
                          );
                        },
                      ),
                  ],
                ),
              ),
            ),
            const SizedBox(height: 16),

            // View All Bookings Shortcut
            OutlinedButton.icon(
              onPressed: onViewBookingsPressed,
              icon: const Icon(Icons.list_alt_rounded),
              label: const Text('View All Vendor Bookings'),
              style: OutlinedButton.styleFrom(padding: const EdgeInsets.symmetric(vertical: 14)),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildKpiTile(String label, String value, Color color) {
    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: color.withOpacity(0.08),
        borderRadius: BorderRadius.circular(8),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(value, style: TextStyle(fontSize: 22, fontWeight: FontWeight.bold, color: color)),
          Text(label, style: const TextStyle(fontSize: 12, color: AppConstants.textSecondary)),
        ],
      ),
    );
  }
}
