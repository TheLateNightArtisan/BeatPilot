import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import '../../core/constants/app_constants.dart';

class QuantityStepper extends StatelessWidget {
  final int quantity;
  final ValueChanged<int> onChanged;
  final int min;
  final int max;
  final String? productName;
  final String? unit;

  const QuantityStepper({
    super.key,
    required this.quantity,
    required this.onChanged,
    this.min = 0,
    this.max = 9999,
    this.productName,
    this.unit,
  });

  void _decrement() {
    if (quantity > min) {
      HapticFeedback.lightImpact();
      onChanged(quantity - 1);
    }
  }

  void _increment() {
    if (quantity < max) {
      HapticFeedback.lightImpact();
      onChanged(quantity + 1);
    }
  }

  void _showDirectInputDialog(BuildContext context) {
    final controller = TextEditingController(text: quantity > 0 ? quantity.toString() : '');
    showDialog(
      context: context,
      builder: (dialogContext) {
        return AlertDialog(
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(AppConstants.cardRadius),
          ),
          title: Text(
            productName ?? 'Set Quantity',
            style: const TextStyle(fontSize: 18, fontWeight: FontWeight.bold),
          ),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              if (unit != null)
                Text(
                  'Packaging: $unit',
                  style: const TextStyle(fontSize: 13, color: AppConstants.textSecondary),
                ),
              const SizedBox(height: 12),
              TextField(
                controller: controller,
                autofocus: true,
                keyboardType: TextInputType.number,
                inputFormatters: [FilteringTextInputFormatter.digitsOnly],
                textAlign: TextAlign.center,
                style: const TextStyle(fontSize: 24, fontWeight: FontWeight.bold, color: AppConstants.primaryTeal),
                decoration: InputDecoration(
                  hintText: '0',
                  suffixText: unit,
                  contentPadding: const EdgeInsets.symmetric(vertical: 16),
                ),
              ),
            ],
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.of(dialogContext).pop(),
              child: const Text('Cancel'),
            ),
            ElevatedButton(
              onPressed: () {
                final val = int.tryParse(controller.text.trim()) ?? 0;
                final clamped = val.clamp(min, max);
                HapticFeedback.mediumImpact();
                onChanged(clamped);
                Navigator.of(dialogContext).pop();
              },
              style: ElevatedButton.styleFrom(
                minimumSize: const Size(100, 44),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(AppConstants.buttonRadius),
                ),
              ),
              child: const Text('Confirm'),
            ),
          ],
        );
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    final hasQuantity = quantity > 0;

    return Container(
      decoration: BoxDecoration(
        color: hasQuantity ? AppConstants.primaryTeal.withOpacity(0.06) : AppConstants.surfaceLight,
        borderRadius: BorderRadius.circular(10),
        border: Border.all(
          color: hasQuantity ? AppConstants.primaryTeal : AppConstants.borderLight,
          width: hasQuantity ? 1.5 : 1,
        ),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          // Decrement Button (48x48 min touch target)
          Material(
            color: Colors.transparent,
            child: InkWell(
              onTap: quantity > min ? _decrement : null,
              borderRadius: const BorderRadius.horizontal(left: Radius.circular(9)),
              child: SizedBox(
                width: AppConstants.minTouchTarget,
                height: AppConstants.minTouchTarget,
                child: Icon(
                  Icons.remove_rounded,
                  size: 20,
                  color: quantity > min ? AppConstants.primaryTeal : AppConstants.textTertiary,
                ),
              ),
            ),
          ),

          // Quantity Value Display (Tap-to-type)
          InkWell(
            onTap: () => _showDirectInputDialog(context),
            borderRadius: BorderRadius.circular(4),
            child: Container(
              constraints: const BoxConstraints(minWidth: 44),
              height: AppConstants.minTouchTarget,
              alignment: Alignment.center,
              padding: const EdgeInsets.symmetric(horizontal: 4),
              child: Text(
                '$quantity',
                style: TextStyle(
                  fontSize: 18,
                  fontWeight: FontWeight.bold,
                  color: hasQuantity ? AppConstants.primaryTealDark : AppConstants.textSecondary,
                ),
              ),
            ),
          ),

          // Increment Button (48x48 min touch target)
          Material(
            color: Colors.transparent,
            child: InkWell(
              onTap: quantity < max ? _increment : null,
              borderRadius: const BorderRadius.horizontal(right: Radius.circular(9)),
              child: SizedBox(
                width: AppConstants.minTouchTarget,
                height: AppConstants.minTouchTarget,
                child: Icon(
                  Icons.add_rounded,
                  size: 20,
                  color: quantity < max ? AppConstants.primaryTeal : AppConstants.textTertiary,
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}
