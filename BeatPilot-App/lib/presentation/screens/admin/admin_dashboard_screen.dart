import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import '../../../core/constants/app_constants.dart';
import '../../providers/auth_provider.dart';
import '../../widgets/app_bottom_nav_bar.dart';

class AdminDashboardScreen extends ConsumerStatefulWidget {
  const AdminDashboardScreen({super.key});

  @override
  ConsumerState<AdminDashboardScreen> createState() => _AdminDashboardScreenState();
}

class _AdminDashboardScreenState extends ConsumerState<AdminDashboardScreen> {
  bool _isLoading = true;
  int _beatCount = 0;
  int _areaCount = 0;
  int _partyCount = 0;
  int _productCount = 0;
  int _execCount = 0;

  @override
  void initState() {
    super.initState();
    _loadData();
  }

  Future<void> _loadData() async {
    setState(() => _isLoading = true);
    try {
      final counts = await ref.read(masterApiProvider).getCounts();
      setState(() {
        _beatCount = (counts['beats'] as num?)?.toInt() ?? int.tryParse(counts['beats']?.toString() ?? '') ?? 0;
        _areaCount = (counts['areas'] as num?)?.toInt() ?? int.tryParse(counts['areas']?.toString() ?? '') ?? 0;
        _partyCount = (counts['parties'] as num?)?.toInt() ?? int.tryParse(counts['parties']?.toString() ?? '') ?? 0;
        _productCount = (counts['products'] as num?)?.toInt() ?? int.tryParse(counts['products']?.toString() ?? '') ?? 0;
        _execCount = (counts['executives'] as num?)?.toInt() ?? int.tryParse(counts['executives']?.toString() ?? '') ?? 0;
        _isLoading = false;
      });
    } catch (_) {
      if (mounted) setState(() => _isLoading = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: context.surfaceBg,
      bottomNavigationBar: const AppBottomNavBar(currentIndex: 0),
      appBar: AppBar(
        automaticallyImplyLeading: false,
        title: const Text('BeatPilot Enterprise'),
        actions: [
          IconButton(
            icon: const Icon(Icons.refresh_rounded),
            onPressed: _loadData,
            tooltip: 'Refresh',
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
              onRefresh: _loadData,
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Text(
                    'Head Office Overview',
                    style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold, color: context.textPrimary),
                  ),
                  Container(
                    padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                    decoration: BoxDecoration(
                      color: AppConstants.softBlueTint,
                      borderRadius: BorderRadius.circular(AppConstants.chipRadius),
                    ),
                    child: const Text(
                      'FY 2026-27',
                      style: TextStyle(fontSize: 12, fontWeight: FontWeight.bold, color: AppConstants.deepBlue),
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
                      label: 'Catalog Items',
                      value: '$_productCount',
                      icon: Icons.inventory_2_rounded,
                      color: AppConstants.primaryOrange,
                      bgLight: AppConstants.softOrangeTint,
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: _buildMetricTile(
                      label: 'Total Shops',
                      value: '$_partyCount',
                      icon: Icons.storefront_rounded,
                      color: const Color(0xFF16A34A),
                      bgLight: const Color(0xFFDCFCE7),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 12),
              Row(
                children: [
                  Expanded(
                    child: _buildMetricTile(
                      label: 'Active Beats',
                      value: '$_beatCount',
                      icon: Icons.route_outlined,
                      color: AppConstants.royalBlue,
                      bgLight: AppConstants.softBlueTint,
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: _buildMetricTile(
                      label: 'Field Execs',
                      value: '$_execCount',
                      icon: Icons.people_outline_rounded,
                      color: const Color(0xFF2563EB),
                      bgLight: const Color(0xFFDBEAFE),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 24),

              // Master Management Shortcuts
              Text(
                'Enterprise Master Data',
                style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold, color: context.textPrimary),
              ),
              const SizedBox(height: 12),
              ListTile(
                tileColor: context.cardBg,
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(AppConstants.cardRadius),
                  side: BorderSide(color: context.isDark ? AppConstants.borderDark : AppConstants.borderLight),
                ),
                leading: const Icon(Icons.route_outlined, color: AppConstants.royalBlue),
                title: Text('Setup Route Beats & Areas', style: TextStyle(fontWeight: FontWeight.bold, color: context.textPrimary)),
                subtitle: Text('$_beatCount Beats • $_areaCount Areas', style: TextStyle(fontSize: 12, color: context.textSecondary)),
                trailing: const Icon(Icons.chevron_right_rounded),
                onTap: () async {
                  await context.push('/master/beats');
                  _loadData();
                },
              ),
              const SizedBox(height: 10),
              ListTile(
                tileColor: context.cardBg,
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(AppConstants.cardRadius),
                  side: BorderSide(color: context.isDark ? AppConstants.borderDark : AppConstants.borderLight),
                ),
                leading: const Icon(Icons.inventory_2_outlined, color: AppConstants.primaryOrange),
                title: Text('Manage Product Catalog', style: TextStyle(fontWeight: FontWeight.bold, color: context.textPrimary)),
                subtitle: Text('$_productCount Active Products', style: TextStyle(fontSize: 12, color: context.textSecondary)),
                trailing: const Icon(Icons.chevron_right_rounded),
                onTap: () async {
                  await context.push('/master/products');
                  _loadData();
                },
              ),
              const SizedBox(height: 10),
              ListTile(
                tileColor: context.cardBg,
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(AppConstants.cardRadius),
                  side: BorderSide(color: context.isDark ? AppConstants.borderDark : AppConstants.borderLight),
                ),
                leading: const Icon(Icons.storefront_outlined, color: Color(0xFF16A34A)),
                title: Text('Manage Retailers & Parties', style: TextStyle(fontWeight: FontWeight.bold, color: context.textPrimary)),
                subtitle: Text('$_partyCount Registered Retailers', style: TextStyle(fontSize: 12, color: context.textSecondary)),
                trailing: const Icon(Icons.chevron_right_rounded),
                onTap: () async {
                  await context.push('/master/parties');
                  _loadData();
                },
              ),
              const SizedBox(height: 10),
              ListTile(
                tileColor: context.cardBg,
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(AppConstants.cardRadius),
                  side: BorderSide(color: context.isDark ? AppConstants.borderDark : AppConstants.borderLight),
                ),
                leading: const Icon(Icons.badge_outlined, color: Color(0xFF2563EB)),
                title: Text('Manage Booking Staff', style: TextStyle(fontWeight: FontWeight.bold, color: context.textPrimary)),
                subtitle: Text('$_execCount Booking Executives', style: TextStyle(fontSize: 12, color: context.textSecondary)),
                trailing: const Icon(Icons.chevron_right_rounded),
                onTap: () async {
                  await context.push('/master/executives');
                  _loadData();
                },
              ),
              const SizedBox(height: 24),

              // Web Admin Guidance Card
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
                              'Full Web Admin Panel',
                              style: TextStyle(fontSize: 14, fontWeight: FontWeight.bold, color: context.textPrimary),
                            ),
                            const SizedBox(height: 4),
                            Text(
                              'Manage distributor onboarding, FY roll-overs, and generate full analytical audit reports via desktop portal.',
                              style: TextStyle(fontSize: 12, color: context.textSecondary, height: 1.3),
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
