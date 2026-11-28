import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import '../../../core/constants/app_constants.dart';
import '../../providers/auth_provider.dart';
import '../../providers/booking_provider.dart';
import '../../widgets/app_bottom_nav_bar.dart';
import '../../widgets/connectivity_banner.dart';
import '../../widgets/status_badge.dart';

import '../../../../data/repositories/booking_repository.dart';

class ExecutiveHomeScreen extends ConsumerStatefulWidget {
  const ExecutiveHomeScreen({super.key});

  @override
  ConsumerState<ExecutiveHomeScreen> createState() => _ExecutiveHomeScreenState();
}

class _ExecutiveHomeScreenState extends ConsumerState<ExecutiveHomeScreen> with WidgetsBindingObserver {
  int _visitedShops = 0;
  int _totalShops = 0;
  int _todayBookingsCount = 0;
  int _todayTotalQty = 0;
  int _todayTotalLoose = 0;
  int _pendingSyncCount = 0;
  bool _isOnline = true;
  bool _isLoadingBookings = false;
  List<Map<String, dynamic>> _recentBookings = [];

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _loadBookings();
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) {
      _loadBookings();
    }
  }

  Future<void> _loadBookings() async {
    setState(() => _isLoadingBookings = true);
    try {
      final authState = ref.read(authNotifierProvider);
      final execId = authState.userId;
      final repo = ref.read(bookingRepositoryProvider);
      final summary = await repo.getTodaySummary(executiveId: execId);
      final allBookings = await repo.getExecutiveBookings(executiveId: execId);

      if (mounted) {
        setState(() {
          _todayBookingsCount = (summary['count'] as num?)?.toInt() ?? int.tryParse(summary['count']?.toString() ?? '') ?? 0;
          _todayTotalQty = (summary['total_units'] as num?)?.toInt() ?? int.tryParse(summary['total_units']?.toString() ?? '') ?? 0;
          _todayTotalLoose = (summary['total_loose'] as num?)?.toInt() ?? int.tryParse(summary['total_loose']?.toString() ?? '') ?? 0;
          _recentBookings = allBookings.take(10).toList();
          _pendingSyncCount = allBookings.where((b) => b['status'] == 'pending').length;
          _isLoadingBookings = false;
        });
      }
    } catch (_) {
      if (mounted) setState(() => _isLoadingBookings = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    ref.listen<int>(bookingRevisionProvider, (_, __) {
      _loadBookings();
    });

    final authState = ref.watch(authNotifierProvider);
    final executiveName = authState.name ?? 'Field Executive';

    return Scaffold(
      backgroundColor: context.surfaceBg,
      bottomNavigationBar: const AppBottomNavBar(currentIndex: 0),
      appBar: AppBar(
        automaticallyImplyLeading: false,
        title: const Text('BeatPilot Field Sales'),
        actions: [
          IconButton(
            icon: const Icon(Icons.sync_rounded),
            onPressed: () => context.push('/sync-center'),
            tooltip: 'Sync Center',
          ),
          IconButton(
            icon: const Icon(Icons.history_rounded),
            onPressed: () => context.push('/executive/history'),
            tooltip: 'Booking History',
          ),
          IconButton(
            icon: const Icon(Icons.logout_rounded, color: AppConstants.errorRed),
            onPressed: _confirmLogout,
            tooltip: 'Logout',
          ),
        ],
      ),
      body: Column(
        children: [
          ConnectivityBanner(
            state: _isOnline ? ConnectivityState.online : ConnectivityState.offline,
            pendingCount: _pendingSyncCount,
            onTap: () => context.push('/sync-center'),
          ),
          Expanded(
            child: RefreshIndicator(
              onRefresh: _loadBookings,
              child: SingleChildScrollView(
                physics: const AlwaysScrollableScrollPhysics(),
                padding: const EdgeInsets.all(16),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                  // Greeting & Date Header
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            'Namaste, $executiveName 👋',
                            style: TextStyle(
                              fontSize: 18,
                              fontWeight: FontWeight.bold,
                              color: context.textPrimary,
                            ),
                          ),
                          const SizedBox(height: 2),
                          Text(
                            'Ready for market orders',
                            style: TextStyle(
                              fontSize: 12,
                              color: context.textSecondary,
                            ),
                          ),
                        ],
                      ),
                      Container(
                        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                        decoration: BoxDecoration(
                          color: AppConstants.softBlueTint,
                          borderRadius: BorderRadius.circular(AppConstants.chipRadius),
                        ),
                        child: Text(
                          _isOnline ? '● Online' : '○ Offline',
                          style: TextStyle(
                            fontSize: 11,
                            fontWeight: FontWeight.bold,
                            color: _isOnline ? AppConstants.successGreen : AppConstants.primaryOrange,
                          ),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 16),

                  // Today's Route Card
                  Card(
                    color: AppConstants.deepBlue,
                    child: Padding(
                      padding: const EdgeInsets.all(16),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Row(
                            mainAxisAlignment: MainAxisAlignment.spaceBetween,
                            children: [
                              const Row(
                                children: [
                                  Icon(Icons.route_rounded, color: AppConstants.accentYellow, size: 20),
                                  SizedBox(width: 8),
                                  Text(
                                    'ACTIVE ROUTE BEAT',
                                    style: TextStyle(
                                      color: AppConstants.accentYellow,
                                      fontSize: 11,
                                      fontWeight: FontWeight.bold,
                                      letterSpacing: 0.8,
                                    ),
                                  ),
                                ],
                              ),
                              Text(
                                '$_visitedShops / $_totalShops shops',
                                style: const TextStyle(color: Colors.white70, fontSize: 11),
                              ),
                            ],
                          ),
                          const SizedBox(height: 8),
                          const Text(
                            'Market Route Beat',
                            style: TextStyle(
                              color: Colors.white,
                              fontSize: 18,
                              fontWeight: FontWeight.bold,
                            ),
                          ),
                          const SizedBox(height: 14),
                          LinearProgressIndicator(
                            value: _totalShops > 0 ? (_visitedShops / _totalShops).clamp(0.0, 1.0) : 0.0,
                            backgroundColor: Colors.white.withOpacity(0.15),
                            valueColor: const AlwaysStoppedAnimation(AppConstants.primaryOrange),
                            minHeight: 6,
                          ),
                        ],
                      ),
                    ),
                  ),
                  const SizedBox(height: 16),

                  // KPI Row
                  Row(
                    children: [
                      Expanded(
                        child: _buildKpiTile(
                          context: context,
                          label: "Today's Orders",
                          value: '$_todayBookingsCount',
                          icon: Icons.receipt_long_rounded,
                          color: AppConstants.royalBlue,
                          bgLight: AppConstants.softBlueTint,
                        ),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: _buildKpiTile(
                          context: context,
                          label: 'Total Units',
                          value: _todayTotalLoose > 0 ? '$_todayTotalQty + $_todayTotalLoose l' : '$_todayTotalQty',
                          icon: Icons.inventory_2_rounded,
                          color: AppConstants.primaryOrange,
                          bgLight: AppConstants.softOrangeTint,
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 24),

                  // Recent Orders Section
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Text(
                        'Recent Bookings',
                        style: TextStyle(
                          fontSize: 16,
                          fontWeight: FontWeight.bold,
                          color: context.textPrimary,
                        ),
                      ),
                      if (_recentBookings.isNotEmpty)
                        TextButton(
                          onPressed: () => context.push('/executive/history'),
                          child: const Text('View All'),
                        ),
                    ],
                  ),
                  const SizedBox(height: 10),

                  if (_isLoadingBookings) ...[
                    const Center(
                      child: Padding(
                        padding: EdgeInsets.all(32),
                        child: CircularProgressIndicator(strokeWidth: 2.5),
                      ),
                    ),
                  ] else if (_recentBookings.isEmpty) ...[
                    Card(
                      color: context.cardBg,
                      child: Padding(
                        padding: const EdgeInsets.symmetric(vertical: 36, horizontal: 20),
                        child: Column(
                          children: [
                            const Icon(Icons.shopping_bag_outlined, size: 48, color: AppConstants.primaryOrange),
                            const SizedBox(height: 14),
                            Text(
                              'No Orders Booked Today',
                              style: TextStyle(
                                fontSize: 16,
                                fontWeight: FontWeight.bold,
                                color: context.textPrimary,
                              ),
                            ),
                            const SizedBox(height: 6),
                            Text(
                              'Tap the "+ New Booking" button below to select a retailer shop and take your first order.',
                              textAlign: TextAlign.center,
                              style: TextStyle(
                                fontSize: 12,
                                color: context.textSecondary,
                                height: 1.4,
                              ),
                            ),
                            const SizedBox(height: 18),
                            ElevatedButton.icon(
                              onPressed: () => context.push('/executive/new/party'),
                              icon: const Icon(Icons.add_shopping_cart_rounded),
                              label: const Text('Start First Booking'),
                              style: ElevatedButton.styleFrom(
                                backgroundColor: AppConstants.deepBlue,
                                foregroundColor: Colors.white,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ] else ...[
                    ListView.builder(
                      shrinkWrap: true,
                      physics: const NeverScrollableScrollPhysics(),
                      itemCount: _recentBookings.length,
                      itemBuilder: (ctx, i) {
                        final b = _recentBookings[i];
                        return Card(
                          color: context.cardBg,
                          margin: const EdgeInsets.only(bottom: 10),
                          child: ListTile(
                            title: Text(
                              b['party_name'] ?? 'Retailer',
                              style: TextStyle(fontWeight: FontWeight.bold, color: context.textPrimary),
                            ),
                            subtitle: Builder(
                              builder: (context) {
                                final totalQty = (b['total_qty'] as num?)?.toInt() ?? 0;
                                final totalLoose = (b['total_loose_qty'] as num?)?.toInt() ?? 0;
                                final qtyDesc = totalLoose > 0 ? '$totalQty units + $totalLoose loose' : '$totalQty units';
                                return Text(
                                  '${b['booking_no'] ?? 'Draft'} • $qtyDesc',
                                  style: TextStyle(fontSize: 12, color: context.textSecondary),
                                );
                              },
                            ),
                            trailing: StatusBadge(status: b['status'] ?? 'synced', compact: true),
                            onTap: () => context.push('/executive/booking/${b['id']}', extra: b),
                          ),
                        );
                      },
                    ),
                  ],

                  const SizedBox(height: 60),
                ],
              ),
            ),
          ),
        ),
        ],
      ),
    );
  }

  Widget _buildKpiTile({
    required BuildContext context,
    required String label,
    required String value,
    required IconData icon,
    required Color color,
    required Color bgLight,
  }) {
    return Card(
      color: context.cardBg,
      child: Padding(
        padding: const EdgeInsets.all(14),
        child: Row(
          children: [
            Container(
              padding: const EdgeInsets.all(10),
              decoration: BoxDecoration(
                color: context.isDark ? color.withOpacity(0.2) : bgLight,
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
                    style: TextStyle(
                      fontSize: 20,
                      fontWeight: FontWeight.bold,
                      color: context.textPrimary,
                    ),
                  ),
                  Text(
                    label,
                    style: TextStyle(
                      fontSize: 12,
                      color: context.textSecondary,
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

  void _confirmLogout() {
    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(AppConstants.cardRadius)),
        title: const Text('Confirm Logout', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 16)),
        content: const Text('Are you sure you want to log out from BeatPilot?'),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: const Text('Cancel'),
          ),
          ElevatedButton(
            style: ElevatedButton.styleFrom(backgroundColor: AppConstants.errorRed),
            onPressed: () async {
              Navigator.pop(ctx);
              await ref.read(authNotifierProvider.notifier).logout();
              if (mounted) {
                context.go('/login');
              }
            },
            child: const Text('Logout', style: TextStyle(color: Colors.white, fontWeight: FontWeight.bold)),
          ),
        ],
      ),
    );
  }
}
