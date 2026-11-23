import 'package:flutter/material.dart';
import '../../../../core/constants/app_constants.dart';

class SelectProductsScreen extends StatefulWidget {
  final String partyName;
  final List<Map<String, dynamic>> products;
  final Map<String, int> initialQuantities;
  final Function(String productId, int quantity) onQuantityChanged;
  final VoidCallback onReviewPressed;

  const SelectProductsScreen({
    super.key,
    required this.partyName,
    required this.products,
    required this.initialQuantities,
    required this.onQuantityChanged,
    required this.onReviewPressed,
  });

  @override
  State<SelectProductsScreen> createState() => _SelectProductsScreenState();
}

class _SelectProductsScreenState extends State<SelectProductsScreen> {
  late Map<String, int> _quantities;
  String _searchQuery = '';

  @override
  void initState() {
    super.initState();
    _quantities = Map.from(widget.initialQuantities);
  }

  int get _totalItems => _quantities.values.where((q) => q > 0).length;
  int get _totalQuantity => _quantities.values.fold(0, (sum, q) => sum + q);

  void _updateQuantity(String productId, int newQty) {
    if (newQty < 0) return;
    setState(() {
      if (newQty == 0) {
        _quantities.remove(productId);
      } else {
        _quantities[productId] = newQty;
      }
    });
    widget.onQuantityChanged(productId, newQty);
  }

  @override
  Widget build(BuildContext context) {
    final filtered = widget.products.where((p) {
      if (_searchQuery.isEmpty) return true;
      return (p['name'] as String).toLowerCase().contains(_searchQuery.toLowerCase());
    }).toList();

    return Scaffold(
      appBar: AppBar(
        title: const Text('Select Products - Step 2 of 3'),
      ),
      body: Column(
        children: [
          // Target Party Banner
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
            color: AppConstants.primaryTeal.withOpacity(0.08),
            child: Row(
              children: [
                const Icon(Icons.store_rounded, size: 18, color: AppConstants.primaryTeal),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    'Booking for: ${widget.partyName}',
                    style: const TextStyle(fontWeight: FontWeight.w600, color: AppConstants.primaryTeal),
                  ),
                ),
              ],
            ),
          ),

          // Search Field
          Padding(
            padding: const EdgeInsets.all(12),
            child: TextField(
              decoration: const InputDecoration(
                hintText: 'Search products by name...',
                prefixIcon: Icon(Icons.search),
              ),
              onChanged: (val) => setState(() => _searchQuery = val.trim()),
            ),
          ),

          // Product List with Quantity Steppers
          Expanded(
            child: ListView.separated(
              padding: const EdgeInsets.symmetric(horizontal: 12),
              itemCount: filtered.length,
              separatorBuilder: (_, __) => const SizedBox(height: 8),
              itemBuilder: (context, index) {
                final product = filtered[index];
                final pid = product['id'] as String;
                final name = product['name'] as String;
                final unit = product['unit'] as String? ?? 'pcs';
                final qty = _quantities[pid] ?? 0;

                return Card(
                  child: Padding(
                    padding: const EdgeInsets.all(12),
                    child: Row(
                      children: [
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                name,
                                style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 15),
                              ),
                              const SizedBox(height: 4),
                              Text(
                                'Unit: $unit',
                                style: const TextStyle(color: AppConstants.textSecondary, fontSize: 12),
                              ),
                            ],
                          ),
                        ),

                        // Quantity Stepper
                        Row(
                          children: [
                            IconButton(
                              onPressed: qty > 0 ? () => _updateQuantity(pid, qty - 1) : null,
                              icon: const Icon(Icons.remove_circle_outline),
                              color: AppConstants.errorRed,
                            ),
                            Container(
                              constraints: const BoxConstraints(minWidth: 36),
                              alignment: Alignment.center,
                              child: Text(
                                '$qty',
                                style: const TextStyle(
                                  fontSize: 16,
                                  fontWeight: FontWeight.bold,
                                  color: AppConstants.textPrimary,
                                ),
                              ),
                            ),
                            IconButton(
                              onPressed: () => _updateQuantity(pid, qty + 1),
                              icon: const Icon(Icons.add_circle_outline),
                              color: AppConstants.primaryTeal,
                            ),
                          ],
                        ),
                      ],
                    ),
                  ),
                );
              },
            ),
          ),

          // Sticky Bottom Review Bar
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
            decoration: const BoxDecoration(
              color: Colors.white,
              boxShadow: [
                BoxShadow(
                  color: Colors.black12,
                  blurRadius: 8,
                  offset: Offset(0, -2),
                ),
              ],
            ),
            child: SafeArea(
              top: false,
              child: Row(
                children: [
                  Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Text(
                        '$_totalQuantity units',
                        style: const TextStyle(fontSize: 18, fontWeight: FontWeight.bold, color: AppConstants.primaryTeal),
                      ),
                      Text(
                        '$_totalItems products selected',
                        style: const TextStyle(fontSize: 12, color: AppConstants.textSecondary),
                      ),
                    ],
                  ),
                  const Spacer(),
                  ElevatedButton(
                    onPressed: _totalQuantity > 0 ? widget.onReviewPressed : null,
                    style: ElevatedButton.styleFrom(
                      padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 12),
                      minimumSize: const Size(140, 44),
                    ),
                    child: const Text('Review Order'),
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}
