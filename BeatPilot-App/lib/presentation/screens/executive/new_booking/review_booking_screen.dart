import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import '../../../../core/constants/app_constants.dart';
import '../../../../data/repositories/booking_repository.dart';
import '../../../../domain/models/booking_draft.dart';
import '../../../providers/auth_provider.dart';
import '../../../providers/booking_provider.dart';
import '../../../providers/sync_provider.dart';

class ReviewBookingScreen extends ConsumerStatefulWidget {
  final BookingDraft draft;
  final Function(String remarks)? onSubmit;
  final VoidCallback onEditItems;
  final bool isOnline;

  const ReviewBookingScreen({
    super.key,
    required this.draft,
    this.onSubmit,
    required this.onEditItems,
    this.isOnline = true,
  });

  @override
  ConsumerState<ReviewBookingScreen> createState() => _ReviewBookingScreenState();
}

class _ReviewBookingScreenState extends ConsumerState<ReviewBookingScreen> {
  late TextEditingController _remarksController;
  late TextEditingController _collectionController;
  bool _isSubmitting = false;

  final List<String> _quickRemarks = [
    'Urgent Delivery',
    'Morning Delivery',
    'Payment on Delivery',
    'Check Stock First',
  ];

  @override
  void initState() {
    super.initState();
    _remarksController = TextEditingController(text: widget.draft.remarks ?? '');
    final initialAmt = widget.draft.collectionAmount;
    _collectionController = TextEditingController(
      text: initialAmt > 0 ? initialAmt.toStringAsFixed(2).replaceFirst(RegExp(r'\.?0+$'), '') : '',
    );
  }

  @override
  void dispose() {
    _remarksController.dispose();
    _collectionController.dispose();
    super.dispose();
  }

