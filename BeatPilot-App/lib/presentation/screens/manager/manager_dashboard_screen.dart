import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import '../../../core/constants/app_constants.dart';
import '../../providers/auth_provider.dart';
import '../../widgets/app_bottom_nav_bar.dart';

class ManagerDashboardScreen extends ConsumerStatefulWidget {
  const ManagerDashboardScreen({super.key});

  @override
  ConsumerState<ManagerDashboardScreen> createState() => _ManagerDashboardScreenState();
}

class _ManagerDashboardScreenState extends ConsumerState<ManagerDashboardScreen> {
  bool _isLoading = true;
  int _beatCount = 0;
  int _areaCount = 0;
  int _partyCount = 0;
  int _productCount = 0;
  int _execCount = 0;

  int _todayBookings = 0;
  int _todayQty = 0;
  int _todayCancelled = 0;

  @override
  void initState() {
    super.initState();
    _loadDashboardData();
  }

  Future<void> _loadDashboardData() async {
    setState(() => _isLoading = true);
    try {
      final masterApi = ref.read(masterApiProvider);
      final counts = await masterApi.getCounts();
      setState(() {
        _beatCount = (counts['beats'] as num?)?.toInt() ?? int.tryParse(counts['beats']?.toString() ?? '') ?? 0;
        _areaCount = (counts['areas'] as num?)?.toInt() ?? int.tryParse(counts['areas']?.toString() ?? '') ?? 0;
        _partyCount = (counts['parties'] as num?)?.toInt() ?? int.tryParse(counts['parties']?.toString() ?? '') ?? 0;
        _productCount = (counts['products'] as num?)?.toInt() ?? int.tryParse(counts['products']?.toString() ?? '') ?? 0;
        _execCount = (counts['executives'] as num?)?.toInt() ?? int.tryParse(counts['executives']?.toString() ?? '') ?? 0;
        _isLoading = false;
      });
    } catch (e) {
      if (mounted) setState(() => _isLoading = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final authState = ref.watch(authNotifierProvider);
    final vendorName = authState.name ?? 'Distributor Portal';

    return Scaffold(
      backgroundColor: context.surfaceBg,
      bottomNavigationBar: const AppBottomNavBar(currentIndex: 0),
      appBar: AppBar(
        automaticallyImplyLeading: false,
        title: Text(vendorName),
        actions: [
          IconButton(
            icon: const Icon(Icons.refresh_rounded),
            onPressed: _loadDashboardData,
            tooltip: 'Refresh Data',
          ),
          IconButton(
            icon: const Icon(Icons.sync_rounded),
            onPressed: () => context.push('/sync-center'),
            tooltip: 'Sync Center',
          ),
          IconButton(
            icon: const Icon(Icons.logout_rounded, color: AppConstants.errorRed),
            onPressed: _confirmLogout,
            tooltip: 'Logout',
          ),
        ],
      ),
      body: _isLoading
          ? const Center(child: CircularProgressIndicator(strokeWidth: 2.5))
          : RefreshIndicator(
              onRefresh: _loadDashboardData,
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              // Distributor Operations Header
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Text(
                    'Distributor Operations',
                    style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold, color: context.textPrimary),
                  ),
                  TextButton(
                    onPressed: () => context.push('/executive/history'),
                    child: const Text('All Bookings'),
                  ),
                ],
              ),
              const SizedBox(height: 12),

              // KPI Cards
              Row(
                children: [
                  Expanded(
                    child: _buildKpiCard(
                      label: "Today's Orders",
                      value: '$_todayBookings',
                      icon: Icons.receipt_long_rounded,
                      color: AppConstants.royalBlue,
                      bgLight: AppConstants.softBlueTint,
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: _buildKpiCard(
                      label: 'Units Booked',
                      value: '$_todayQty',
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
                      value: '$_execCount',
                      icon: Icons.people_outline_rounded,
                      color: const Color(0xFF2563EB),
                      bgLight: const Color(0xFFDBEAFE),
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: _buildKpiCard(
                      label: 'Cancelled',
                      value: '$_todayCancelled',
                      icon: Icons.cancel_outlined,
                      color: AppConstants.errorRed,
                      bgLight: const Color(0xFFFEE2E2),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 24),

              // Master Data Quick Setup Section
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Text(
                    'Master Data & Setup',
                    style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold, color: context.textPrimary),
                  ),
                  Text(
                    'Tap to view / add',
                    style: TextStyle(fontSize: 11, color: context.textSecondary),
                  ),
                ],
              ),
              const SizedBox(height: 10),

              // 4 Master Data Navigation Tiles
              Row(
                children: [
                  Expanded(
                    child: _buildSetupTile(
                      title: 'Route Beats',
                      subtitle: '$_beatCount Beats • $_areaCount Areas',
                      icon: Icons.route_outlined,
                      color: AppConstants.royalBlue,
                      onTap: () async {
                        await context.push('/master/beats');
                        _loadDashboardData();
                      },
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: _buildSetupTile(
                      title: 'Products',
                      subtitle: '$_productCount in Catalog',
                      icon: Icons.inventory_2_outlined,
                      color: AppConstants.primaryOrange,
                      onTap: () async {
                        await context.push('/master/products');
                        _loadDashboardData();
                      },
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 12),
              Row(
                children: [
                  Expanded(
                    child: _buildSetupTile(
                      title: 'Retailers / Shops',
                      subtitle: '$_partyCount Registered',
                      icon: Icons.storefront_outlined,
                      color: const Color(0xFF16A34A),
                      onTap: () async {
                        await context.push('/master/parties');
                        _loadDashboardData();
                      },
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: _buildSetupTile(
                      title: 'Booking Staff',
                      subtitle: '$_execCount Executives',
                      icon: Icons.badge_outlined,
                      color: const Color(0xFF2563EB),
                      onTap: () async {
                        await context.push('/master/executives');
                        _loadDashboardData();
                      },
                    ),
                  ),
                ],
              ),

              const SizedBox(height: 24),

              // Web Admin Panel Guidance Card
              Card(
                color: context.isDark ? AppConstants.surfaceDark : const Color(0xFFF8FAFC),
                child: Padding(
                  padding: const EdgeInsets.all(16),
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Container(
                        padding: const EdgeInsets.all(8),
                        decoration: BoxDecoration(
                          color: context.isDark ? const Color(0xFF334155) : AppConstants.softBlueTint,
                          shape: BoxShape.circle,
                        ),
                        child: const Icon(Icons.laptop_chromebook_rounded, color: AppConstants.royalBlue, size: 22),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              'Web ERP & Bulk Excel Import',
                              style: TextStyle(fontSize: 14, fontWeight: FontWeight.bold, color: context.textPrimary),
                            ),
                            const SizedBox(height: 4),
                            Text(
                              'Bulk import your parties/retailers and product catalog from Excel spreadsheets anytime on the desktop portal.',
                              style: TextStyle(fontSize: 12, color: context.textSecondary, height: 1.3),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
              ),

              const SizedBox(height: 32),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildSetupTile({
    required String title,
    required String subtitle,
    required IconData icon,
    required Color color,
    required VoidCallback onTap,
  }) {
    return Card(
      color: context.cardBg,
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(AppConstants.cardRadius),
        child: Padding(
          padding: const EdgeInsets.all(14),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Icon(icon, color: color, size: 24),
                  const Icon(Icons.chevron_right_rounded, size: 18, color: AppConstants.textSecondary),
                ],
              ),
              const SizedBox(height: 10),
              Text(
                title,
                style: TextStyle(fontSize: 14, fontWeight: FontWeight.bold, color: context.textPrimary),
              ),
              const SizedBox(height: 2),
              Text(
                subtitle,
                style: TextStyle(fontSize: 11, color: context.textSecondary),
              ),
            ],
          ),
        ),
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
              child: Icon(icon, color: color, size: 22),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    value,
                    style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold, color: context.textPrimary),
                  ),
                  Text(
                    label,
                    style: TextStyle(fontSize: 11, color: context.textSecondary),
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
