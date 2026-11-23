import 'package:flutter/material.dart';
import '../../../core/constants/app_constants.dart';
import '../../widgets/connectivity_banner.dart';
import '../../widgets/status_badge.dart';

class BookingHistoryScreen extends StatefulWidget {
  final List<Map<String, dynamic>> bookings;
  final Function(String bookingId) onBookingTapped;
  final VoidCallback onRefresh;
  final VoidCallback onNewBookingPressed;
  final bool isOnline;
  final int pendingSyncCount;

  const BookingHistoryScreen({
    super.key,
    required this.bookings,
    required this.onBookingTapped,
    required this.onRefresh,
    required this.onNewBookingPressed,
    this.isOnline = true,
    this.pendingSyncCount = 0,
  });

  @override
  State<BookingHistoryScreen> createState() => _BookingHistoryScreenState();
}

class _BookingHistoryScreenState extends State<BookingHistoryScreen> {
  String _selectedStatusFilter = 'all';
  String _searchQuery = '';
  final _searchController = TextEditingController();

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    // Count per status
    final totalCount = widget.bookings.length;
    final pendingCount = widget.bookings.where((b) => b['status'] == 'pending').length;
    final syncedCount = widget.bookings.where((b) => b['status'] == 'synced' || b['status'] == 'active').length;
    final conflictCount = widget.bookings.where((b) => b['status'] == 'conflict' || b['status'] == 'failed').length;
    final cancelledCount = widget.bookings.where((b) => b['status'] == 'cancelled').length;

    // Filter list
    final filtered = widget.bookings.where((b) {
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
      appBar: AppBar(
        title: const Text('My Bookings'),
        actions: [
          IconButton(
            icon: const Icon(Icons.refresh_rounded),
            onPressed: widget.onRefresh,
            tooltip: 'Refresh',
          ),
        ],
      ),
      floatingActionButton: FloatingActionButton(
        onPressed: widget.onNewBookingPressed,
        backgroundColor: AppConstants.primaryTeal,
        tooltip: 'New Booking',
        child: const Icon(Icons.add_shopping_cart_rounded, color: Colors.white),
      ),
      body: Column(
        children: [
          // Ambient Connectivity Banner
          ConnectivityBanner(
            state: widget.isOnline ? ConnectivityState.online : ConnectivityState.offline,
            pendingCount: widget.pendingSyncCount,
          ),

          // Search Bar
          Container(
            padding: const EdgeInsets.fromLTRB(16, 12, 16, 8),
            color: Colors.white,
            child: TextField(
              controller: _searchController,
              decoration: InputDecoration(
                hintText: 'Search by retailer or booking #...',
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
                contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
              ),
              onChanged: (val) => setState(() => _searchQuery = val.trim()),
            ),
          ),

          // Horizontal Status Filter Tabs with Counts
          Container(
            color: Colors.white,
            padding: const EdgeInsets.only(bottom: 10),
            child: SingleChildScrollView(
              scrollDirection: Axis.horizontal,
              padding: const EdgeInsets.symmetric(horizontal: 16),
              child: Row(
                children: [
                  _buildFilterChip('all', 'All ($totalCount)'),
                  const SizedBox(width: 8),
                  _buildFilterChip('pending', 'Pending ($pendingCount)'),
                  const SizedBox(width: 8),
                  _buildFilterChip('synced', 'Synced ($syncedCount)'),
                  const SizedBox(width: 8),
                  if (conflictCount > 0) ...[
                    _buildFilterChip('conflict', 'Review ($conflictCount)'),
                    const SizedBox(width: 8),
                  ],
                  _buildFilterChip('cancelled', 'Cancelled ($cancelledCount)'),
                ],
              ),
            ),
          ),
          const Divider(height: 1),

          // Bookings List
          Expanded(
            child: filtered.isEmpty
                ? Center(
                    child: Padding(
                      padding: const EdgeInsets.all(32),
                      child: Column(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          Icon(Icons.receipt_long_outlined, size: 48, color: AppConstants.textTertiary),
                          const SizedBox(height: 12),
                          const Text(
                            'No bookings found',
                            style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold, color: AppConstants.textPrimary),
                          ),
                          const SizedBox(height: 4),
                          Text(
                            _searchQuery.isNotEmpty
                                ? 'No bookings match "$_searchQuery"'
                                : 'No bookings in the selected filter',
                            style: const TextStyle(fontSize: 13, color: AppConstants.textSecondary),
                          ),
                        ],
                      ),
                    ),
                  )
                : ListView.separated(
                    padding: const EdgeInsets.all(16),
                    itemCount: filtered.length,
                    separatorBuilder: (_, __) => const SizedBox(height: 10),
                    itemBuilder: (context, index) {
                      final b = filtered[index];
                      final id = b['id'] as String? ?? '';
                      final bookingNo = b['booking_no'] as String? ?? 'Offline (Pending)';
                      final partyName = b['party_name'] as String? ?? 'Customer';
                      final beatName = b['beat_name'] as String? ?? '';
                      final date = b['booking_date'] as String? ?? '';
                      final totalQty = b['total_qty'] as int? ?? 0;
                      final itemCount = b['item_count'] as int? ?? 0;
                      final status = b['status'] as String? ?? 'pending';

                      return Card(
                        child: InkWell(
                          onTap: () => widget.onBookingTapped(id),
                          borderRadius: BorderRadius.circular(AppConstants.cardRadius),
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
                                        style: const TextStyle(
                                          fontWeight: FontWeight.bold,
                                          fontSize: 15,
                                          color: AppConstants.textPrimary,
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
                                        color: AppConstants.primaryTeal,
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
                                      '$itemCount items • $totalQty units',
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
        ],
      ),
    );
  }

  Widget _buildFilterChip(String key, String label) {
    final isSelected = _selectedStatusFilter == key;
    return ChoiceChip(
      label: Text(label),
      selected: isSelected,
      selectedColor: AppConstants.primaryTeal.withOpacity(0.12),
      labelStyle: TextStyle(
        fontSize: 12,
        fontWeight: isSelected ? FontWeight.bold : FontWeight.w500,
        color: isSelected ? AppConstants.primaryTeal : AppConstants.textPrimary,
      ),
      side: BorderSide(
        color: isSelected ? AppConstants.primaryTeal : AppConstants.borderLight,
      ),
      onSelected: (_) => setState(() => _selectedStatusFilter = key),
    );
  }
}
