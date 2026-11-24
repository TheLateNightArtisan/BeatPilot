import 'package:flutter/material.dart';
import '../../../core/constants/app_constants.dart';
import '../../widgets/connectivity_banner.dart';
import '../../widgets/status_badge.dart';

class ExecutiveHomeScreen extends StatelessWidget {
  final String executiveName;
  final String assignedBeat;
  final int visitedShops;
  final int totalShops;
  final int todayBookingsCount;
  final int todayTotalQty;
  final int pendingSyncCount;
  final bool isOnline;
  final bool isSyncing;
  final List<Map<String, dynamic>> recentBookings;
  final VoidCallback onNewBookingPressed;
  final VoidCallback onSyncCenterPressed;
  final VoidCallback onBookingHistoryPressed;
  final Function(String bookingId) onBookingTapped;

  const ExecutiveHomeScreen({
    super.key,
    this.executiveName = 'Field Executive',
    this.assignedBeat = 'Central Market Beat',
    this.visitedShops = 8,
    this.totalShops = 14,
    required this.todayBookingsCount,
    required this.todayTotalQty,
    required this.pendingSyncCount,
    this.isOnline = true,
    this.isSyncing = false,
    this.recentBookings = const [],
    required this.onNewBookingPressed,
    required this.onSyncCenterPressed,
    required this.onBookingHistoryPressed,
    required this.onBookingTapped,
  });

