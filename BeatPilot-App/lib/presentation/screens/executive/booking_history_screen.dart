import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import '../../../core/constants/app_constants.dart';
import '../../../data/repositories/booking_repository.dart';
import '../../widgets/connectivity_banner.dart';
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

class _BookingHistoryScreenState extends ConsumerState<BookingHistoryScreen> {
  String _selectedStatusFilter = 'all';
  String _searchQuery = '';
  final _searchController = TextEditingController();
  List<Map<String, dynamic>> _loadedBookings = [];
  bool _isLoading = false;

  @override
  void initState() {
    super.initState();
    if (widget.bookings != null && widget.bookings!.isNotEmpty) {
      _loadedBookings = widget.bookings!;
    } else {
      _loadHistory();
    }
  }

  Future<void> _loadHistory() async {
    setState(() => _isLoading = true);
    try {
      final list = await ref.read(bookingRepositoryProvider).getExecutiveBookings();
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
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final effectiveBookings = widget.bookings != null && widget.bookings!.isNotEmpty
        ? widget.bookings!
        : _loadedBookings;

    // Count per status
    final totalCount = effectiveBookings.length;
    final pendingCount = effectiveBookings.where((b) => b['status'] == 'pending').length;
    final syncedCount = effectiveBookings.where((b) => b['status'] == 'synced' || b['status'] == 'active').length;
    final conflictCount = effectiveBookings.where((b) => b['status'] == 'conflict' || b['status'] == 'failed').length;
    final cancelledCount = effectiveBookings.where((b) => b['status'] == 'cancelled').length;

    // Filter list
    final filtered = effectiveBookings.where((b) {
      final status = (b['status'] as String? ?? 'pending').toLowerCase();
      final partyName = (b['party_name'] as String? ?? '').toLowerCase();
      final bookingNo = (b['booking_no'] as String? ?? '').toLowerCase();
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
      } else if (_selectedStatusFilter == 'cancelled') {
        matchesStatus = status == 'cancelled';
      }

      return matchesQuery && matchesStatus;
    }).toList();

    return Scaffold(
      backgroundColor: context.surfaceBg,
      appBar: AppBar(
        title: const Text('My Bookings'),
        actions: [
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
      floatingActionButton: FloatingActionButton(
        onPressed: widget.onNewBookingPressed,
        backgroundColor: AppConstants.primaryOrange,
        tooltip: 'New Booking',
        child: const Icon(Icons.add_shopping_cart_rounded, color: Colors.white),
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

          // Filter Chips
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
                if (cancelledCount > 0) ...[
                  const SizedBox(width: 8),
                  _buildFilterChip('cancelled', 'Cancelled ($cancelledCount)'),
                ],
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
                                style: const TextStyle(fontSize: 13, color: AppConstants.textSecondary),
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
                            final id = b['id'] as String? ?? 'b$index';
                            final bookingNo = b['booking_no'] as String? ?? 'Draft';
                            final partyName = b['party_name'] as String? ?? 'Retailer';
                            final beatName = b['beat_name'] as String? ?? '';
                            final totalQty = (b['total_qty'] as num?)?.toInt() ?? 0;
                            final totalLoose = (b['total_loose_qty'] as num?)?.toInt() ?? 0;
                            final itemCount = (b['item_count'] as num?)?.toInt() ?? 0;
                            final status = b['status'] as String? ?? 'pending';
                            final date = b['booking_date'] as String? ?? '';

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
                                            style: const TextStyle(
                                              fontSize: 13,
                                              fontWeight: FontWeight.w600,
                                              color: AppConstants.royalBlue,
                                            ),
                                          ),
                                          if (beatName.isNotEmpty) ...[
                                            Text(
                                              ' • $beatName',
                                              style: const TextStyle(fontSize: 12, color: AppConstants.textSecondary),
                                            ),
                                          ],
                                        ],
                                      ),
                                      const SizedBox(height: 8),
                                      const Divider(height: 1),
                                      const SizedBox(height: 8),
                                      Row(
                                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                                        children: [
                                          Text(
                                            '$itemCount items • $qtyDisplay',
                                            style: const TextStyle(
                                              fontSize: 12,
                                              fontWeight: FontWeight.w600,
                                              color: AppConstants.textSecondary,
                                            ),
                                          ),
                                          if (date.isNotEmpty)
                                            Text(
                                              date,
                                              style: const TextStyle(fontSize: 12, color: AppConstants.textTertiary),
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
      selectedColor: AppConstants.softBlueTint,
      labelStyle: TextStyle(
        fontSize: 12,
        fontWeight: isSelected ? FontWeight.bold : FontWeight.w500,
        color: isSelected ? AppConstants.royalBlue : context.textPrimary,
      ),
      side: BorderSide(
        color: isSelected ? AppConstants.royalBlue : AppConstants.borderLight,
      ),
      onSelected: (_) => setState(() => _selectedStatusFilter = key),
    );
  }
}
