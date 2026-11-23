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
      elevation: hasQuantity ? 1.5 : 0,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(AppConstants.cardRadius),
        side: BorderSide(
          color: hasQuantity ? AppConstants.primaryTeal.withOpacity(0.5) : AppConstants.borderLight,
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
                color: hasQuantity ? AppConstants.primaryTeal : const Color(0xFFF1F5F9),
                borderRadius: BorderRadius.circular(10),
              ),
              alignment: Alignment.center,
              child: Icon(
                Icons.inventory_2_rounded,
                size: 22,
                color: hasQuantity ? Colors.white : AppConstants.textSecondary,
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
                      color: AppConstants.textPrimary,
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
                          color: const Color(0xFFF1F5F9),
                          borderRadius: BorderRadius.circular(4),
                        ),
                        child: Text(
                          unit.toUpperCase(),
                          style: const TextStyle(
                            fontSize: 11,
                            fontWeight: FontWeight.w600,
                            color: AppConstants.textSecondary,
                          ),
                        ),
                      ),
                      if (hasBookings) ...[
                        const SizedBox(width: 6),
                        Container(
                          padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                          decoration: BoxDecoration(
                            color: const Color(0xFFFEF3C7),
                            borderRadius: BorderRadius.circular(4),
                          ),
                          child: const Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Icon(Icons.lock_rounded, size: 10, color: Color(0xFFB45309)),
                              SizedBox(width: 2),
                              Text(
                                'Locked',
                                style: TextStyle(fontSize: 10, fontWeight: FontWeight.bold, color: Color(0xFFB45309)),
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
