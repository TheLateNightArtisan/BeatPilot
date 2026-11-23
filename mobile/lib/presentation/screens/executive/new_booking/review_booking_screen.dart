import 'package:flutter/material.dart';
import '../../../../core/constants/app_constants.dart';
import '../../../../domain/models/booking_draft.dart';

class ReviewBookingScreen extends StatefulWidget {
  final BookingDraft draft;
  final Function(String remarks) onSubmit;
  final bool isSubmitting;

  const ReviewBookingScreen({
    super.key,
    required this.draft,
    required this.onSubmit,
    this.isSubmitting = false,
  });

  @override
  State<ReviewBookingScreen> createState() => _ReviewBookingScreenState();
}

class _ReviewBookingScreenState extends State<ReviewBookingScreen> {
  late TextEditingController _remarksController;

  @override
  void initState() {
    super.initState();
    _remarksController = TextEditingController(text: widget.draft.remarks ?? '');
  }

  @override
  void dispose() {
    _remarksController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final items = widget.draft.items.values.toList();

    return Scaffold(
      appBar: AppBar(
        title: const Text('Review Booking - Step 3 of 3'),
      ),
      body: SingleChildScrollView(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            // Party Info Card
            Card(
              child: Padding(
                padding: const EdgeInsets.all(16),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Text(
                      'Customer & Route',
                      style: TextStyle(fontSize: 14, fontWeight: FontWeight.bold, color: AppConstants.textSecondary),
                    ),
                    const SizedBox(height: 8),
                    Text(
                      widget.draft.partyName ?? 'Unknown Party',
                      style: const TextStyle(fontSize: 18, fontWeight: FontWeight.bold, color: AppConstants.textPrimary),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      '${widget.draft.beatName} • ${widget.draft.areaName}',
                      style: const TextStyle(fontSize: 13, color: AppConstants.textSecondary),
                    ),
                  ],
                ),
              ),
            ),
            const SizedBox(height: 16),

            // Order Items Card
            Card(
              child: Padding(
                padding: const EdgeInsets.all(16),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        const Text(
                          'Order Items',
                          style: TextStyle(fontSize: 14, fontWeight: FontWeight.bold, color: AppConstants.textSecondary),
                        ),
                        Text(
                          '${widget.draft.totalItems} line items',
                          style: const TextStyle(fontSize: 12, color: AppConstants.textSecondary),
                        ),
                      ],
                    ),
                    const Divider(height: 20),
                    ListView.separated(
                      shrinkWrap: true,
                      physics: const NeverScrollableScrollPhysics(),
                      itemCount: items.length,
                      separatorBuilder: (_, __) => const Divider(height: 12),
                      itemBuilder: (context, idx) {
                        final item = items[idx];
                        return Row(
                          children: [
                            Expanded(
                              child: Text(
                                item.productName,
                                style: const TextStyle(fontWeight: FontWeight.w600, fontSize: 14),
                              ),
                            ),
                            Text(
                              '${item.quantity} ${item.unit ?? 'pcs'}',
                              style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 14, color: AppConstants.primaryTeal),
                            ),
                          ],
                        );
                      },
                    ),
                    const Divider(height: 20),
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        const Text('Total Quantity', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 16)),
                        Text(
                          '${widget.draft.totalQuantity} units',
                          style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 18, color: AppConstants.primaryTeal),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
            ),
            const SizedBox(height: 16),

            // Remarks Card
            Card(
              child: Padding(
                padding: const EdgeInsets.all(16),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Text(
                      'Delivery Remarks / Notes',
                      style: TextStyle(fontSize: 14, fontWeight: FontWeight.bold, color: AppConstants.textSecondary),
                    ),
                    const SizedBox(height: 8),
                    TextField(
                      controller: _remarksController,
                      maxLines: 2,
                      decoration: const InputDecoration(
                        hintText: 'e.g. Urgent morning delivery requested...',
                      ),
                    ),
                  ],
                ),
              ),
            ),
            const SizedBox(height: 16),

            // Offline Guarantee Banner
            Container(
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: AppConstants.successGreen.withOpacity(0.1),
                borderRadius: BorderRadius.circular(8),
                border: Border.all(color: AppConstants.successGreen.withOpacity(0.5)),
              ),
              child: const Row(
                children: [
                  Icon(Icons.offline_pin_rounded, color: AppConstants.successGreen, size: 24),
                  SizedBox(width: 10),
                  Expanded(
                    child: Text(
                      'Offline First: Order is saved locally immediately and will sync automatically when network is available.',
                      style: TextStyle(fontSize: 12, color: Color(0xFF065F46)),
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 24),

            // Submit Button
            ElevatedButton(
              onPressed: widget.isSubmitting ? null : () => widget.onSubmit(_remarksController.text.trim()),
              style: ElevatedButton.styleFrom(
                padding: const EdgeInsets.symmetric(vertical: 16),
              ),
              child: widget.isSubmitting
                  ? const SizedBox(
                      width: 22,
                      height: 22,
                      child: CircularProgressIndicator(color: Colors.white, strokeWidth: 2),
                    )
                  : const Text('Confirm & Save Booking', style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold)),
            ),
          ],
        ),
      ),
    );
  }
}
