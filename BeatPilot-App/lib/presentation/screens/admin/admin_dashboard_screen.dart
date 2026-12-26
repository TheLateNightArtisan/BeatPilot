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

class AdminDashboardScreen extends ConsumerStatefulWidget {
  const AdminDashboardScreen({super.key});

  @override
  ConsumerState<AdminDashboardScreen> createState() => _AdminDashboardScreenState();
}

class _AdminDashboardScreenState extends ConsumerState<AdminDashboardScreen> {
  bool _isLoading = true;
  bool _isAnalyticsLoading = false;
  String _selectedPeriod = 'week';

  int _beatCount = 0;
  int _areaCount = 0;
  int _partyCount = 0;
  int _productCount = 0;
  int _execCount = 0;
  int _quarantinedCount = 0;
  Map<String, dynamic> _overview = {};

  @override
  void initState() {
    super.initState();
    _loadData();
  }

  Future<void> _loadData() async {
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

      if (!mounted) return;
      setState(() {
        _beatCount = (counts['beats'] as num?)?.toInt() ?? int.tryParse(counts['beats']?.toString() ?? '') ?? 0;
        _areaCount = (counts['areas'] as num?)?.toInt() ?? int.tryParse(counts['areas']?.toString() ?? '') ?? 0;
        _partyCount = (counts['parties'] as num?)?.toInt() ?? int.tryParse(counts['parties']?.toString() ?? '') ?? 0;
        _productCount = (counts['products'] as num?)?.toInt() ?? int.tryParse(counts['products']?.toString() ?? '') ?? 0;
        _execCount = (counts['executives'] as num?)?.toInt() ?? int.tryParse(counts['executives']?.toString() ?? '') ?? 0;
        _quarantinedCount = quarantined.length;
        _overview = overview;
        _isLoading = false;
      });
    } catch (_) {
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
      _loadData();
    });

    final authState = ref.watch(authNotifierProvider);
    final userName = authState.name ?? 'Admin';
    final businessName = (authState.tenantName != null && authState.tenantName!.isNotEmpty)
        ? authState.tenantName!
        : 'Head Office Portal';
    final roleLabel = authState.role == 'super_admin' ? 'Super Admin' : 'Head Office Admin';

    return Scaffold(
      backgroundColor: context.surfaceBg,
      appBar: AppBar(
        automaticallyImplyLeading: false,
        title: const Text('BeatPilot Enterprise'),
        actions: [
          IconButton(
            icon: const Icon(Icons.file_download_outlined),
            onPressed: () => ExportRegisterSheet.show(context),
            tooltip: 'Export Daily / Weekly Register',
          ),
          const NotificationBellButton(),
          IconButton(
            icon: const Icon(Icons.refresh_rounded),
            onPressed: _loadData,
            tooltip: 'Refresh',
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
              onRefresh: _loadData,
              child: SingleChildScrollView(
                physics: const AlwaysScrollableScrollPhysics(),
                padding: const EdgeInsets.all(16),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    // Welcome & Business Header
                    HomeWelcomeBanner(
                      userName: userName,
                      businessName: businessName,
                      roleLabel: roleLabel,
                      badgeText: authState.isDemoMode ? 'DEMO • FY 2026-27' : 'FY 2026-27',
                    ),
                    const SizedBox(height: 18),

                    if (_quarantinedCount > 0)
                      QuarantineAlertCard(
                        count: _quarantinedCount,
                        onTap: () async {
                          await context.push('/bookings/quarantined');
                          _loadData();
                        },
                      ),

                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        Text(
                          'Head Office Overview',
                          style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold, color: context.textPrimary),
                        ),
                        Text(
                          'Tap any card to manage',
                          style: TextStyle(fontSize: 11, color: context.textSecondary),
                        ),
                      ],
                    ),
                    const SizedBox(height: 12),

                    // Clickable KPI Metric Grid
                    Row(
                      children: [
                        Expanded(
                          child: _buildMetricTile(
                            label: 'Catalog Items',
                            value: '$_productCount',
                            icon: Icons.inventory_2_rounded,
                            color: context.softOrangeText,
                            bgLight: AppConstants.softOrangeTint,
                            onTap: () async {
                              await context.push('/master/products');
                              _loadData();
                            },
                          ),
                        ),
                        const SizedBox(width: 12),
                        Expanded(
                          child: _buildMetricTile(
                            label: 'Total Shops',
                            value: '$_partyCount',
                            icon: Icons.storefront_rounded,
                            color: context.softGreenText,
                            bgLight: const Color(0xFFDCFCE7),
                            onTap: () async {
                              await context.push('/master/parties');
                              _loadData();
                            },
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
                            color: context.brandPrimary,
                            bgLight: AppConstants.softBlueTint,
                            onTap: () async {
                              await context.push('/master/beats');
                              _loadData();
                            },
                          ),
                        ),
                        const SizedBox(width: 12),
                        Expanded(
                          child: _buildMetricTile(
                            label: 'Field Execs',
                            value: '$_execCount',
                            icon: Icons.people_outline_rounded,
                            color: context.isDark ? const Color(0xFF60A5FA) : const Color(0xFF1D4ED8),
                            bgLight: const Color(0xFFDBEAFE),
                            onTap: () async {
                              await context.push('/master/executives');
                              _loadData();
                            },
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 20),

                    // Charts, Today's Orders, Top Ordered Items & Top Retailers
                    HomeAnalyticsSection(
                      overview: _overview,
                      selectedPeriod: _selectedPeriod,
                      onPeriodChanged: _onPeriodChanged,
                      isLoading: _isAnalyticsLoading,
                    ),
                    const SizedBox(height: 22),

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
                        side: BorderSide(color: context.cardBorder),
                      ),
                      leading: const Icon(Icons.route_outlined, color: AppConstants.royalBlue),
                      title: Text('Setup Route Beats & Areas',
                          style: TextStyle(fontWeight: FontWeight.bold, color: context.textPrimary)),
                      subtitle: Text('$_beatCount Beats • $_areaCount Areas',
                          style: TextStyle(fontSize: 12, color: context.textSecondary)),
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
                        side: BorderSide(color: context.cardBorder),
                      ),
                      leading: const Icon(Icons.category_outlined, color: Color(0xFF7C3AED)),
                      title: Text('Manage Product Categories',
                          style: TextStyle(fontWeight: FontWeight.bold, color: context.textPrimary)),
                      subtitle: Text('Organize products for reports & filtering',
                          style: TextStyle(fontSize: 12, color: context.textSecondary)),
                      trailing: const Icon(Icons.chevron_right_rounded),
                      onTap: () async {
                        await context.push('/master/categories');
                        _loadData();
                      },
                    ),
                    const SizedBox(height: 10),
                    ListTile(
                      tileColor: context.cardBg,
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(AppConstants.cardRadius),
                        side: BorderSide(color: context.cardBorder),
                      ),
                      leading: const Icon(Icons.inventory_2_outlined, color: AppConstants.primaryOrange),
                      title: Text('Manage Product Catalog',
                          style: TextStyle(fontWeight: FontWeight.bold, color: context.textPrimary)),
                      subtitle: Text('$_productCount Active Products',
                          style: TextStyle(fontSize: 12, color: context.textSecondary)),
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
                        side: BorderSide(color: context.cardBorder),
                      ),
                      leading: const Icon(Icons.storefront_outlined, color: Color(0xFF16A34A)),
                      title: Text('Manage Retailers & Parties',
                          style: TextStyle(fontWeight: FontWeight.bold, color: context.textPrimary)),
                      subtitle: Text('$_partyCount Registered Retailers',
                          style: TextStyle(fontSize: 12, color: context.textSecondary)),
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
                        side: BorderSide(color: context.cardBorder),
                      ),
                      leading: const Icon(Icons.badge_outlined, color: Color(0xFF2563EB)),
                      title: Text('Manage Booking Staff',
                          style: TextStyle(fontWeight: FontWeight.bold, color: context.textPrimary)),
                      subtitle: Text('$_execCount Booking Executives',
                          style: TextStyle(fontSize: 12, color: context.textSecondary)),
                      trailing: const Icon(Icons.chevron_right_rounded),
                      onTap: () async {
                        await context.push('/master/executives');
                        _loadData();
                      },
                    ),
                    const SizedBox(height: 24),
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