  @override
  Widget build(BuildContext context) {
    final connectivityState = isSyncing
        ? ConnectivityState.syncing
        : (!isOnline ? ConnectivityState.offline : ConnectivityState.online);

    return Scaffold(
      appBar: AppBar(
        title: const Text('BeatPilot'),
        actions: [
          // Outbox Sync Icon with Badge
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
                    constraints: const BoxConstraints(minWidth: 16, minHeight: 16),
                    alignment: Alignment.center,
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
          IconButton(
            icon: const Icon(Icons.history_rounded),
            onPressed: onBookingHistoryPressed,
            tooltip: 'Booking History',
          ),
        ],
      ),
      body: Column(
        children: [
          // Persistent Ambient Connectivity Banner
          ConnectivityBanner(
            state: connectivityState,
            pendingCount: pendingSyncCount,
            onTap: onSyncCenterPressed,
          ),

          // Main Scrollable Dashboard Content
          Expanded(
            child: SingleChildScrollView(
              padding: const EdgeInsets.all(16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  // Greeting & Date Header
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    crossAxisAlignment: CrossAxisAlignment.baseline,
                    textBaseline: TextBaseline.alphabetic,
                    children: [
                      Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            'Namaste, $executiveName 👋',
                            style: const TextStyle(
                              fontSize: 20,
                              fontWeight: FontWeight.bold,
                              color: AppConstants.textPrimary,
                            ),
                          ),
                          const SizedBox(height: 2),
                          const Text(
                            'Ready for today\'s market visits',
                            style: TextStyle(
                              fontSize: 13,
                              color: AppConstants.textSecondary,
                            ),
                          ),
                        ],
                      ),
                      Container(
                        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                        decoration: BoxDecoration(
                          color: AppConstants.primaryTeal.withOpacity(0.08),
                          borderRadius: BorderRadius.circular(AppConstants.chipRadius),
                        ),
                        child: Text(
                          isOnline ? '● Online' : '○ Offline',
                          style: TextStyle(
                            fontSize: 11,
                            fontWeight: FontWeight.bold,
                            color: isOnline ? AppConstants.successGreen : AppConstants.accentAmber,
                          ),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 16),

                  // Today's Route Hero Card
                  Card(
                    color: AppConstants.primaryTealDark,
                    child: Padding(
                      padding: const EdgeInsets.all(16),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Row(
                            mainAxisAlignment: MainAxisAlignment.spaceBetween,
                            children: [
                              Row(
                                children: [
                                  const Icon(Icons.route_rounded, color: AppConstants.primaryTealLight, size: 20),
                                  const SizedBox(width: 8),
                                  const Text(
                                    'TODAY\'S ASSIGNED BEAT',
                                    style: TextStyle(
                                      color: AppConstants.primaryTealLight,
                                      fontSize: 11,
                                      fontWeight: FontWeight.bold,
                                      letterSpacing: 0.8,
                                    ),
                                  ),
                                ],
                              ),
                              Text(
                                '$visitedShops / $totalShops Shops',
                                style: const TextStyle(
                                  color: Colors.white,
                                  fontSize: 12,
                                  fontWeight: FontWeight.w600,
                                ),
                              ),
                            ],
                          ),
                          const SizedBox(height: 8),
                          Text(
                            assignedBeat,
                            style: const TextStyle(
                              color: Colors.white,
                              fontSize: 17,
                              fontWeight: FontWeight.bold,
                            ),
                          ),
                          const SizedBox(height: 12),
                          ClipRRect(
                            borderRadius: BorderRadius.circular(4),
                            child: LinearProgressIndicator(
                              value: totalShops > 0 ? (visitedShops / totalShops).clamp(0.0, 1.0) : 0,
                              minHeight: 6,
                              backgroundColor: Colors.white.withOpacity(0.2),
                              valueColor: const AlwaysStoppedAnimation<Color>(AppConstants.accentAmber),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                  const SizedBox(height: 16),

                  // Today's Activity KPI Cards
                  Row(
                    children: [
                      Expanded(
                        child: _buildKpiTile(
                          label: "Today's Orders",
                          value: '$todayBookingsCount',
                          icon: Icons.receipt_long_rounded,
                          color: AppConstants.primaryTeal,
                          bgLight: const Color(0xFFCCFBF1),
                        ),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: _buildKpiTile(
                          label: 'Total Qty',
                          value: '$todayTotalQty',
                          icon: Icons.inventory_2_rounded,
                          color: AppConstants.accentAmber,
                          bgLight: const Color(0xFFFEF3C7),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 20),

                  // Prominent High-Contrast Primary CTA Button
                  ElevatedButton.icon(
                    onPressed: onNewBookingPressed,
                    icon: const Icon(Icons.add_shopping_cart_rounded, size: 22, color: Colors.white),
                    label: const Text(
                      'Create New Booking',
                      style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold, color: Colors.white),
                    ),
                    style: ElevatedButton.styleFrom(
                      backgroundColor: AppConstants.primaryTeal,
                      padding: const EdgeInsets.symmetric(vertical: 16),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(AppConstants.buttonRadius),
                      ),
                      elevation: 2,
                    ),
                  ),
                  const SizedBox(height: 24),

                  // Recent Bookings Header
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      const Text(
                        'Recent Bookings',
                        style: TextStyle(
                          fontSize: 16,
                          fontWeight: FontWeight.bold,
                          color: AppConstants.textPrimary,
                        ),
                      ),
                      TextButton(
                        onPressed: onBookingHistoryPressed,
                        child: const Text('View All'),
                      ),
                    ],
                  ),
                  const SizedBox(height: 8),

                  // Recent Bookings List
                  if (recentBookings.isEmpty) ...[
                    Card(
                      child: Padding(
                        padding: const EdgeInsets.all(24),
                        child: Column(
                          children: [
                            Icon(Icons.inventory_2_outlined, size: 40, color: AppConstants.textTertiary),
                            const SizedBox(height: 12),
                            const Text(
                              'No bookings taken yet today',
                              style: TextStyle(fontSize: 14, fontWeight: FontWeight.w600, color: AppConstants.textPrimary),
                            ),
                            const SizedBox(height: 4),
                            const Text(
                              'Tap "Create New Booking" to take your first retailer order',
                              textAlign: TextAlign.center,
                              style: TextStyle(fontSize: 12, color: AppConstants.textSecondary),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ] else ...[
                    ListView.separated(
                      shrinkWrap: true,
                      physics: const NeverScrollableScrollPhysics(),
                      itemCount: recentBookings.length.clamp(0, 5),
                      separatorBuilder: (_, __) => const SizedBox(height: 8),
                      itemBuilder: (context, index) {
                        final b = recentBookings[index];
                        final id = b['id'] as String? ?? '';
                        final bookingNo = b['booking_no'] as String? ?? 'Offline (Pending)';
                        final partyName = b['party_name'] as String? ?? 'Customer';
                        final totalQty = b['total_qty'] as int? ?? 0;
                        final status = b['status'] as String? ?? 'pending';

                        return Card(
                          child: InkWell(
                            onTap: () => onBookingTapped(id),
                            borderRadius: BorderRadius.circular(AppConstants.cardRadius),
                            child: Padding(
                              padding: const EdgeInsets.all(14),
                              child: Row(
                                children: [
                                  Container(
                                    width: 40,
                                    height: 40,
                                    decoration: BoxDecoration(
                                      color: AppConstants.primaryTeal.withOpacity(0.08),
                                      borderRadius: BorderRadius.circular(8),
                                    ),
                                    alignment: Alignment.center,
                                    child: const Icon(Icons.receipt_rounded, color: AppConstants.primaryTeal, size: 20),
                                  ),
                                  const SizedBox(width: 12),
                                  Expanded(
                                    child: Column(
                                      crossAxisAlignment: CrossAxisAlignment.start,
                                      children: [
                                        Text(
                                          partyName,
                                          style: const TextStyle(
                                            fontSize: 14,
                                            fontWeight: FontWeight.bold,
                                            color: AppConstants.textPrimary,
                                          ),
                                          maxLines: 1,
                                          overflow: TextOverflow.ellipsis,
                                        ),
                                        const SizedBox(height: 2),
                                        Text(
                                          '$bookingNo • $totalQty units',
                                          style: const TextStyle(fontSize: 12, color: AppConstants.textSecondary),
                                        ),
                                      ],
                                    ),
                                  ),
                                  const SizedBox(width: 8),
                                  StatusBadge(status: status, compact: true),
                                ],
                              ),
                            ),
                          ),
                        );
                      },
                    ),
                  ],
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildKpiTile({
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
              child: Icon(icon, color: color, size: 24),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    value,
                    style: const TextStyle(
                      fontSize: 20,
                      fontWeight: FontWeight.bold,
                      color: AppConstants.textPrimary,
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
            ),
          ],
        ),
      ),
    );
  }
}
