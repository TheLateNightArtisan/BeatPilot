import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import '../../../core/constants/app_constants.dart';
import '../../../data/repositories/booking_repository.dart';
import '../../providers/auth_provider.dart';
import '../../providers/booking_provider.dart';
import '../../providers/sync_provider.dart';
import '../../widgets/connectivity_banner.dart';
import '../../widgets/export_register_sheet.dart';
import '../../widgets/status_badge.dart';

class BookingHistoryScreen extends ConsumerStatefulWidget {
  final List<Map<String, dynamic>>? bookings;
  final Function(String bookingId) onBookingTapped;
  final VoidCallback? onRefresh;
  final VoidCallback onNewBookingPressed;
  final bool isOnline;
  final int pendingSyncCount;

  const BookingHistoryScreen({
    super.key,
    this.bookings,
    required this.onBookingTapped,
    this.onRefresh,
    required this.onNewBookingPressed,
    this.isOnline = true,
    this.pendingSyncCount = 0,
  });

  @override
  ConsumerState<BookingHistoryScreen> createState() => _BookingHistoryScreenState();
}

class _BookingHistoryScreenState extends ConsumerState<BookingHistoryScreen> with WidgetsBindingObserver {
  String _selectedStatusFilter = 'all';
  String _selectedDatePreset = 'all'; // all | today | week | month | custom
  DateTimeRange? _customDateRange;
  String _searchQuery = '';
  final _searchController = TextEditingController();
  List<Map<String, dynamic>> _loadedBookings = [];
  bool _isLoading = false;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    if (widget.bookings != null && widget.bookings!.isNotEmpty) {
      _loadedBookings = widget.bookings!;
    } else {
      _loadHistory();
    }
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _searchController.dispose();
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) {
      _loadHistory();
    }
  }

  Future<void> _loadHistory() async {
    setState(() => _isLoading = true);
    try {
      await ref.read(syncProvider.notifier).syncNow(silent: true);
      final authState = ref.read(authNotifierProvider);
      final isExecutive = authState.role == 'executive';
      final execId = isExecutive ? authState.userId : null;
      final list = await ref.read(bookingRepositoryProvider).getExecutiveBookings(executiveId: execId);
      if (mounted) {
        setState(() {
          _loadedBookings = list;
          _isLoading = false;
        });
      }
    } catch (_) {
      if (mounted) setState(() => _isLoading = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    ref.listen<int>(bookingRevisionProvider, (_, __) {
      _loadHistory();
    });

    final rawBookings = widget.bookings != null && widget.bookings!.isNotEmpty
        ? widget.bookings!
        : _loadedBookings;
    final effectiveBookings = rawBookings
        .where((b) => (b['status']?.toString() ?? '').toLowerCase() != 'cancelled')
        .toList();

    // Count per status
    final totalCount = effectiveBookings.length;
    final pendingCount = effectiveBookings.where((b) => b['status']?.toString() == 'pending').length;
    final syncedCount = effectiveBookings.where((b) {
      final s = b['status']?.toString() ?? '';
      return s == 'synced' || s == 'active';
    }).length;
    final conflictCount = effectiveBookings.where((b) {
      final s = b['status']?.toString() ?? '';
      return s == 'conflict' || s == 'failed';
    }).length;

    // Filter list
    final filtered = effectiveBookings.where((b) {
      final status = (b['status']?.toString() ?? 'pending').toLowerCase();
      final partyName = (b['party_name']?.toString() ?? '').toLowerCase();
      final bookingNo = (b['booking_no']?.toString() ?? '').toLowerCase();
      final query = _searchQuery.toLowerCase();

      final matchesQuery = query.isEmpty ||
          partyName.contains(query) ||
          bookingNo.contains(query);

      bool matchesStatus = true;
      if (_selectedStatusFilter == 'pending') {
        matchesStatus = status == 'pending';
      } else if (_selectedStatusFilter == 'synced') {
        matchesStatus = status == 'synced' || status == 'active';
      } else if (_selectedStatusFilter == 'conflict') {
        matchesStatus = status == 'conflict' || status == 'failed';
      }

      bool matchesDate = true;
      if (_selectedDatePreset != 'all') {
        final rawDate = b['booking_date']?.toString() ?? b['created_at']?.toString() ?? '';
        final dateStr = rawDate.length >= 10 ? rawDate.substring(0, 10) : '';
        final parsed = DateTime.tryParse(dateStr);
        if (parsed == null) {
          matchesDate = false;
        } else {
          final now = DateTime.now();
          final today = DateTime(now.year, now.month, now.day);
          final d = DateTime(parsed.year, parsed.month, parsed.day);
          if (_selectedDatePreset == 'today') {
            matchesDate = d == today;
          } else if (_selectedDatePreset == 'week') {
            matchesDate = !d.isBefore(today.subtract(const Duration(days: 6))) && !d.isAfter(today);
          } else if (_selectedDatePreset == 'month') {
            matchesDate = d.year == today.year && d.month == today.month;
          } else if (_selectedDatePreset == 'custom' && _customDateRange != null) {
            final start = DateTime(_customDateRange!.start.year, _customDateRange!.start.month, _customDateRange!.start.day);
            final end = DateTime(_customDateRange!.end.year, _customDateRange!.end.month, _customDateRange!.end.day);
            matchesDate = !d.isBefore(start) && !d.isAfter(end);
          }
        }
      }

      return matchesQuery && matchesStatus && matchesDate;
    }).toList();

    return Scaffold(
      backgroundColor: context.surfaceBg,
      appBar: AppBar(
        title: const Text('My Bookings'),
        actions: [
          IconButton(
            icon: const Icon(Icons.file_download_outlined),
            onPressed: () => ExportRegisterSheet.show(context),
            tooltip: 'Export Daily / Weekly Register',
          ),
          IconButton(
            icon: const Icon(Icons.refresh_rounded),
            onPressed: () {
              if (widget.onRefresh != null) {
                widget.onRefresh!();
              }
              _loadHistory();
            },
            tooltip: 'Refresh',
          ),
        ],
      ),
      body: Column(
        children: [
          if (pendingCount > 0)
            ConnectivityBanner(
              state: widget.isOnline ? ConnectivityState.online : ConnectivityState.offline,
              pendingCount: pendingCount,
            ),

          // Search Bar
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 12, 16, 8),
            child: TextField(
              controller: _searchController,
              decoration: InputDecoration(
                hintText: 'Search by retailer name or booking #...',
                prefixIcon: const Icon(Icons.search_rounded),
                suffixIcon: _searchQuery.isNotEmpty
                    ? IconButton(
                        icon: const Icon(Icons.clear_rounded, size: 18),
                        onPressed: () {
                          _searchController.clear();
                          setState(() => _searchQuery = '');
                        },
                      )
                    : null,
              ),
              onChanged: (val) => setState(() => _searchQuery = val.trim()),
            ),
          ),

          // Filter Chips (Status + Date)
          SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 4),
            child: Row(
              children: [
                _buildFilterChip('all', 'All ($totalCount)'),
                const SizedBox(width: 8),
                _buildFilterChip('synced', 'Synced ($syncedCount)'),
                const SizedBox(width: 8),
                _buildFilterChip('pending', 'Pending ($pendingCount)'),
                if (conflictCount > 0) ...[
                  const SizedBox(width: 8),
                  _buildFilterChip('conflict', 'Failed ($conflictCount)'),
                ],
              ],
            ),
          ),

          // Date Filter Chips
          SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 2),
            child: Row(
              children: [
                _buildDateChip('all', 'All Dates'),
                const SizedBox(width: 6),
                _buildDateChip('today', 'Today'),
                const SizedBox(width: 6),
                _buildDateChip('week', 'Last 7 Days'),
                const SizedBox(width: 6),
                _buildDateChip('month', 'This Month'),
                const SizedBox(width: 6),
                ActionChip(
                  avatar: const Icon(Icons.date_range_rounded, size: 15),
                  label: Text(
                    _selectedDatePreset == 'custom' && _customDateRange != null
                        ? '${_customDateRange!.start.day}/${_customDateRange!.start.month} - ${_customDateRange!.end.day}/${_customDateRange!.end.month}'
                        : 'Custom Date',
                    style: const TextStyle(fontSize: 11, fontWeight: FontWeight.w600),
                  ),
                  backgroundColor: _selectedDatePreset == 'custom'
                      ? context.brandPrimary
                      : context.surfaceBg,
                  labelStyle: TextStyle(
                    color: _selectedDatePreset == 'custom' ? Colors.white : context.textPrimary,
                  ),
                  onPressed: () async {
                    final now = DateTime.now();
                    final picked = await showDateRangePicker(
                      context: context,
                      initialDateRange: _customDateRange ??
                          DateTimeRange(start: now.subtract(const Duration(days: 6)), end: now),
                      firstDate: DateTime(2024),
                      lastDate: now.add(const Duration(days: 7)),
                    );
                    if (picked != null && mounted) {
                      setState(() {
                        _customDateRange = picked;
                        _selectedDatePreset = 'custom';
                      });
                    }
                  },
                ),
              ],
            ),
          ),

          const SizedBox(height: 8),

          // Bookings List
          Expanded(
            child: _isLoading
                ? const Center(child: CircularProgressIndicator())
                : filtered.isEmpty
                    ? Center(
                        child: Padding(
                          padding: const EdgeInsets.all(24),
                          child: Column(
                            mainAxisAlignment: MainAxisAlignment.center,
                            children: [
                              const Icon(Icons.receipt_long_outlined, size: 56, color: AppConstants.royalBlue),
                              const SizedBox(height: 16),
                              Text(
                                _searchQuery.isNotEmpty ? 'No bookings found' : 'No Bookings Recorded Yet',
                                style: const TextStyle(fontSize: 16, fontWeight: FontWeight.bold),
                              ),
                              const SizedBox(height: 6),
                              Text(
                                _searchQuery.isNotEmpty
                                    ? 'Try adjusting your search or filters.'
                                    : 'Tap the button below to take your first order.',
                                textAlign: TextAlign.center,
                                style: TextStyle(fontSize: 13, color: context.textSecondary),
                              ),
                              if (_searchQuery.isEmpty) ...[
                                const SizedBox(height: 16),
                                ElevatedButton.icon(
                                  onPressed: widget.onNewBookingPressed,
                                  icon: const Icon(Icons.add_shopping_cart_rounded),
                                  label: const Text('New Booking'),
                                ),
                              ],
                            ],
                          ),
                        ),
                      )
                    : RefreshIndicator(
                        onRefresh: () async {
                          if (widget.onRefresh != null) widget.onRefresh!();
                          await _loadHistory();
                        },
                        child: ListView.builder(
                          physics: const AlwaysScrollableScrollPhysics(),
                          padding: const EdgeInsets.fromLTRB(16, 8, 16, 80),
                          itemCount: filtered.length,
                          itemBuilder: (context, index) {
                            final b = filtered[index];
                            final id = b['id']?.toString() ?? 'b$index';
                            final bookingNo = b['booking_no']?.toString() ?? 'Draft';
                            final partyName = b['party_name']?.toString() ?? 'Customer Retailer';
                            final beatName = b['beat_name']?.toString() ?? '';
                            final totalQty = (b['total_qty'] as num?)?.toInt() ??
                                int.tryParse(b['total_qty']?.toString() ?? '') ??
                                0;
                            final totalLoose = (b['total_loose_qty'] as num?)?.toInt() ??
                                int.tryParse(b['total_loose_qty']?.toString() ?? '') ??
                                0;
                            final collectionAmt = (b['collection_amount'] as num?)?.toDouble() ??
                                double.tryParse(b['collection_amount']?.toString() ?? '') ??
                                0.0;
                            final itemCount = (b['item_count'] as num?)?.toInt() ??
                                int.tryParse(b['item_count']?.toString() ?? '') ??
                                0;
                            final status = b['status']?.toString() ?? 'pending';
                            final date = b['booking_date']?.toString() ?? '';

                            final qtyDisplay = totalLoose > 0
                                ? '$totalQty units + $totalLoose loose'
                                : '$totalQty units';

                            return Card(
                              color: context.cardBg,
                              margin: const EdgeInsets.only(bottom: 12),
                              child: InkWell(
                                borderRadius: BorderRadius.circular(AppConstants.cardRadius),
                                onTap: () => context.push('/executive/booking/$id', extra: b),
                                child: Padding(
                                  padding: const EdgeInsets.all(14),
                                  child: Column(
                                    crossAxisAlignment: CrossAxisAlignment.start,
                                    children: [
                                      Row(
                                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                                        children: [
                                          Expanded(
                                            child: Text(
                                              partyName,
                                              style: TextStyle(
                                                fontWeight: FontWeight.bold,
                                                fontSize: 15,
                                                color: context.textPrimary,
                                              ),
                                              maxLines: 1,
                                              overflow: TextOverflow.ellipsis,
                                            ),
                                          ),
                                          const SizedBox(width: 8),
                                          StatusBadge(status: status, compact: true),
                                        ],
                                      ),
                                      const SizedBox(height: 6),
                                      Row(
                                        children: [
                                          Text(
                                            bookingNo,
                                            style: TextStyle(
                                              fontSize: 13,
                                              fontWeight: FontWeight.w600,
                                              color: context.brandPrimary,
                                            ),
                                          ),
                                          if (beatName.isNotEmpty) ...[
                                            Text(
                                              ' • $beatName',
                                              style: TextStyle(fontSize: 12, color: context.textSecondary),
                                            ),
                                          ],
                                          if (collectionAmt > 0) ...[
                                            const Spacer(),
                                            Container(
                                              padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 2),
                                              decoration: BoxDecoration(
                                                color: context.softGreen,
                                                borderRadius: BorderRadius.circular(999),
                                              ),
                                              child: Text(
                                                '₹${collectionAmt.toStringAsFixed(collectionAmt == collectionAmt.roundToDouble() ? 0 : 2)}',
                                                style: TextStyle(
                                                  fontSize: 11,
                                                  fontWeight: FontWeight.bold,
                                                  color: context.softGreenText,
                                                ),
                                              ),
                                            ),
                                          ],
                                        ],
                                      ),
                                      const SizedBox(height: 8),
                                      Divider(height: 1, color: context.cardBorder),
                                      const SizedBox(height: 8),
                                      Row(
                                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                                        children: [
                                          Text(
                                            '$itemCount items • $qtyDisplay',
                                            style: TextStyle(
                                              fontSize: 12,
                                              fontWeight: FontWeight.w600,
                                              color: context.textSecondary,
                                            ),
                                          ),
                                          if (date.isNotEmpty)
                                            Text(
                                              date,
                                              style: TextStyle(fontSize: 12, color: context.textTertiary),
                                            ),
                                        ],
                                      ),
                                    ],
                                  ),
                                ),
                              ),
                            );
                          },
                        ),
                      ),
          ),
        ],
      ),
    );
  }

  Widget _buildFilterChip(String key, String label) {
    final isSelected = _selectedStatusFilter == key;
    return ChoiceChip(
      label: Text(label),
      selected: isSelected,
      backgroundColor: context.surfaceBg,
      selectedColor: context.softBlue,
      checkmarkColor: context.softBlueText,
      labelStyle: TextStyle(
        fontSize: 12,
        fontWeight: isSelected ? FontWeight.bold : FontWeight.w500,
        color: isSelected ? context.softBlueText : context.textPrimary,
      ),
      side: BorderSide(
        color: isSelected ? context.softBlueBorder : context.cardBorder,
      ),
      onSelected: (_) => setState(() => _selectedStatusFilter = key),
    );
  }

  Widget _buildDateChip(String key, String label) {
    final isSelected = _selectedDatePreset == key;
    return ChoiceChip(
      label: Text(label),
      selected: isSelected,
      backgroundColor: context.surfaceBg,
      selectedColor: context.brandPrimary,
      checkmarkColor: Colors.white,
      labelStyle: TextStyle(
        fontSize: 11,
        fontWeight: isSelected ? FontWeight.bold : FontWeight.w500,
        color: isSelected ? Colors.white : context.textPrimary,
      ),
      side: BorderSide(
        color: isSelected ? context.brandPrimary : context.cardBorder,
      ),
      onSelected: (_) => setState(() => _selectedDatePreset = key),
    );
  }
}
