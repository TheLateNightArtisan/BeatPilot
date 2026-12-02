import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import '../../core/constants/app_constants.dart';
import 'status_badge.dart';

/// Branded Welcome Banner displaying User Name, Business Name, and quick Profile access.
class HomeWelcomeBanner extends StatelessWidget {
  final String userName;
  final String businessName;
  final String roleLabel;
  final String? badgeText;
  final Color? badgeColor;

  const HomeWelcomeBanner({
    super.key,
    required this.userName,
    required this.businessName,
    required this.roleLabel,
    this.badgeText,
    this.badgeColor,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        gradient: const LinearGradient(
          colors: [AppConstants.deepBlue, AppConstants.royalBlue],
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
        ),
        borderRadius: BorderRadius.circular(AppConstants.cardRadius),
        boxShadow: [
          BoxShadow(
            color: AppConstants.deepBlue.withOpacity(0.22),
            blurRadius: 12,
            offset: const Offset(0, 4),
          ),
        ],
      ),
      child: Row(
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'Welcome, $userName',
                  style: const TextStyle(
                    fontSize: 18,
                    fontWeight: FontWeight.bold,
                    color: Colors.white,
                  ),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
                const SizedBox(height: 4),
                Row(
                  children: [
                    const Icon(Icons.business_rounded, size: 14, color: AppConstants.accentYellow),
                    const SizedBox(width: 6),
                    Expanded(
                      child: Text(
                        businessName,
                        style: const TextStyle(
                          fontSize: 13,
                          fontWeight: FontWeight.w600,
                          color: Colors.white70,
                        ),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 8),
                Wrap(
                  spacing: 8,
                  runSpacing: 4,
                  children: [
                    Container(
                      padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 3),
                      decoration: BoxDecoration(
                        color: Colors.white.withOpacity(0.16),
                        borderRadius: BorderRadius.circular(AppConstants.chipRadius),
                      ),
                      child: Text(
                        roleLabel,
                        style: const TextStyle(
                          fontSize: 10,
                          fontWeight: FontWeight.bold,
                          color: Colors.white,
                        ),
                      ),
                    ),
                    if (badgeText != null && badgeText!.isNotEmpty)
                      Container(
                        padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 3),
                        decoration: BoxDecoration(
                          color: (badgeColor ?? AppConstants.accentYellow).withOpacity(0.22),
                          borderRadius: BorderRadius.circular(AppConstants.chipRadius),
                        ),
                        child: Text(
                          badgeText!,
                          style: TextStyle(
                            fontSize: 10,
                            fontWeight: FontWeight.bold,
                            color: badgeColor ?? AppConstants.accentYellow,
                          ),
                        ),
                      ),
                  ],
                ),
              ],
            ),
          ),
          const SizedBox(width: 12),
          InkWell(
            onTap: () => context.push('/profile'),
            borderRadius: BorderRadius.circular(24),
            child: CircleAvatar(
              radius: 24,
              backgroundColor: Colors.white.withOpacity(0.18),
              child: Text(
                userName.isNotEmpty ? userName[0].toUpperCase() : 'U',
                style: const TextStyle(
                  fontSize: 18,
                  fontWeight: FontWeight.bold,
                  color: Colors.white,
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

/// Interactive Sales & Order Analytics: Today / Week / Month Bar Chart, Today's Orders, Top Items & Top Retailers.
class HomeAnalyticsSection extends StatefulWidget {
  final Map<String, dynamic> overview;
  final String selectedPeriod;
  final ValueChanged<String> onPeriodChanged;
  final bool isLoading;

  const HomeAnalyticsSection({
    super.key,
    required this.overview,
    required this.selectedPeriod,
    required this.onPeriodChanged,
    this.isLoading = false,
  });

  @override
  State<HomeAnalyticsSection> createState() => _HomeAnalyticsSectionState();
}

class _HomeAnalyticsSectionState extends State<HomeAnalyticsSection> {
  int? _tappedBarIndex;

  int _toInt(dynamic v) {
    if (v is num) return v.toInt();
    return int.tryParse(v?.toString() ?? '') ?? 0;
  }

  @override
  Widget build(BuildContext context) {
    final summary = widget.overview['summary'] is Map
        ? Map<String, dynamic>.from(widget.overview['summary'] as Map)
        : <String, dynamic>{};

    final chartRaw = widget.overview['chart'];
    final List<Map<String, dynamic>> chartPoints = chartRaw is List
        ? chartRaw.whereType<Map>().map((e) => Map<String, dynamic>.from(e)).toList()
        : [];

    final todayOrdersRaw = widget.overview['today_orders'];
    final List<Map<String, dynamic>> todayOrders = todayOrdersRaw is List
        ? todayOrdersRaw
            .whereType<Map>()
            .map((e) => Map<String, dynamic>.from(e))
            .where((e) => (e['status']?.toString() ?? '').toLowerCase() != 'cancelled')
            .toList()
        : [];

    final topProductsRaw = widget.overview['top_products'];
    final List<Map<String, dynamic>> topProducts = topProductsRaw is List
        ? topProductsRaw.whereType<Map>().map((e) => Map<String, dynamic>.from(e)).toList()
        : [];

    final topRetailersRaw = widget.overview['top_retailers'];
    final List<Map<String, dynamic>> topRetailers = topRetailersRaw is List
        ? topRetailersRaw.whereType<Map>().map((e) => Map<String, dynamic>.from(e)).toList()
        : [];

    final todayOrdersCount = _toInt(summary['today_orders']);
    final todayUnits = _toInt(summary['today_units']);
    final weekOrders = _toInt(summary['week_orders']);
    final weekUnits = _toInt(summary['week_units']);
    final monthOrders = _toInt(summary['month_orders']);
    final monthUnits = _toInt(summary['month_units']);

    final periodLabel = widget.selectedPeriod == 'day'
        ? 'Today'
        : (widget.selectedPeriod == 'month' ? 'This Month' : 'This Week');

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        // 1. Sales Volume & Order Trend Chart Card (Today / Week / Month)
        Card(
          color: context.cardBg,
          child: Padding(
            padding: const EdgeInsets.all(16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            'Sales & Order Activity',
                            style: TextStyle(
                              fontSize: 16,
                              fontWeight: FontWeight.bold,
                              color: context.textPrimary,
                            ),
                          ),
                          Text(
                            'Total units & orders booked ($periodLabel)',
                            style: TextStyle(fontSize: 11, color: context.textSecondary),
                          ),
                        ],
                      ),
                    ),
                    if (widget.isLoading)
                      const SizedBox(
                        width: 16,
                        height: 16,
                        child: CircularProgressIndicator(strokeWidth: 2),
                      ),
                  ],
                ),
                const SizedBox(height: 14),

                // Period Toggle Pills (Today / This Week / This Month)
                Container(
                  padding: const EdgeInsets.all(4),
                  decoration: BoxDecoration(
                    color: context.surfaceBg,
                    borderRadius: BorderRadius.circular(10),
                    border: Border.all(color: context.cardBorder),
                  ),
                  child: Row(
                    children: [
                      _periodTab(context, 'day', 'Today'),
                      _periodTab(context, 'week', 'This Week'),
                      _periodTab(context, 'month', 'This Month'),
                    ],
                  ),
                ),
                const SizedBox(height: 14),

                // Today / Week / Month Summary Strip
                Row(
                  children: [
                    Expanded(
                      child: _periodStatPill(
                        context,
                        label: 'Today',
                        units: todayUnits,
                        orders: todayOrdersCount,
                        isActive: widget.selectedPeriod == 'day',
                      ),
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: _periodStatPill(
                        context,
                        label: 'This Week',
                        units: weekUnits,
                        orders: weekOrders,
                        isActive: widget.selectedPeriod == 'week',
                      ),
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: _periodStatPill(
                        context,
                        label: 'This Month',
                        units: monthUnits,
                        orders: monthOrders,
                        isActive: widget.selectedPeriod == 'month',
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 18),

                // Bar Chart
                _buildBarChart(context, chartPoints),
              ],
            ),
          ),
        ),
        const SizedBox(height: 18),

        // 2. Today's Orders Card
        Card(
          color: context.cardBg,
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
                        const Icon(Icons.receipt_long_rounded, size: 18, color: AppConstants.royalBlue),
                        const SizedBox(width: 8),
                        Text(
                          "Today's Orders ($todayOrdersCount)",
                          style: TextStyle(fontSize: 15, fontWeight: FontWeight.bold, color: context.textPrimary),
                        ),
                      ],
                    ),
                    TextButton(
                      onPressed: () => context.go('/executive/history'),
                      child: const Text('View All', style: TextStyle(fontSize: 12)),
                    ),
                  ],
                ),
                const SizedBox(height: 6),
                if (todayOrders.isEmpty)
                  _emptySectionBox(
                    context,
                    Icons.inbox_outlined,
                    'No orders placed yet today.',
                  )
                else
                  ...todayOrders.take(5).map((order) {
                    final qty = _toInt(order['total_qty']);
                    final loose = _toInt(order['total_loose_qty']);
                    final qtyText = loose > 0 ? '$qty + $loose l' : '$qty units';
                    return InkWell(
                      onTap: () => context.push('/executive/booking/${order['id']}', extra: order),
                      borderRadius: BorderRadius.circular(8),
                      child: Padding(
                        padding: const EdgeInsets.symmetric(vertical: 8),
                        child: Row(
                          children: [
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    order['party_name']?.toString() ?? 'Retailer',
                                    style: TextStyle(
                                      fontSize: 13,
                                      fontWeight: FontWeight.bold,
                                      color: context.textPrimary,
                                    ),
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                  ),
                                  const SizedBox(height: 2),
                                  Text(
                                    '${order['booking_no'] ?? '-'} • ${order['beat_name'] ?? ''} • $qtyText',
                                    style: TextStyle(fontSize: 11, color: context.textSecondary),
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                  ),
                                ],
                              ),
                            ),
                            const SizedBox(width: 8),
                            StatusBadge(status: order['status']?.toString() ?? 'active', compact: true),
                          ],
                        ),
                      ),
                    );
                  }),
              ],
            ),
          ),
        ),
        const SizedBox(height: 18),

        // 3. Top Ordered Items Card
        Card(
          color: context.cardBg,
          child: Padding(
            padding: const EdgeInsets.all(16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    const Icon(Icons.inventory_2_rounded, size: 18, color: AppConstants.primaryOrange),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Text(
                        'Top Ordered Items ($periodLabel)',
                        style: TextStyle(fontSize: 15, fontWeight: FontWeight.bold, color: context.textPrimary),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 12),
                if (topProducts.isEmpty)
                  _emptySectionBox(
                    context,
                    Icons.bar_chart_rounded,
                    'No product order data for $periodLabel yet.',
                  )
                else
                  _buildRankedList(
                    context,
                    items: topProducts,
                    nameKey: 'name',
                    subtitleBuilder: (item) =>
                        '${_toInt(item['booking_count'])} order(s) • ${item['unit'] ?? 'Units'}',
                    valueBuilder: (item) => _toInt(item['total_qty']),
                    barColor: AppConstants.primaryOrange,
                  ),
              ],
            ),
          ),
        ),
        const SizedBox(height: 18),

        // 4. Top Retailers Card
        Card(
          color: context.cardBg,
          child: Padding(
            padding: const EdgeInsets.all(16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    const Icon(Icons.storefront_rounded, size: 18, color: AppConstants.successGreen),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Text(
                        'Top Retailers ($periodLabel)',
                        style: TextStyle(fontSize: 15, fontWeight: FontWeight.bold, color: context.textPrimary),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 12),
                if (topRetailers.isEmpty)
                  _emptySectionBox(
                    context,
                    Icons.store_mall_directory_outlined,
                    'No retailer order data for $periodLabel yet.',
                  )
                else
                  _buildRankedList(
                    context,
                    items: topRetailers,
                    nameKey: 'party_name',
                    subtitleBuilder: (item) =>
                        '${item['beat_name'] ?? 'Route'} • ${_toInt(item['booking_count'])} order(s)',
                    valueBuilder: (item) => _toInt(item['total_qty']),
                    barColor: AppConstants.successGreen,
                  ),
              ],
            ),
          ),
        ),
      ],
    );
  }

  Widget _periodTab(BuildContext context, String value, String label) {
    final isSelected = widget.selectedPeriod == value;
    return Expanded(
      child: GestureDetector(
        onTap: () {
          setState(() => _tappedBarIndex = null);
          widget.onPeriodChanged(value);
        },
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 180),
          padding: const EdgeInsets.symmetric(vertical: 8),
          decoration: BoxDecoration(
            color: isSelected ? AppConstants.deepBlue : Colors.transparent,
            borderRadius: BorderRadius.circular(8),
          ),
          child: Text(
            label,
            textAlign: TextAlign.center,
            style: TextStyle(
              fontSize: 12,
              fontWeight: FontWeight.bold,
              color: isSelected ? Colors.white : context.textSecondary,
            ),
          ),
        ),
      ),
    );
  }

  Widget _periodStatPill(
    BuildContext context, {
    required String label,
    required int units,
    required int orders,
    required bool isActive,
  }) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
      decoration: BoxDecoration(
        color: isActive ? context.softBlue : context.surfaceBg,
        borderRadius: BorderRadius.circular(10),
        border: Border.all(
          color: isActive ? context.softBlueBorder : context.cardBorder,
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            label,
            style: TextStyle(
              fontSize: 10,
              fontWeight: FontWeight.bold,
              color: isActive ? context.softBlueText : context.textSecondary,
            ),
          ),
          const SizedBox(height: 2),
          Text(
            '$units units',
            style: TextStyle(
              fontSize: 14,
              fontWeight: FontWeight.bold,
              color: context.textPrimary,
            ),
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
          ),
          Text(
            '$orders orders',
            style: TextStyle(fontSize: 10, color: context.textSecondary),
          ),
        ],
      ),
    );
  }

  Widget _buildBarChart(BuildContext context, List<Map<String, dynamic>> points) {
    if (points.isEmpty) {
      return _emptySectionBox(context, Icons.insert_chart_outlined, 'No chart activity available.');
    }

    int maxUnits = 0;
    for (final p in points) {
      final u = _toInt(p['units']);
      if (u > maxUnits) maxUnits = u;
    }

    final hasActivity = maxUnits > 0;
    final scaleMax = hasActivity ? maxUnits : 10;

    return Column(
      children: [
        if (_tappedBarIndex != null && _tappedBarIndex! < points.length)
          Padding(
            padding: const EdgeInsets.only(bottom: 10),
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
              decoration: BoxDecoration(
                color: context.softOrange,
                borderRadius: BorderRadius.circular(8),
                border: Border.all(color: context.softOrangeBorder),
              ),
              child: Text(
                '${points[_tappedBarIndex!]['label']}: ${_toInt(points[_tappedBarIndex!]['units'])} units across ${_toInt(points[_tappedBarIndex!]['orders'])} order(s)',
                style: TextStyle(
                  fontSize: 11,
                  fontWeight: FontWeight.bold,
                  color: context.softOrangeText,
                ),
              ),
            ),
          ),
        SizedBox(
          height: 140,
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.end,
            children: List.generate(points.length, (i) {
              final pt = points[i];
              final units = _toInt(pt['units']);
              final orders = _toInt(pt['orders']);
              final label = pt['label']?.toString() ?? '';
              final ratio = (units / scaleMax).clamp(0.0, 1.0);
              final isSelected = _tappedBarIndex == i;

              return Expanded(
                child: GestureDetector(
                  onTap: () => setState(() => _tappedBarIndex = i),
                  behavior: HitTestBehavior.opaque,
                  child: Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 4),
                    child: Column(
                      mainAxisAlignment: MainAxisAlignment.end,
                      children: [
                        if (units > 0)
                          Text(
                            '$units',
                            style: TextStyle(
                              fontSize: 10,
                              fontWeight: FontWeight.bold,
                              color: isSelected ? AppConstants.primaryOrange : context.textSecondary,
                            ),
                          ),
                        const SizedBox(height: 4),
                        Flexible(
                          child: Align(
                            alignment: Alignment.bottomCenter,
                            child: AnimatedContainer(
                              duration: const Duration(milliseconds: 280),
                              height: units > 0 ? (ratio * 84).clamp(10.0, 84.0) : 6.0,
                              width: double.infinity,
                              constraints: const BoxConstraints(maxWidth: 26),
                              decoration: BoxDecoration(
                                borderRadius: const BorderRadius.vertical(top: Radius.circular(6)),
                                gradient: units > 0
                                    ? LinearGradient(
                                        colors: isSelected
                                            ? [const Color(0xFFFFA726), AppConstants.primaryOrange]
                                            : [AppConstants.royalBlue, AppConstants.deepBlue],
                                        begin: Alignment.topCenter,
                                        end: Alignment.bottomCenter,
                                      )
                                    : null,
                                color: units > 0 ? null : context.cardBorder.withOpacity(0.6),
                              ),
                            ),
                          ),
                        ),
                        const SizedBox(height: 6),
                        Text(
                          label,
                          style: TextStyle(
                            fontSize: 10,
                            fontWeight: isSelected ? FontWeight.bold : FontWeight.w500,
                            color: isSelected ? AppConstants.primaryOrange : context.textSecondary,
                          ),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                        ),
                        if (orders > 0)
                          Text(
                            '${orders}o',
                            style: TextStyle(fontSize: 9, color: context.textTertiary),
                          ),
                      ],
                    ),
                  ),
                ),
              );
            }),
          ),
        ),
        if (!hasActivity)
          Padding(
            padding: const EdgeInsets.only(top: 6),
            child: Text(
              'Tap any bar after bookings are recorded to inspect volume breakdown.',
              style: TextStyle(fontSize: 11, color: context.textSecondary),
              textAlign: TextAlign.center,
            ),
          ),
      ],
    );
  }

  Widget _buildRankedList(
    BuildContext context, {
    required List<Map<String, dynamic>> items,
    required String nameKey,
    required String Function(Map<String, dynamic>) subtitleBuilder,
    required int Function(Map<String, dynamic>) valueBuilder,
    required Color barColor,
  }) {
    final maxVal = items.map(valueBuilder).fold<int>(1, (a, b) => b > a ? b : a);

    return Column(
      children: List.generate(items.length, (idx) {
        final item = items[idx];
        final val = valueBuilder(item);
        final progress = (val / maxVal).clamp(0.0, 1.0);

        return Padding(
          padding: EdgeInsets.only(bottom: idx == items.length - 1 ? 0 : 12),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Container(
                    width: 22,
                    height: 22,
                    alignment: Alignment.center,
                    decoration: BoxDecoration(
                      color: barColor.withOpacity(0.14),
                      borderRadius: BorderRadius.circular(6),
                    ),
                    child: Text(
                      '${idx + 1}',
                      style: TextStyle(fontSize: 11, fontWeight: FontWeight.bold, color: barColor),
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          item[nameKey]?.toString() ?? '-',
                          style: TextStyle(fontSize: 13, fontWeight: FontWeight.bold, color: context.textPrimary),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                        ),
                        Text(
                          subtitleBuilder(item),
                          style: TextStyle(fontSize: 11, color: context.textSecondary),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(width: 8),
                  Text(
                    '$val units',
                    style: TextStyle(fontSize: 13, fontWeight: FontWeight.bold, color: barColor),
                  ),
                ],
              ),
              const SizedBox(height: 6),
              ClipRRect(
                borderRadius: BorderRadius.circular(4),
                child: LinearProgressIndicator(
                  value: progress,
                  minHeight: 5,
                  backgroundColor: barColor.withOpacity(0.12),
                  valueColor: AlwaysStoppedAnimation<Color>(barColor),
                ),
              ),
            ],
          ),
        );
      }),
    );
  }

  Widget _emptySectionBox(BuildContext context, IconData icon, String message) {
    return Container(
      padding: const EdgeInsets.symmetric(vertical: 18, horizontal: 12),
      decoration: BoxDecoration(
        color: context.surfaceBg,
        borderRadius: BorderRadius.circular(10),
      ),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Icon(icon, size: 18, color: context.textSecondary),
          const SizedBox(width: 8),
          Flexible(
            child: Text(
              message,
              style: TextStyle(fontSize: 12, color: context.textSecondary),
            ),
          ),
        ],
      ),
    );
  }
}
