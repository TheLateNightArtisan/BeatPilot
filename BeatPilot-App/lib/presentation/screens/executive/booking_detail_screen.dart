import 'package:flutter/material.dart';
import '../../../core/constants/app_constants.dart';
import '../../widgets/cancel_booking_sheet.dart';
import '../../widgets/status_badge.dart';

class BookingDetailScreen extends StatelessWidget {
  final Map<String, dynamic> booking;
  final List<Map<String, dynamic>> items;
  final Function(String reason) onCancelBooking;
  final VoidCallback? onEditBooking;
  final bool isManager;

  const BookingDetailScreen({
    super.key,
    required this.booking,
    required this.items,
    required this.onCancelBooking,
    this.onEditBooking,
    this.isManager = false,
  });

  @override
  Widget build(BuildContext context) {
    final bookingNo = booking['booking_no'] as String? ?? 'Offline (Pending)';
    final partyName = booking['party_name'] as String? ?? 'Customer Retailer';
    final beatName = booking['beat_name'] as String? ?? '-';
    final areaName = booking['area_name'] as String? ?? '-';
    final date = booking['booking_date'] as String? ?? '';
    final status = booking['status'] as String? ?? 'pending';
    final remarks = booking['remarks'] as String?;
    final cancelReason = booking['cancel_reason'] as String?;
    final totalQty = booking['total_qty'] as int? ?? 0;
    final createdByName = booking['created_by_name'] as String? ?? 'Rahul (Executive)';
    final createdByRole = booking['created_by_role'] as String? ?? 'executive';

    final isCancelled = status.toLowerCase() == 'cancelled';

    return Scaffold(
      backgroundColor: context.surfaceBg,
      appBar: AppBar(
        title: Text(bookingNo),
        actions: [
          if (!isCancelled && onEditBooking != null)
            IconButton(
              icon: const Icon(Icons.edit_rounded),
              onPressed: onEditBooking,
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
                            style: TextStyle(fontSize: 11, fontWeight: FontWeight.bold, letterSpacing: 0.5, color: context.textSecondary),
                          ),
                          const SizedBox(height: 4),
                          Text(
                            partyName,
                            style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold, color: context.textPrimary),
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
                        Text(
                          '${items.length} items',
                          style: TextStyle(fontSize: 13, color: context.textSecondary),
                        ),
                      ],
                    ),
                    const SizedBox(height: 12),
                    Divider(height: 1, color: context.cardBorder),
                    const SizedBox(height: 12),

                    ListView.separated(
                      shrinkWrap: true,
                      physics: const NeverScrollableScrollPhysics(),
                      itemCount: items.length,
                      separatorBuilder: (_, __) => Padding(
                        padding: const EdgeInsets.symmetric(vertical: 8),
                        child: Divider(height: 1, color: context.cardBorder),
                      ),
                      itemBuilder: (context, index) {
                        final item = items[index];
                        final pName = item['product_name'] as String? ?? 'Product';
                        final unit = item['unit'] as String? ?? 'Bag';
                        final qty = (item['quantity'] as num?)?.toInt() ?? 0;
                        final looseQty = (item['loose_quantity'] as num?)?.toInt() ?? 0;
                        final packSize = (item['pack_size'] as num?)?.toInt() ?? 1;
                        final secondaryUnit = item['secondary_unit'] as String? ?? 'Nos';

                        String displayQty;
                        if (packSize <= 1) {
                          displayQty = '$qty $unit';
                        } else if (qty > 0 && looseQty > 0) {
                          displayQty = '$qty $unit + $looseQty $secondaryUnit';
                        } else if (qty > 0) {
                          displayQty = '$qty $unit';
                        } else {
                          displayQty = '$looseQty $secondaryUnit';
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
                          '$totalQty Units',
                          style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold, color: context.brandPrimary),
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
                onPressed: () async {
                  final reason = await CancelBookingSheet.show(context, bookingNo: bookingNo);
                  if (reason != null && reason.isNotEmpty) {
                    onCancelBooking(reason);
                  }
                },
                icon: const Icon(Icons.cancel_outlined, color: AppConstants.errorRed),
                label: const Text('Cancel Booking', style: TextStyle(color: AppConstants.errorRed, fontWeight: FontWeight.bold)),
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
