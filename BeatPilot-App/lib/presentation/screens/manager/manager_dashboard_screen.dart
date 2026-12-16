import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import '../../../core/constants/app_constants.dart';
import '../../providers/auth_provider.dart';
import '../../providers/booking_provider.dart';
import '../../providers/notification_provider.dart';
import '../../widgets/export_register_sheet.dart';
import '../../widgets/home_analytics_section.dart';
import '../../widgets/notification_bell_button.dart';
import '../bookings/quarantined_bookings_screen.dart';

class ManagerDashboardScreen extends ConsumerStatefulWidget {
  const ManagerDashboardScreen({super.key});

  @override
  ConsumerState<ManagerDashboardScreen> createState() => _ManagerDashboardScreenState();
}

class _ManagerDashboardScreenState extends ConsumerState<ManagerDashboardScreen> {
  bool _isLoading = true;
  bool _isAnalyticsLoading = false;
  String _selectedPeriod = 'week';

  int _beatCount = 0;
  int _areaCount = 0;
  int _partyCount = 0;
  int _productCount = 0;
  int _execCount = 0;

  int _todayBookings = 0;
  int _todayQty = 0;
  int _quarantinedCount = 0;
  Map<String, dynamic> _overview = {};

  @override
  void initState() {
    super.initState();
    _loadDashboardData();
  }

  Future<void> _loadDashboardData() async {
    setState(() => _isLoading = true);
    try {
      final masterApi = ref.read(masterApiProvider);
      ref.read(notificationsProvider.notifier).loadNotifications(silent: true);
      final results = await Future.wait<dynamic>([
        masterApi.getCounts(),
        masterApi.getDashboardOverview(period: _selectedPeriod).catchError((_) => <String, dynamic>{}),
        masterApi.getQuarantinedBookings().catchError((_) => <Map<String, dynamic>>[]),
      ]);
      final counts = Map<String, dynamic>.from(results[0] as Map);
      final overview = Map<String, dynamic>.from(results[1] as Map);
      final quarantined = results[2] as List;
      final summary = overview['summary'] is Map
          ? Map<String, dynamic>.from(overview['summary'] as Map)
          : <String, dynamic>{};

      if (!mounted) return;
      setState(() {
        _beatCount = (counts['beats'] as num?)?.toInt() ?? int.tryParse(counts['beats']?.toString() ?? '') ?? 0;
        _areaCount = (counts['areas'] as num?)?.toInt() ?? int.tryParse(counts['areas']?.toString() ?? '') ?? 0;
        _partyCount = (counts['parties'] as num?)?.toInt() ?? int.tryParse(counts['parties']?.toString() ?? '') ?? 0;
        _productCount = (counts['products'] as num?)?.toInt() ?? int.tryParse(counts['products']?.toString() ?? '') ?? 0;
        _execCount = (counts['executives'] as num?)?.toInt() ?? int.tryParse(counts['executives']?.toString() ?? '') ?? 0;
        _todayBookings = (summary['today_orders'] as num?)?.toInt() ?? int.tryParse(summary['today_orders']?.toString() ?? '') ?? 0;
        _todayQty = (summary['today_units'] as num?)?.toInt() ?? int.tryParse(summary['today_units']?.toString() ?? '') ?? 0;
        _quarantinedCount = quarantined.length;
        _overview = overview;
        _isLoading = false;
      });
    } catch (e) {
      if (mounted) setState(() => _isLoading = false);
    }
  }

