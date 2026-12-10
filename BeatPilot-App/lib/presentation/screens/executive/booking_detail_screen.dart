import 'dart:async';
import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../../core/constants/app_constants.dart';
import '../../../data/repositories/booking_repository.dart';
import '../../providers/booking_provider.dart';
import '../../providers/sync_provider.dart';
import '../../widgets/cancel_booking_sheet.dart';
import '../../widgets/status_badge.dart';

class BookingDetailScreen extends ConsumerStatefulWidget {
  final Map<String, dynamic> booking;
  final List<Map<String, dynamic>> items;
  final FutureOr<void> Function(String reason)? onCancelBooking;
  final VoidCallback? onEditBooking;
  final bool isManager;

  const BookingDetailScreen({
    super.key,
    required this.booking,
    required this.items,
    this.onCancelBooking,
    this.onEditBooking,
    this.isManager = false,
  });

  @override
  ConsumerState<BookingDetailScreen> createState() => _BookingDetailScreenState();
}

class _BookingDetailScreenState extends ConsumerState<BookingDetailScreen> {
  late Map<String, dynamic> _booking;
  late List<Map<String, dynamic>> _items;
  bool _isLoadingExtra = false;
  bool _isCancelling = false;

  @override
  void initState() {
    super.initState();
    _booking = Map<String, dynamic>.from(widget.booking);
    _items = widget.items.map((e) => Map<String, dynamic>.from(e)).toList();

    // If items are empty, attempt to look up from local repository cache
    if (_items.isEmpty) {
      _loadBookingDetails();
    }
  }

  Future<void> _loadBookingDetails() async {
    final bookingId = _booking['id']?.toString();
    if (bookingId == null || bookingId.isEmpty) return;

    setState(() => _isLoadingExtra = true);
    try {
      final allBookings = await ref.read(bookingRepositoryProvider).getExecutiveBookings();
      final match = allBookings.firstWhere(
        (b) => b['id']?.toString() == bookingId,
        orElse: () => {},
      );

      if (match.isNotEmpty && mounted) {
        setState(() {
          _booking = Map<String, dynamic>.from(match);
          final rawItems = match['items'];
          if (rawItems is List) {
            _items = rawItems
                .whereType<Map>()
                .map((e) => Map<String, dynamic>.from(e))
                .toList();
          } else if (rawItems is String && rawItems.isNotEmpty) {
            try {
              final dec = jsonDecode(rawItems);
              if (dec is List) {
                _items = dec
                    .whereType<Map>()
                    .map((e) => Map<String, dynamic>.from(e))
                    .toList();
              }
            } catch (_) {}
          }
          _isLoadingExtra = false;
        });
      } else if (mounted) {
        setState(() => _isLoadingExtra = false);
      }
    } catch (_) {
      if (mounted) setState(() => _isLoadingExtra = false);
    }
  }

