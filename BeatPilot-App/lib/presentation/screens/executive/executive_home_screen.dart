import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import '../../../core/constants/app_constants.dart';
import '../../../../data/local/master_cache_service.dart';
import '../../../../data/repositories/booking_repository.dart';
import '../../providers/auth_provider.dart';
import '../../providers/booking_provider.dart';
import '../../providers/sync_provider.dart';
import '../../widgets/connectivity_banner.dart';
import '../../widgets/export_register_sheet.dart';
import '../../widgets/home_analytics_section.dart';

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
  bool _isAnalyticsLoading = false;
  String _selectedPeriod = 'week';
  Map<String, dynamic> _overview = {};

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
      final masterApi = ref.read(masterApiProvider);
      final masterCache = ref.read(masterCacheServiceProvider);

      // Flush pending offline bookings & refresh master catalog when online
      await ref.read(syncProvider.notifier).syncNow(silent: true);

      final summary = await repo.getTodaySummary(executiveId: execId);
      final allBookings = await repo.getExecutiveBookings(executiveId: execId);
      List<Map<String, dynamic>> parties = [];
      try {
        parties = await masterApi.getParties();
        await masterCache.saveAll(parties: parties);
      } catch (_) {
        final cached = await masterCache.loadAll();
        parties = (cached['parties'] as List<Map<String, dynamic>>?) ?? [];
      }

      Map<String, dynamic> overview = {};
      bool onlineOk = true;
      try {
        overview = await masterApi.getDashboardOverview(period: _selectedPeriod);
      } catch (_) {
        onlineOk = false;
        overview = _buildOfflineOverview(allBookings, _selectedPeriod);
      }

      final todayStr = DateTime.now().toIso8601String().substring(0, 10);
      final todayPartyIds = allBookings
          .where((b) => (b['booking_date']?.toString() ?? '').startsWith(todayStr))
          .map((b) => b['party_id']?.toString() ?? b['party_name']?.toString() ?? '')
          .where((id) => id.isNotEmpty)
          .toSet();

      if (mounted) {
        setState(() {
          _isOnline = onlineOk;
          _totalShops = parties.length;
          _visitedShops = todayPartyIds.length;
          _todayBookingsCount = (summary['count'] as num?)?.toInt() ?? int.tryParse(summary['count']?.toString() ?? '') ?? 0;
          _todayTotalQty = (summary['total_units'] as num?)?.toInt() ?? int.tryParse(summary['total_units']?.toString() ?? '') ?? 0;
          _todayTotalLoose = (summary['total_loose'] as num?)?.toInt() ?? int.tryParse(summary['total_loose']?.toString() ?? '') ?? 0;
          _pendingSyncCount = allBookings.where((b) => b['status'] == 'pending').length;
          _overview = overview;
          _isLoadingBookings = false;
        });
      }
    } catch (_) {
      if (mounted) setState(() => _isLoadingBookings = false);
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
      final execId = ref.read(authNotifierProvider).userId;
      final allBookings = await ref.read(bookingRepositoryProvider).getExecutiveBookings(executiveId: execId);
      if (mounted) {
        setState(() {
          _overview = _buildOfflineOverview(allBookings, period);
          _isAnalyticsLoading = false;
        });
      }
    }
  }

  Map<String, dynamic> _buildOfflineOverview(List<Map<String, dynamic>> bookings, String period) {
    final now = DateTime.now();
    final todayStr = now.toIso8601String().substring(0, 10);
    final weekCutoff = now.subtract(const Duration(days: 6));
    final monthStart = DateTime(now.year, now.month, 1);

    final activeBookings = bookings.where((b) => (b['status']?.toString() ?? 'active') != 'cancelled').toList();

    int toInt(dynamic v) => v is num ? v.toInt() : (int.tryParse(v?.toString() ?? '') ?? 0);

    final todayList = activeBookings.where((b) => (b['booking_date']?.toString() ?? '').startsWith(todayStr)).toList();
    final weekList = activeBookings.where((b) {
      final d = DateTime.tryParse(b['booking_date']?.toString() ?? '');
      return d != null && !d.isBefore(DateTime(weekCutoff.year, weekCutoff.month, weekCutoff.day));
    }).toList();
    final monthList = activeBookings.where((b) {
      final d = DateTime.tryParse(b['booking_date']?.toString() ?? '');
      return d != null && !d.isBefore(monthStart);
    }).toList();

    final periodList = period == 'day' ? todayList : (period == 'month' ? monthList : weekList);

    // Top retailers
    final Map<String, Map<String, dynamic>> retailerAgg = {};
    final Map<String, Map<String, dynamic>> productAgg = {};

    for (final b in periodList) {
      final pName = b['party_name']?.toString() ?? 'Retailer';
      final beatName = b['beat_name']?.toString() ?? '';
      final qty = toInt(b['total_qty']);
      retailerAgg.putIfAbsent(pName, () => {'party_name': pName, 'beat_name': beatName, 'booking_count': 0, 'total_qty': 0});
      retailerAgg[pName]!['booking_count'] = toInt(retailerAgg[pName]!['booking_count']) + 1;
      retailerAgg[pName]!['total_qty'] = toInt(retailerAgg[pName]!['total_qty']) + qty;

      final items = b['items'];
      if (items is List) {
        for (final item in items.whereType<Map>()) {
          final iName = item['product_name']?.toString() ?? 'Item';
          final iUnit = item['unit']?.toString() ?? 'Unit';
          final iQty = toInt(item['quantity']);
          productAgg.putIfAbsent(iName, () => {'name': iName, 'unit': iUnit, 'booking_count': 0, 'total_qty': 0});
          productAgg[iName]!['booking_count'] = toInt(productAgg[iName]!['booking_count']) + 1;
          productAgg[iName]!['total_qty'] = toInt(productAgg[iName]!['total_qty']) + iQty;
        }
      }
    }

    final topRetailers = retailerAgg.values.toList()
      ..sort((a, b) => toInt(b['total_qty']).compareTo(toInt(a['total_qty'])));
    final topProducts = productAgg.values.toList()
      ..sort((a, b) => toInt(b['total_qty']).compareTo(toInt(a['total_qty'])));

    return {
      'period': period,
      'summary': {
        'today_orders': todayList.length,
        'today_units': todayList.fold<int>(0, (s, b) => s + toInt(b['total_qty'])),
        'week_orders': weekList.length,
        'week_units': weekList.fold<int>(0, (s, b) => s + toInt(b['total_qty'])),
        'month_orders': monthList.length,
        'month_units': monthList.fold<int>(0, (s, b) => s + toInt(b['total_qty'])),
      },
      'chart': <Map<String, dynamic>>[],
      'today_orders': todayList.take(5).toList(),
      'top_products': topProducts.take(5).toList(),
      'top_retailers': topRetailers.take(5).toList(),
    };
  }

  @override
  Widget build(BuildContext context) {
    ref.listen<int>(bookingRevisionProvider, (_, __) {
      _loadBookings();
    });

    final authState = ref.watch(authNotifierProvider);
    final executiveName = authState.name ?? 'Field Executive';
    final businessName = (authState.tenantName != null && authState.tenantName!.isNotEmpty)
        ? authState.tenantName!
        : 'Field Operations';

    return Scaffold(
      backgroundColor: context.surfaceBg,
      appBar: AppBar(
        automaticallyImplyLeading: false,
        title: const Text('BeatPilot Field Sales'),
        actions: [
          IconButton(
            icon: const Icon(Icons.file_download_outlined),
            onPressed: () => ExportRegisterSheet.show(context),
            tooltip: 'Export Daily / Weekly Register',
          ),
          IconButton(
            icon: const Icon(Icons.sync_rounded),
            onPressed: () => context.go('/sync-center'),
            tooltip: 'Sync Center',
          ),
          IconButton(
            icon: const Icon(Icons.history_rounded),
            onPressed: () => context.go('/executive/history'),
            tooltip: 'Booking History',
          ),
          IconButton(
            icon: const Icon(Icons.person_outline_rounded),
            onPressed: () => context.push('/profile'),
            tooltip: 'Profile',
          ),
        ],
      ),
      body: Column(
        children: [
          ConnectivityBanner(
            state: _isOnline ? ConnectivityState.online : ConnectivityState.offline,
            pendingCount: _pendingSyncCount,
            onTap: () => context.go('/sync-center'),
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
                    // Welcome User + Business Name Header
                    HomeWelcomeBanner(
                      userName: executiveName,
                      businessName: businessName,
                      roleLabel: 'Booking Executive',
                      badgeText: authState.isDemoMode
                          ? '● Demo Mode'
                          : (_isOnline ? '● Online' : '○ Offline'),
                      badgeColor: _isOnline ? const Color(0xFF86EFAC) : AppConstants.accentYellow,
                    ),
                    const SizedBox(height: 16),

                    // Clickable Today's Route Card
                    Card(
                      color: AppConstants.deepBlue,
                      child: InkWell(
                        onTap: () => context.go('/executive/new/party'),
                        borderRadius: BorderRadius.circular(AppConstants.cardRadius),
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
                              const Row(
                                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                                children: [
                                  Text(
                                    'Tap to Start Order Booking',
                                    style: TextStyle(
                                      color: Colors.white,
                                      fontSize: 16,
                                      fontWeight: FontWeight.bold,
                                    ),
                                  ),
                                  Icon(Icons.arrow_forward_rounded, color: Colors.white, size: 20),
                                ],
                              ),
                              const SizedBox(height: 12),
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
                    ),
                    const SizedBox(height: 16),

                    // Clickable KPI Row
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
                            onTap: () => context.go('/executive/history'),
                          ),
                        ),
                        const SizedBox(width: 12),
                        Expanded(
                          child: _buildKpiTile(
                            context: context,
                            label: 'Total Units',
                            value: _todayTotalLoose > 0 ? '$_todayTotalQty + $_todayTotalLoose l' : '$_todayTotalQty',
                            icon: Icons.inventory_2_rounded,
                            color: context.softOrangeText,
                            bgLight: AppConstants.softOrangeTint,
                            onTap: () => context.go('/executive/history'),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 20),

                    if (_isLoadingBookings && _overview.isEmpty)
                      const Center(
                        child: Padding(
                          padding: EdgeInsets.all(32),
                          child: CircularProgressIndicator(strokeWidth: 2.5),
                        ),
                      )
                    else
                      HomeAnalyticsSection(
                        overview: _overview,
                        selectedPeriod: _selectedPeriod,
                        onPeriodChanged: _onPeriodChanged,
                        isLoading: _isAnalyticsLoading,
                      ),

                    const SizedBox(height: 36),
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
                      style: TextStyle(
                        fontSize: 18,
                        fontWeight: FontWeight.bold,
                        color: context.textPrimary,
                      ),
                    ),
                    Text(
                      label,
                      style: TextStyle(
                        fontSize: 11,
                        color: context.textSecondary,
                      ),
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