  Future<void> _onPeriodChanged(String period) async {
    setState(() {
      _selectedPeriod = period;
      _isAnalyticsLoading = true;
    });
    try {
      final overview = await ref.read(masterApiProvider).getDashboardOverview(period: period);
      if (mounted) {
        setState(() {
          _overview = overview;
          _isAnalyticsLoading = false;
        });
      }
    } catch (_) {
      if (mounted) setState(() => _isAnalyticsLoading = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    ref.listen<int>(bookingRevisionProvider, (_, __) {
      _loadDashboardData();
    });

    final authState = ref.watch(authNotifierProvider);
    final userName = authState.name ?? 'Distributor Admin';
    final businessName = (authState.tenantName != null && authState.tenantName!.isNotEmpty)
        ? authState.tenantName!
        : 'Distributor Portal';

    return Scaffold(
      backgroundColor: context.surfaceBg,
      appBar: AppBar(
        automaticallyImplyLeading: false,
        title: Text(businessName),
        actions: [
          IconButton(
            icon: const Icon(Icons.file_download_outlined),
            onPressed: () => ExportRegisterSheet.show(context),
            tooltip: 'Export Daily / Weekly Register',
          ),
          const NotificationBellButton(),
          IconButton(
            icon: const Icon(Icons.refresh_rounded),
            onPressed: _loadDashboardData,
            tooltip: 'Refresh Data',
          ),
          IconButton(
            icon: const Icon(Icons.sync_rounded),
            onPressed: () => context.go('/sync-center'),
            tooltip: 'Sync Center',
          ),
          IconButton(
            icon: const Icon(Icons.person_outline_rounded),
            onPressed: () => context.push('/profile'),
            tooltip: 'Profile',
          ),
        ],
      ),
      body: _isLoading
          ? const Center(child: CircularProgressIndicator(strokeWidth: 2.5))
          : RefreshIndicator(
              onRefresh: _loadDashboardData,
              child: SingleChildScrollView(
                physics: const AlwaysScrollableScrollPhysics(),
                padding: const EdgeInsets.all(16),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    // Welcome & Business Name Header
                    HomeWelcomeBanner(
                      userName: userName,
                      businessName: businessName,
                      roleLabel: 'Distributor Admin',
                      badgeText: authState.isDemoMode ? 'DEMO MODE' : null,
                    ),
                    const SizedBox(height: 18),

                    if (_quarantinedCount > 0)
                      QuarantineAlertCard(
                        count: _quarantinedCount,
                        onTap: () async {
                          await context.push('/bookings/quarantined');
                          _loadDashboardData();
                        },
                      ),

                    // Distributor Operations Header
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        Text(
                          'Distributor Operations',
                          style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold, color: context.textPrimary),
                        ),
                        TextButton(
                          onPressed: () => context.go('/executive/history'),
                          child: const Text('All Bookings'),
                        ),
                      ],
                    ),
                    const SizedBox(height: 10),

                    // Clickable KPI Cards
                    Row(
                      children: [
                        Expanded(
                          child: _buildKpiCard(
                            label: "Today's Orders",
                            value: '$_todayBookings',
                            icon: Icons.receipt_long_rounded,
                            color: context.brandPrimary,
                            bgLight: AppConstants.softBlueTint,
                            onTap: () => context.go('/executive/history'),
                          ),
                        ),
                        const SizedBox(width: 12),
                        Expanded(
                          child: _buildKpiCard(
                            label: 'Units Booked',
                            value: '$_todayQty',
                            icon: Icons.inventory_2_rounded,
                            color: context.softOrangeText,
                            bgLight: AppConstants.softOrangeTint,
                            onTap: () => context.go('/executive/history'),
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
                            color: context.isDark ? const Color(0xFF60A5FA) : const Color(0xFF1D4ED8),
                            bgLight: const Color(0xFFDBEAFE),
                            onTap: () async {
                              await context.push('/master/executives');
                              _loadDashboardData();
                            },
                          ),
                        ),
                        const SizedBox(width: 12),
                        Expanded(
                          child: _buildKpiCard(
                            label: 'Retailers',
                            value: '$_partyCount',
                            icon: Icons.storefront_outlined,
                            color: context.softGreenText,
                            bgLight: const Color(0xFFDCFCE7),
                            onTap: () async {
                              await context.push('/master/parties');
                              _loadDashboardData();
                            },
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 20),

                    // Charts, Today's Orders, Top Items & Top Retailers
                    HomeAnalyticsSection(
                      overview: _overview,
                      selectedPeriod: _selectedPeriod,
                      onPeriodChanged: _onPeriodChanged,
                      isLoading: _isAnalyticsLoading,
                    ),
                    const SizedBox(height: 22),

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
    required VoidCallback onTap,
  }) {
    return Card(
      color: context.cardBg,
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(AppConstants.cardRadius),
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
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                  ],
                ),
              ),
              Icon(Icons.chevron_right_rounded, size: 16, color: context.textTertiary),
            ],
          ),
        ),
      ),
    );
  }
}
