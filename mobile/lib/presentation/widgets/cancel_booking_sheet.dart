import 'package:flutter/material.dart';
import '../../core/constants/app_constants.dart';

class CancelBookingSheet extends StatefulWidget {
  final String bookingNo;
  final ValueChanged<String> onConfirmCancel;

  const CancelBookingSheet({
    super.key,
    required this.bookingNo,
    required this.onConfirmCancel,
  });

  static Future<String?> show(BuildContext context, {required String bookingNo}) {
    return showModalBottomSheet<String>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (ctx) => CancelBookingSheet(
        bookingNo: bookingNo,
        onConfirmCancel: (reason) => Navigator.of(ctx).pop(reason),
      ),
    );
  }

  @override
  State<CancelBookingSheet> createState() => _CancelBookingSheetState();
}

class _CancelBookingSheetState extends State<CancelBookingSheet> {
  final _reasonController = TextEditingController();
  String? _selectedPreset;

  final List<String> _presets = [
    'Shop closed',
    'Stock unavailable',
    'Price dispute',
    'Duplicate booking',
    'Retailer cancelled',
  ];

  @override
  void initState() {
    super.initState();
    _reasonController.addListener(() => setState(() {}));
  }

  @override
  void dispose() {
    _reasonController.dispose();
    super.dispose();
  }

  bool get _isValid => _reasonController.text.trim().length >= 5;

  void _selectPreset(String preset) {
    setState(() {
      _selectedPreset = preset;
      _reasonController.text = preset;
    });
  }

  @override
  Widget build(BuildContext context) {
    final bottomInset = MediaQuery.of(context).viewInsets.bottom;

    return Container(
      decoration: const BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      ),
      padding: EdgeInsets.fromLTRB(20, 16, 20, 20 + bottomInset),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          // Drag handle
          Center(
            child: Container(
              width: 36,
              height: 4,
              decoration: BoxDecoration(
                color: AppConstants.borderLight,
                borderRadius: BorderRadius.circular(2),
              ),
            ),
          ),
          const SizedBox(height: 16),

          // Title & Description
          Row(
            children: [
              Container(
                padding: const EdgeInsets.all(8),
                decoration: BoxDecoration(
                  color: AppConstants.errorRed.withOpacity(0.1),
                  shape: BoxShape.circle,
                ),
                child: const Icon(Icons.cancel_outlined, color: AppConstants.errorRed, size: 24),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Text(
                      'Cancel Booking',
                      style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold, color: AppConstants.textPrimary),
                    ),
                    Text(
                      'Booking: ${widget.bookingNo}',
                      style: const TextStyle(fontSize: 13, color: AppConstants.textSecondary),
                    ),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 16),
          const Divider(height: 1),
          const SizedBox(height: 16),

          const Text(
            'Select Reason',
            style: TextStyle(fontSize: 13, fontWeight: FontWeight.w600, color: AppConstants.textSecondary),
          ),
          const SizedBox(height: 8),

          // Preset Chips
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: _presets.map((preset) {
              final isSelected = _selectedPreset == preset;
              return ChoiceChip(
                label: Text(preset),
                selected: isSelected,
                selectedColor: AppConstants.errorRed.withOpacity(0.12),
                labelStyle: TextStyle(
                  fontSize: 12,
                  fontWeight: FontWeight.w500,
                  color: isSelected ? AppConstants.errorRed : AppConstants.textPrimary,
                ),
                side: BorderSide(
                  color: isSelected ? AppConstants.errorRed : AppConstants.borderLight,
                ),
                onSelected: (_) => _selectPreset(preset),
              );
            }).toList(),
          ),
          const SizedBox(height: 16),

          // Custom Remarks Input
          TextField(
            controller: _reasonController,
            maxLines: 2,
            maxLength: 250,
            decoration: InputDecoration(
              labelText: 'Cancellation Reason (Required)',
              hintText: 'Enter reason (min 5 characters)...',
              errorText: _reasonController.text.isNotEmpty && !_isValid
                  ? 'Must be at least 5 characters'
                  : null,
            ),
          ),
          const SizedBox(height: 16),

          // Actions
          Row(
            children: [
              Expanded(
                child: OutlinedButton(
                  onPressed: () => Navigator.of(context).pop(),
                  style: OutlinedButton.styleFrom(
                    foregroundColor: AppConstants.textSecondary,
                    side: const BorderSide(color: AppConstants.borderLight),
                  ),
                  child: const Text('Keep Booking'),
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: ElevatedButton(
                  onPressed: _isValid
                      ? () => widget.onConfirmCancel(_reasonController.text.trim())
                      : null,
                  style: ElevatedButton.styleFrom(
                    backgroundColor: AppConstants.errorRed,
                    disabledBackgroundColor: AppConstants.errorRed.withOpacity(0.4),
                  ),
                  child: const Text('Confirm Cancel'),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}
