import 'package:flutter/material.dart';
import '../../../core/constants/app_constants.dart';

class BookingHistoryScreen extends StatefulWidget {
  final List<Map<String, dynamic>> bookings;
  final Function(String bookingId) onBookingTapped;
  final VoidCallback onRefresh;

  const BookingHistoryScreen({
    super.key,
    required this.bookings,
    required this.onBookingTapped,
    required this.onRefresh,
  });

  @override
  State<BookingHistoryScreen> createState() => _BookingHistoryScreenState();
}

class _BookingHistoryScreenState extends State<BookingHistoryScreen> {
  String _selectedStatusFilter = 'all';

  @override
  Widget build(BuildContext context) {
    final filtered = widget.bookings.where((b) {
      if (_selectedStatusFilter == 'all') return true;
      return b['status'] == _selectedStatusFilter;
    }).toList();

    return Scaffold(
      appBar: AppBar(
        title: const Text('My Bookings'),
        actions: [
          IconButton(
            icon: const Icon(Icons.refresh_rounded),
            onPressed: widget.onRefresh,
          ),
        ],
      ),
      body: Column(
        children: [
          // Filter Chips
          SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
            child: Row(
              children: [
                _buildFilterChip('all', 'All Bookings'),
                const SizedBox(width: 8),
                _buildFilterChip('pending', 'Pending Sync'),
                const SizedBox(width: 8),
                _buildFilterChip('synced', 'Synced'),
                const SizedBox(width: 8),
                _buildFilterChip('conflict', 'Conflict'),
                const SizedBox(width: 8),
                _buildFilterChip('cancelled', 'Cancelled'),
              ],
            ),
          ),
          const Divider(height: 1),

          // Bookings List
          Expanded(
            child: filtered.isEmpty
                ? const Center(
                    child: Text(
                      'No bookings match the selected filter',
                      style: TextStyle(color: AppConstants.textSecondary),
                    ),
                  )
                : ListView.separated(
                    padding: const EdgeInsets.all(16),
                    itemCount: filtered.length,
                    separatorBuilder: (_, __) => const SizedBox(height: 10),
                    itemBuilder: (context, index) {
                      final b = filtered[index];
                      final id = b['id'] as String;
                      final bookingNo = b['booking_no'] as String? ?? 'Offline (Pending)';
                      final partyName = b['party_name'] as String? ?? 'Customer Party';
                      final date = b['booking_date'] as String? ?? '';
                      final totalQty = b['total_qty'] as int? ?? 0;
                      final itemCount = b['item_count'] as int? ?? 0;
                      final status = b['status'] as String? ?? 'pending';

                      return Card(
                        child: InkWell(
                          onTap: () => widget.onBookingTapped(id),
                          borderRadius: BorderRadius.circular(10),
                          child: Padding(
                            padding: const EdgeInsets.all(14),
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Row(
                                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                                  children: [
                                    Text(
                                      bookingNo,
                                      style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 14),
                                    ),
                                    _buildStatusBadge(status),
                                  ],
                                ),
                                const SizedBox(height: 8),
                                Text(
                                  partyName,
                                  style: const TextStyle(fontWeight: FontWeight.w600, fontSize: 16),
                                ),
                                const SizedBox(height: 4),
                                Row(
                                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                                  children: [
                                    Text(
                                      date,
                                      style: const TextStyle(fontSize: 12, color: AppConstants.textSecondary),
                                    ),
                                    Text(
                                      '$totalQty units ($itemCount items)',
                                      style: const TextStyle(
                                        fontSize: 13,
                                        fontWeight: FontWeight.bold,
                                        color: AppConstants.primaryTeal,
                                      ),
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

  Widget _buildFilterChip(String value, String label) {
    final isSelected = _selectedStatusFilter == value;
    return ChoiceChip(
      label: Text(label),
      selected: isSelected,
      onSelected: (_) => setState(() => _selectedStatusFilter = value),
    );
  }

  Widget _buildStatusBadge(String status) {
    final color = switch (status) {
      'synced' => AppConstants.statusSynced,
      'conflict' => AppConstants.statusConflict,
      'cancelled' => AppConstants.statusCancelled,
      'failed' => AppConstants.statusFailed,
      _ => AppConstants.statusPending,
    };

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
      decoration: BoxDecoration(
        color: color.withOpacity(0.12),
        borderRadius: BorderRadius.circular(6),
        border: Border.all(color: color),
      ),
      child: Text(
        status.toUpperCase(),
        style: TextStyle(color: color, fontSize: 10, fontWeight: FontWeight.bold),
      ),
    );
  }
}
