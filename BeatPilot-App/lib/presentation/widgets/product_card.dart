import 'package:flutter/material.dart';
import '../../core/constants/app_constants.dart';
import 'quantity_stepper.dart';

class ProductCard extends StatelessWidget {
  final Map<String, dynamic> product;
  final int quantity;
  final ValueChanged<int> onQuantityChanged;

  const ProductCard({
    super.key,
    required this.product,
    required this.quantity,
    required this.onQuantityChanged,
  });

  @override
  Widget build(BuildContext context) {
    final name = product['name'] as String? ?? 'Product';
    final unit = product['unit'] as String? ?? 'unit';
    final hasBookings = (product['has_bookings'] == 1 || product['has_bookings'] == true);
    final hasQuantity = quantity > 0;

    return Card(
      color: context.cardBg,
      elevation: hasQuantity ? 1.5 : 0,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(AppConstants.cardRadius),
        side: BorderSide(
          color: hasQuantity ? context.brandPrimary : context.cardBorder,
          width: hasQuantity ? 1.5 : 1,
        ),
      ),
      child: Padding(
        padding: const EdgeInsets.all(12),
        child: Row(
          children: [
            // Left Category / Pack Badge
            Container(
              width: 44,
              height: 44,
              decoration: BoxDecoration(
                color: hasQuantity ? context.brandPrimary : context.softBlue,
                borderRadius: BorderRadius.circular(10),
              ),
              alignment: Alignment.center,
              child: Icon(
                Icons.inventory_2_rounded,
                size: 22,
                color: hasQuantity ? Colors.white : context.softBlueText,
              ),
            ),
            const SizedBox(width: 12),

            // Product Information
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    name,
                    style: TextStyle(
                      fontSize: 15,
                      fontWeight: hasQuantity ? FontWeight.bold : FontWeight.w600,
                      color: context.textPrimary,
                    ),
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                  ),
                  const SizedBox(height: 4),
                  Row(
                    children: [
                      Container(
                        padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                        decoration: BoxDecoration(
                          color: context.softBlue,
                          borderRadius: BorderRadius.circular(4),
                          border: Border.all(color: context.softBlueBorder),
                        ),
                        child: Text(
                          unit.toUpperCase(),
                          style: TextStyle(
                            fontSize: 11,
                            fontWeight: FontWeight.w600,
                            color: context.softBlueText,
                          ),
                        ),
                      ),
                      if (hasBookings) ...[
                        const SizedBox(width: 6),
                        Container(
                          padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                          decoration: BoxDecoration(
                            color: context.isDark ? const Color(0xFF451A03) : const Color(0xFFFEF3C7),
                            borderRadius: BorderRadius.circular(4),
                            border: Border.all(color: context.isDark ? const Color(0xFF78350F) : const Color(0xFFFDE68A)),
                          ),
                          child: Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Icon(Icons.lock_rounded, size: 10, color: context.isDark ? const Color(0xFFFBBF24) : const Color(0xFFB45309)),
                              const SizedBox(width: 2),
                              Text(
                                'Locked',
                                style: TextStyle(
                                  fontSize: 10,
                                  fontWeight: FontWeight.bold,
                                  color: context.isDark ? const Color(0xFFFBBF24) : const Color(0xFFB45309),
                                ),
                              ),
                            ],
                          ),
                        ),
                      ],
                    ],
                  ),
                ],
              ),
            ),
            const SizedBox(width: 8),

            // High-Contrast Tactile Quantity Stepper
            QuantityStepper(
              quantity: quantity,
              onChanged: onQuantityChanged,
              productName: name,
              unit: unit,
            ),
          ],
        ),
      ),
    );
  }
}