  Future<void> _handleCancelBooking(String reason) async {
    if (_isCancelling) return;
    if (widget.onCancelBooking != null) {
      await widget.onCancelBooking!(reason);
      return;
    }

    setState(() => _isCancelling = true);
    try {
      final result = await ref.read(bookingRepositoryProvider).cancelBooking(
            booking: _booking,
            reason: reason,
          );
      if (!mounted) return;

      final success = result['success'] == true;
      final message = result['message']?.toString() ?? 'Booking updated.';

      if (success) {
        ref.read(bookingRevisionProvider.notifier).state++;
        ref.read(syncProvider.notifier).refreshMetrics();
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            backgroundColor: AppConstants.successGreen,
            behavior: SnackBarBehavior.floating,
            content: Text(message),
          ),
        );
        Navigator.of(context).pop(true);
      } else {
        setState(() => _isCancelling = false);
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            backgroundColor: AppConstants.errorRed,
            behavior: SnackBarBehavior.floating,
            content: Text(message),
          ),
        );
      }
    } catch (_) {
      if (mounted) {
        setState(() => _isCancelling = false);
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            backgroundColor: AppConstants.errorRed,
            behavior: SnackBarBehavior.floating,
            content: Text('Could not cancel booking. Please retry.'),
          ),
        );
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final bookingNo = _booking['booking_no']?.toString() ?? 'Offline (Pending)';
    final partyName = _booking['party_name']?.toString() ?? 'Customer Retailer';
    final beatName = _booking['beat_name']?.toString() ?? '-';
    final rawArea = _booking['area_name']?.toString();
    final areaName = (rawArea != null && rawArea.trim().isNotEmpty) ? rawArea.trim() : '—';
    final collectionAmt = (_booking['collection_amount'] as num?)?.toDouble() ??
        double.tryParse(_booking['collection_amount']?.toString() ?? '') ??
        0.0;
    final date = _booking['booking_date']?.toString() ?? '';
    final status = _booking['status']?.toString() ?? 'pending';
    final remarks = _booking['remarks']?.toString();
    final cancelReason = _booking['cancel_reason']?.toString();
    final totalQty = (_booking['total_qty'] as num?)?.toInt() ??
        int.tryParse(_booking['total_qty']?.toString() ?? '') ??
        0;
    final totalLoose = (_booking['total_loose_qty'] as num?)?.toInt() ??
        int.tryParse(_booking['total_loose_qty']?.toString() ?? '') ??
        0;
    final createdByName = _booking['created_by_name']?.toString() ?? 'Field Executive';
    final createdByRole = _booking['created_by_role']?.toString() ?? 'executive';

    final isCancelled = status.toLowerCase() == 'cancelled';

    return Scaffold(
      backgroundColor: context.surfaceBg,
      appBar: AppBar(
        title: Text(bookingNo),
        actions: [
          if (!isCancelled && widget.onEditBooking != null)
            IconButton(
              icon: const Icon(Icons.edit_rounded),
              onPressed: widget.onEditBooking,
              tooltip: 'Edit Booking',
            ),
        ],
      ),
      body: SingleChildScrollView(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            // Status Banner Card
            Card(
              color: context.cardBg,
              child: Padding(
                padding: const EdgeInsets.all(16),
                child: Row(
                  children: [
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            'ORDER STATUS',
                            style: TextStyle(
                              fontSize: 11,
                              fontWeight: FontWeight.bold,
                              letterSpacing: 0.5,
                              color: context.textSecondary,
                            ),
                          ),
                          const SizedBox(height: 4),
                          Text(
                            partyName,
                            style: TextStyle(
                              fontSize: 18,
                              fontWeight: FontWeight.bold,
                              color: context.textPrimary,
                            ),
                          ),
                          const SizedBox(height: 2),
                          Text(
                            '$beatName • $areaName',
                            style: TextStyle(fontSize: 13, color: context.textSecondary),
                          ),
                        ],
                      ),
                    ),
                    StatusBadge(status: status),
                  ],
                ),
              ),
            ),
            const SizedBox(height: 16),

            // Cancellation Notice (if cancelled)
            if (isCancelled) ...[
              Container(
                padding: const EdgeInsets.all(14),
                decoration: BoxDecoration(
                  color: context.softRed,
                  borderRadius: BorderRadius.circular(AppConstants.cardRadius),
                  border: Border.all(color: context.softRedBorder),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Icon(Icons.cancel_rounded, color: context.softRedText, size: 18),
                        const SizedBox(width: 8),
                        Text(
                          'This booking has been cancelled',
                          style: TextStyle(fontWeight: FontWeight.bold, color: context.softRedText, fontSize: 13),
                        ),
                      ],
                    ),
                    if (cancelReason != null && cancelReason.isNotEmpty) ...[
                      const SizedBox(height: 6),
                      Text(
                        'Reason: "$cancelReason"',
                        style: TextStyle(fontSize: 13, color: context.softRedText),
                      ),
                    ],
                  ],
                ),
              ),
              const SizedBox(height: 16),
            ],

            // Order Breakdown Card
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
                        Text(
                          'Ordered Line Items',
                          style: TextStyle(fontSize: 15, fontWeight: FontWeight.bold, color: context.textPrimary),
                        ),
                        if (_isLoadingExtra)
                          const SizedBox(
                            width: 14,
                            height: 14,
                            child: CircularProgressIndicator(strokeWidth: 2),
                          )
                        else
                          Text(
                            '${_items.length} items',
                            style: TextStyle(fontSize: 13, color: context.textSecondary),
                          ),
                      ],
                    ),
                    const SizedBox(height: 12),
                    Divider(height: 1, color: context.cardBorder),
                    const SizedBox(height: 12),

                    if (_items.isEmpty)
                      Container(
                        padding: const EdgeInsets.all(14),
                        decoration: BoxDecoration(
                          color: context.surfaceBg,
                          borderRadius: BorderRadius.circular(AppConstants.cardRadius),
                          border: Border.all(color: context.cardBorder),
                        ),
                        child: Row(
                          children: [
                            Icon(Icons.inventory_2_outlined, color: context.textSecondary, size: 24),
                            const SizedBox(width: 12),
                            Expanded(
                              child: Text(
                                totalLoose > 0
                                    ? 'Total: $totalQty units + $totalLoose loose pieces.'
                                    : 'Total: $totalQty units ordered.',
                                style: TextStyle(fontSize: 13, color: context.textPrimary, fontWeight: FontWeight.w600),
                              ),
                            ),
                          ],
                        ),
                      )
                    else
                      ListView.separated(
                        shrinkWrap: true,
                        physics: const NeverScrollableScrollPhysics(),
                        itemCount: _items.length,
                        separatorBuilder: (_, __) => Padding(
                          padding: const EdgeInsets.symmetric(vertical: 8),
                          child: Divider(height: 1, color: context.cardBorder),
                        ),
                        itemBuilder: (context, index) {
                          final item = _items[index];
                          final pName = item['product_name']?.toString() ?? item['name']?.toString() ?? 'Product';
                          final unit = item['unit']?.toString() ?? 'Bag';
                          final qty = (item['quantity'] as num?)?.toInt() ??
                              int.tryParse(item['quantity']?.toString() ?? '') ??
                              0;
                          final looseQty = (item['loose_quantity'] as num?)?.toInt() ??
                              int.tryParse(item['loose_quantity']?.toString() ?? '') ??
                              0;
                          final packSize = (item['pack_size'] as num?)?.toInt() ??
                              int.tryParse(item['pack_size']?.toString() ?? '') ??
                              1;
                          final secondaryUnit = item['secondary_unit']?.toString() ?? 'Nos';

                          String displayQty;
                          if (qty > 0 && looseQty > 0) {
                            displayQty = '$qty $unit + $looseQty $secondaryUnit';
                          } else if (qty > 0) {
                            displayQty = '$qty $unit';
                          } else if (looseQty > 0) {
                            displayQty = '$looseQty $secondaryUnit';
                          } else {
                            displayQty = '0 $unit';
                          }

                          return Row(
                            children: [
                              Container(
                                width: 28,
                                height: 28,
                                decoration: BoxDecoration(
                                  color: context.surfaceBg,
                                  borderRadius: BorderRadius.circular(6),
                                  border: Border.all(color: context.cardBorder),
                                ),
                                alignment: Alignment.center,
                                child: Text(
                                  '${index + 1}',
                                  style: TextStyle(fontSize: 12, fontWeight: FontWeight.bold, color: context.textSecondary),
                                ),
                              ),
                              const SizedBox(width: 12),
                              Expanded(
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Text(
                                      pName,
                                      style: TextStyle(fontSize: 14, fontWeight: FontWeight.w600, color: context.textPrimary),
                                    ),
                                    Text(
                                      packSize > 1
                                          ? '1 $unit = $packSize $secondaryUnit'
                                          : 'Unit: $unit',
                                      style: TextStyle(fontSize: 11, color: context.textSecondary),
                                    ),
                                  ],
                                ),
                              ),
                              Container(
                                padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                                decoration: BoxDecoration(
                                  color: context.softOrange,
                                  borderRadius: BorderRadius.circular(6),
                                  border: Border.all(color: context.softOrangeBorder),
                                ),
                                child: Text(
                                  displayQty,
                                  style: TextStyle(fontSize: 13, fontWeight: FontWeight.bold, color: context.softOrangeText),
                                ),
                              ),
                            ],
                          );
                        },
                      ),
                    const SizedBox(height: 16),
                    Divider(height: 1, color: context.cardBorder),
                    const SizedBox(height: 12),

                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        Text(
                          'Total Units',
                          style: TextStyle(fontSize: 15, fontWeight: FontWeight.bold, color: context.textPrimary),
                        ),
                        Text(
                          totalLoose > 0
                              ? '$totalQty Units + $totalLoose Loose'
                              : '$totalQty Units',
                          style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold, color: context.brandPrimary),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
            ),
            const SizedBox(height: 16),

            // Metadata & Audit Timeline
            Card(
              color: context.cardBg,
              child: Padding(
                padding: const EdgeInsets.all(16),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'Audit & Delivery Information',
                      style: TextStyle(fontSize: 14, fontWeight: FontWeight.bold, color: context.textPrimary),
                    ),
                    const SizedBox(height: 12),
                    _buildMetaRow('Booking Date', date, context),
                    const SizedBox(height: 8),
                    _buildMetaRow('Created By', '$createdByName (${createdByRole.toUpperCase()})', context),
                    if (collectionAmt > 0) ...[
                      const SizedBox(height: 8),
                      _buildMetaRow(
                        'Collection Amount',
                        '₹${collectionAmt.toStringAsFixed(collectionAmt == collectionAmt.roundToDouble() ? 0 : 2)}',
                        context,
                      ),
                    ],
                    if (remarks != null && remarks.isNotEmpty) ...[
                      const SizedBox(height: 8),
                      _buildMetaRow('Delivery Remarks', remarks, context),
                    ],
                  ],
                ),
              ),
            ),
            const SizedBox(height: 24),

            // Cancel Booking CTA (if not already cancelled)
            if (!isCancelled)
              OutlinedButton.icon(
                onPressed: _isCancelling
                    ? null
                    : () async {
                        final reason = await CancelBookingSheet.show(context, bookingNo: bookingNo);
                        if (reason != null && reason.isNotEmpty) {
                          await _handleCancelBooking(reason);
                        }
                      },
                icon: _isCancelling
                    ? const SizedBox(
                        width: 18,
                        height: 18,
                        child: CircularProgressIndicator(strokeWidth: 2, color: AppConstants.errorRed),
                      )
                    : const Icon(Icons.cancel_outlined, color: AppConstants.errorRed),
                label: Text(
                  _isCancelling ? 'Cancelling Booking...' : 'Cancel Booking',
                  style: const TextStyle(color: AppConstants.errorRed, fontWeight: FontWeight.bold),
                ),
                style: OutlinedButton.styleFrom(
                  side: const BorderSide(color: AppConstants.errorRed),
                  padding: const EdgeInsets.symmetric(vertical: 14),
                ),
              ),
          ],
        ),
      ),
    );
  }

  Widget _buildMetaRow(String label, String value, BuildContext context) {
    return Row(
      mainAxisAlignment: MainAxisAlignment.spaceBetween,
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(label, style: TextStyle(fontSize: 13, color: context.textSecondary)),
        const SizedBox(width: 16),
        Flexible(
          child: Text(
            value,
            textAlign: TextAlign.end,
            style: TextStyle(fontSize: 13, fontWeight: FontWeight.w600, color: context.textPrimary),
          ),
        ),
      ],
    );
  }
}