  Future<void> _handleConfirmSubmit() async {
    if (_isSubmitting) return;

    final remarks = _remarksController.text.trim();
    final rawAmt = _collectionController.text.trim();
    final collectionAmt = rawAmt.isEmpty ? 0.0 : (double.tryParse(rawAmt) ?? -1.0);
    if (collectionAmt < 0) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          backgroundColor: AppConstants.errorRed,
          content: Text('Please enter a valid non-negative rupee collection amount.'),
        ),
      );
      return;
    }

    widget.draft.collectionAmount = collectionAmt;
    if (widget.onSubmit != null) {
      widget.onSubmit!(remarks);
      return;
    }

    setState(() => _isSubmitting = true);

    try {
      final auth = ref.read(authNotifierProvider);
      final execId = auth.userId ?? '';
      final tenantId = auth.tenantId ?? '';

      final repo = ref.read(bookingRepositoryProvider);
      final result = await repo.saveAndSubmitBooking(
        draft: widget.draft,
        executiveId: execId,
        tenantId: tenantId,
        remarks: remarks,
        collectionAmount: collectionAmt,
      );

      if (!mounted) return;

      final bool isSuccess = result['success'] as bool? ?? true;
      final String bookingNo = result['booking_no'] as String? ?? 'Saved';
      final String msg = result['message'] as String? ?? 'Booking recorded successfully.';

      if (isSuccess) {
        final shortMsg = bookingNo.isNotEmpty && bookingNo != 'Draft' && bookingNo != 'Saved'
            ? 'Order #$bookingNo placed!'
            : 'Order recorded successfully!';
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            backgroundColor: AppConstants.successGreen,
            behavior: SnackBarBehavior.floating,
            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
            content: Row(
              children: [
                const Icon(Icons.check_circle_rounded, color: Colors.white, size: 20),
                const SizedBox(width: 8),
                Expanded(child: Text(shortMsg, style: const TextStyle(fontWeight: FontWeight.bold))),
              ],
            ),
            duration: const Duration(seconds: 3),
          ),
        );
        // Clear draft and notify dashboard / history / sync center to reload immediately
        widget.draft.clear();
        ref.read(bookingRevisionProvider.notifier).state++;
        ref.read(syncProvider.notifier).refreshMetrics();
        context.go('/executive');
      } else {
        setState(() => _isSubmitting = false);
        final cleanMsg = msg.trim();
        final shortErr = cleanMsg.isEmpty
            ? 'Failed to submit order. Please retry.'
            : (cleanMsg.length > 120 ? '${cleanMsg.substring(0, 117)}...' : cleanMsg);
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            backgroundColor: AppConstants.errorRed,
            behavior: SnackBarBehavior.floating,
            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
            content: Text(shortErr, maxLines: 3, overflow: TextOverflow.ellipsis),
          ),
        );
      }
    } catch (_) {
      if (mounted) {
        setState(() => _isSubmitting = false);
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            backgroundColor: AppConstants.errorRed,
            behavior: SnackBarBehavior.floating,
            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
            content: const Text('Failed to submit order. Please retry.'),
          ),
        );
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final items = widget.draft.items.values.where((i) => i.hasSelection).toList();

    return Scaffold(
      backgroundColor: context.surfaceBg,
      appBar: AppBar(
        title: const Text('Review Booking - Step 3 of 3'),
      ),
      body: Column(
        children: [
          // 3-Step Progress Stepper Header
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
            decoration: BoxDecoration(
              color: context.cardBg,
              border: Border(bottom: BorderSide(color: context.cardBorder)),
            ),
            child: Row(
              children: [
                _buildStepItem('1. Retailer', isActive: false, isDone: true),
                const SizedBox(width: 8),
                Icon(Icons.arrow_forward_ios_rounded, size: 12, color: context.brandPrimary),
                const SizedBox(width: 8),
                _buildStepItem('2. Products', isActive: false, isDone: true),
                const SizedBox(width: 8),
                Icon(Icons.arrow_forward_ios_rounded, size: 12, color: context.brandPrimary),
                const SizedBox(width: 8),
                _buildStepItem('3. Review', isActive: true, isDone: false),
              ],
            ),
          ),

          // Scrollable Summary
          Expanded(
            child: SingleChildScrollView(
              padding: const EdgeInsets.fromLTRB(16, 16, 16, 24),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  // Retailer & Beat Summary Card
                  Card(
                    child: Padding(
                      padding: const EdgeInsets.all(16),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Row(
                            children: [
                              Container(
                                padding: const EdgeInsets.all(8),
                                decoration: BoxDecoration(
                                  color: context.softBlue,
                                  borderRadius: BorderRadius.circular(8),
                                  border: Border.all(color: context.softBlueBorder),
                                ),
                                child: Icon(Icons.storefront_rounded, color: context.brandPrimary, size: 24),
                              ),
                              const SizedBox(width: 12),
                              Expanded(
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Text(
                                      widget.draft.partyName ?? 'Retailer',
                                      style: TextStyle(
                                        fontSize: 16,
                                        fontWeight: FontWeight.bold,
                                        color: context.textPrimary,
                                      ),
                                    ),
                                    const SizedBox(height: 2),
                                    Text(
                                      'Target Retailer Shop',
                                      style: TextStyle(
                                        fontSize: 12,
                                        color: context.textSecondary,
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                            ],
                          ),
                          const SizedBox(height: 14),
                          const Divider(height: 1),
                          const SizedBox(height: 14),
                          Row(
                            children: [
                              Expanded(
                                child: _buildInfoPair('Beat (Route)', widget.draft.beatName ?? '-'),
                              ),
                              Expanded(
                                child: _buildInfoPair(
                                  'Area / Locality',
                                  (widget.draft.areaName != null && widget.draft.areaName!.isNotEmpty)
                                      ? widget.draft.areaName!
                                      : '—',
                                ),
                              ),
                            ],
                          ),
                        ],
                      ),
                    ),
                  ),

                  const SizedBox(height: 16),

                  // Order Items Breakdown Card
                  Card(
                    child: Padding(
                      padding: const EdgeInsets.all(16),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Row(
                            mainAxisAlignment: MainAxisAlignment.spaceBetween,
                            children: [
                              Text(
                                'Order Items (${items.length})',
                                style: TextStyle(
                                  fontSize: 15,
                                  fontWeight: FontWeight.bold,
                                  color: context.textPrimary,
                                ),
                              ),
                              TextButton.icon(
                                onPressed: widget.onEditItems,
                                icon: const Icon(Icons.edit_outlined, size: 16),
                                label: const Text('Edit Items'),
                              ),
                            ],
                          ),
                          const SizedBox(height: 8),
                          const Divider(height: 1),
                          const SizedBox(height: 12),

                          // Items List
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
                                      style: TextStyle(
                                        fontSize: 12,
                                        fontWeight: FontWeight.bold,
                                        color: context.textSecondary,
                                      ),
                                    ),
                                  ),
                                  const SizedBox(width: 12),
                                  Expanded(
                                    child: Column(
                                      crossAxisAlignment: CrossAxisAlignment.start,
                                      children: [
                                        Text(
                                          item.productName,
                                          style: TextStyle(
                                            fontSize: 14,
                                            fontWeight: FontWeight.w600,
                                            color: context.textPrimary,
                                          ),
                                        ),
                                        const SizedBox(height: 2),
                                        Text(
                                          item.packSize > 1
                                              ? '1 ${item.unit} = ${item.packSize} ${item.secondaryUnit}'
                                              : 'Unit: ${item.unit}',
                                          style: TextStyle(
                                            fontSize: 11,
                                            color: context.textSecondary,
                                          ),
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
                                      item.displayQuantity,
                                      style: TextStyle(
                                        fontSize: 13,
                                        fontWeight: FontWeight.bold,
                                        color: context.softOrangeText,
                                      ),
                                    ),
                                  ),
                                ],
                              );
                            },
                          ),
                          const SizedBox(height: 16),
                          const Divider(height: 1),
                          const SizedBox(height: 12),

                          // Total summary row
                          Container(
                            padding: const EdgeInsets.all(12),
                            decoration: BoxDecoration(
                              color: context.softBlue,
                              borderRadius: BorderRadius.circular(8),
                              border: Border.all(color: context.softBlueBorder),
                            ),
                            child: Row(
                              mainAxisAlignment: MainAxisAlignment.spaceBetween,
                              children: [
                                Text(
                                  'Total Summary:',
                                  style: TextStyle(fontSize: 13, fontWeight: FontWeight.bold, color: context.softBlueText),
                                ),
                                const SizedBox(width: 8),
                                Expanded(
                                  child: Text(
                                    widget.draft.totalLooseQuantity > 0
                                        ? '${widget.draft.totalQuantity} units + ${widget.draft.totalLooseQuantity} loose (${widget.draft.totalPieces} total pieces)'
                                        : '${widget.draft.totalQuantity} units',
                                    textAlign: TextAlign.end,
                                    style: TextStyle(
                                      fontSize: 13,
                                      fontWeight: FontWeight.bold,
                                      color: context.brandPrimary,
                                    ),
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),

                  const SizedBox(height: 16),

                  // Collection Amount (INR) Card
                  Card(
                    child: Padding(
                      padding: const EdgeInsets.all(16),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Row(
                            children: [
                              const Icon(Icons.currency_rupee_rounded, size: 18, color: AppConstants.successGreen),
                              const SizedBox(width: 8),
                              Text(
                                'Collection Amount in ₹ (Optional)',
                                style: TextStyle(
                                  fontSize: 14,
                                  fontWeight: FontWeight.bold,
                                  color: context.textPrimary,
                                ),
                              ),
                            ],
                          ),
                          const SizedBox(height: 10),
                          TextField(
                            controller: _collectionController,
                            keyboardType: const TextInputType.numberWithOptions(decimal: true),
                            inputFormatters: [
                              FilteringTextInputFormatter.allow(RegExp(r'^\d*\.?\d{0,2}')),
                            ],
                            decoration: const InputDecoration(
                              prefixText: '₹ ',
                              hintText: '0.00 (enter cash / payment collected)',
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),

                  const SizedBox(height: 16),

                  // Delivery Remarks Card
                  Card(
                    child: Padding(
                      padding: const EdgeInsets.all(16),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Row(
                            children: [
                              const Icon(Icons.note_alt_outlined, size: 18, color: AppConstants.royalBlue),
                              const SizedBox(width: 8),
                              Text(
                                'Order Remarks (Optional)',
                                style: TextStyle(
                                  fontSize: 14,
                                  fontWeight: FontWeight.bold,
                                  color: context.textPrimary,
                                ),
                              ),
                            ],
                          ),
                          const SizedBox(height: 12),
                          TextField(
                            controller: _remarksController,
                            maxLines: 2,
                            decoration: const InputDecoration(
                              hintText: 'Add instructions, e.g. deliver before 11 AM...',
                            ),
                          ),
                          const SizedBox(height: 10),
                          Wrap(
                            spacing: 8,
                            children: _quickRemarks.map((qr) {
                              return ActionChip(
                                label: Text(qr, style: const TextStyle(fontSize: 11)),
                                onPressed: () {
                                  final current = _remarksController.text.trim();
                                  if (current.isEmpty) {
                                    _remarksController.text = qr;
                                  } else {
                                    _remarksController.text = '$current, $qr';
                                  }
                                },
                              );
                            }).toList(),
                          ),
                        ],
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
      bottomNavigationBar: Container(
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
        decoration: BoxDecoration(
          color: context.cardBg,
          border: Border(top: BorderSide(color: context.cardBorder)),
          boxShadow: [
            BoxShadow(
              color: Colors.black.withOpacity(0.08),
              blurRadius: 8,
              offset: const Offset(0, -3),
            ),
          ],
        ),
        child: SafeArea(
          top: false,
          child: SizedBox(
            width: double.infinity,
            height: 50,
            child: ElevatedButton.icon(
              onPressed: _isSubmitting ? null : _handleConfirmSubmit,
              icon: _isSubmitting
                  ? const SizedBox(
                      width: 20,
                      height: 20,
                      child: CircularProgressIndicator(
                        strokeWidth: 2,
                        valueColor: AlwaysStoppedAnimation(Colors.white),
                      ),
                    )
                  : const Icon(Icons.check_circle_rounded, color: Colors.white),
              label: Text(
                _isSubmitting ? 'Recording Booking...' : 'Confirm & Submit Booking',
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(fontSize: 15, fontWeight: FontWeight.bold, color: Colors.white),
              ),
              style: ElevatedButton.styleFrom(
                backgroundColor: AppConstants.primaryOrange,
                foregroundColor: Colors.white,
                minimumSize: const Size(double.infinity, 50),
                padding: const EdgeInsets.symmetric(horizontal: 16),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(AppConstants.buttonRadius),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildInfoPair(String label, String value) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          label,
          style: TextStyle(fontSize: 11, color: context.textSecondary),
        ),
        const SizedBox(height: 2),
        Text(
          value,
          style: TextStyle(fontSize: 14, fontWeight: FontWeight.w600, color: context.textPrimary),
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
        ),
      ],
    );
  }

  Widget _buildStepItem(String title, {required bool isActive, required bool isDone}) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
      decoration: BoxDecoration(
        color: isActive ? context.brandPrimary : (isDone ? context.softBlue : context.surfaceBg),
        borderRadius: BorderRadius.circular(AppConstants.chipRadius),
        border: Border.all(
          color: isActive ? context.brandPrimary : (isDone ? context.softBlueBorder : context.cardBorder),
        ),
      ),
      child: Text(
        title,
        style: TextStyle(
          fontSize: 12,
          fontWeight: FontWeight.bold,
          color: isActive ? Colors.white : (isDone ? context.softBlueText : context.textSecondary),
        ),
      ),
    );
  }
}
