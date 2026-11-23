import 'package:flutter/material.dart';
import '../../../../core/constants/app_constants.dart';
import '../../../widgets/product_card.dart';

class SelectProductsScreen extends StatefulWidget {
  final String partyName;
  final String beatName;
  final String areaName;
  final List<Map<String, dynamic>> products;
  final Map<String, int> initialQuantities;
  final Function(String productId, int quantity) onQuantityChanged;
  final VoidCallback onReviewPressed;

  const SelectProductsScreen({
    super.key,
    required this.partyName,
    this.beatName = '',
    this.areaName = '',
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
  String _selectedFilter = 'all'; // all, ordered, or unit filter
  final _searchController = TextEditingController();

  @override
  void initState() {
    super.initState();
    _quantities = Map.from(widget.initialQuantities);
  }

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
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
    // Unique units for quick filter
    final uniqueUnits = widget.products
        .map((p) => p['unit'] as String? ?? 'unit')
        .toSet()
        .toList();

    // Filter products
    final filtered = widget.products.where((p) {
      final pid = p['id'] as String;
      final name = p['name'] as String? ?? '';
      final unit = p['unit'] as String? ?? '';

      // Text query match
      final matchesSearch = _searchQuery.isEmpty ||
          name.toLowerCase().contains(_searchQuery.toLowerCase());

      // Category / filter match
      bool matchesFilter = true;
      if (_selectedFilter == 'ordered') {
        matchesFilter = (_quantities[pid] ?? 0) > 0;
      } else if (_selectedFilter != 'all') {
        matchesFilter = unit.toLowerCase() == _selectedFilter.toLowerCase();
      }

      return matchesSearch && matchesFilter;
    }).toList();

    return Scaffold(
      appBar: AppBar(
        title: const Text('New Booking - Step 2 of 3'),
      ),
      body: Column(
        children: [
          // 3-Step Progress Stepper Header
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
            decoration: const BoxDecoration(
              color: Colors.white,
              border: Border(bottom: BorderSide(color: AppConstants.borderLight)),
            ),
            child: Row(
              children: [
                _buildStepItem('1. Retailer', isActive: false, isDone: true),
                const SizedBox(width: 8),
                const Icon(Icons.arrow_forward_ios_rounded, size: 12, color: AppConstants.primaryTeal),
                const SizedBox(width: 8),
                _buildStepItem('2. Products', isActive: true, isDone: false),
                const SizedBox(width: 8),
                const Icon(Icons.arrow_forward_ios_rounded, size: 12, color: AppConstants.textTertiary),
                const SizedBox(width: 8),
                _buildStepItem('3. Review', isActive: false, isDone: false),
              ],
            ),
          ),

          // Target Retailer Context Banner
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
            color: const Color(0xFFCCFBF1),
            child: Row(
              children: [
                const Icon(Icons.store_rounded, size: 20, color: AppConstants.primaryTealDark),
                const SizedBox(width: 10),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        widget.partyName,
                        style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 14, color: AppConstants.primaryTealDark),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                      ),
                      if (widget.beatName.isNotEmpty || widget.areaName.isNotEmpty) ...[
                        Text(
                          '${widget.beatName} • ${widget.areaName}',
                          style: const TextStyle(fontSize: 11, color: AppConstants.primaryTeal),
                        ),
                      ],
                    ],
                  ),
                ),
                if (_totalQuantity > 0)
                  Container(
                    padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                    decoration: BoxDecoration(
                      color: AppConstants.primaryTeal,
                      borderRadius: BorderRadius.circular(AppConstants.chipRadius),
                    ),
                    child: Text(
                      '$_totalQuantity units',
                      style: const TextStyle(color: Colors.white, fontSize: 11, fontWeight: FontWeight.bold),
                    ),
                  ),
              ],
            ),
          ),

          // Search and Category Filter Bar
          Container(
            padding: const EdgeInsets.fromLTRB(16, 12, 16, 8),
            color: Colors.white,
            child: Column(
              children: [
                TextField(
                  controller: _searchController,
                  decoration: InputDecoration(
                    hintText: 'Search products by name...',
                    prefixIcon: const Icon(Icons.search_rounded),
                    suffixIcon: _searchQuery.isNotEmpty
                        ? IconButton(
                            icon: const Icon(Icons.clear_rounded, size: 18),
                            onPressed: () {
                              _searchController.clear();
                              setState(() => _searchQuery = '');
                            },
                          )
                        : null,
                    contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
                  ),
                  onChanged: (val) => setState(() => _searchQuery = val.trim()),
                ),
                const SizedBox(height: 10),

                // Horizontal Category Filter Pills
                SingleChildScrollView(
                  scrollDirection: Axis.horizontal,
                  child: Row(
                    children: [
                      ChoiceChip(
                        label: const Text('All Products'),
                        selected: _selectedFilter == 'all',
                        selectedColor: AppConstants.primaryTeal.withOpacity(0.12),
                        labelStyle: TextStyle(
                          fontSize: 12,
                          fontWeight: FontWeight.w600,
                          color: _selectedFilter == 'all' ? AppConstants.primaryTeal : AppConstants.textPrimary,
                        ),
                        onSelected: (_) => setState(() => _selectedFilter = 'all'),
                      ),
                      const SizedBox(width: 8),
                      ChoiceChip(
                        label: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            const Text('Selected Items'),
                            if (_totalItems > 0) ...[
                              const SizedBox(width: 4),
                              Container(
                                padding: const EdgeInsets.all(4),
                                decoration: const BoxDecoration(
                                  color: AppConstants.primaryTeal,
                                  shape: BoxShape.circle,
                                ),
                                child: Text(
                                  '$_totalItems',
                                  style: const TextStyle(fontSize: 10, color: Colors.white, fontWeight: FontWeight.bold),
                                ),
                              ),
                            ],
                          ],
                        ),
                        selected: _selectedFilter == 'ordered',
                        selectedColor: AppConstants.primaryTeal.withOpacity(0.12),
                        labelStyle: TextStyle(
                          fontSize: 12,
                          fontWeight: FontWeight.w600,
                          color: _selectedFilter == 'ordered' ? AppConstants.primaryTeal : AppConstants.textPrimary,
                        ),
                        onSelected: (_) => setState(() => _selectedFilter = 'ordered'),
                      ),
                      ...uniqueUnits.map((unit) {
                        final isSelected = _selectedFilter == unit;
                        return Padding(
                          padding: const EdgeInsets.only(left: 8),
                          child: ChoiceChip(
                            label: Text(unit.toUpperCase()),
                            selected: isSelected,
                            selectedColor: AppConstants.primaryTeal.withOpacity(0.12),
                            labelStyle: TextStyle(
                              fontSize: 12,
                              fontWeight: FontWeight.w600,
                              color: isSelected ? AppConstants.primaryTeal : AppConstants.textPrimary,
                            ),
                            onSelected: (_) => setState(() => _selectedFilter = unit),
                          ),
                        );
                      }),
                    ],
                  ),
                ),
              ],
            ),
          ),
          const Divider(height: 1),

          // Product List
          Expanded(
            child: filtered.isEmpty
                ? Center(
                    child: Padding(
                      padding: const EdgeInsets.all(32),
                      child: Column(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          Icon(Icons.inventory_2_outlined, size: 48, color: AppConstants.textTertiary),
                          const SizedBox(height: 12),
                          const Text(
                            'No products found',
                            style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold, color: AppConstants.textPrimary),
                          ),
                          const SizedBox(height: 4),
                          Text(
                            _selectedFilter == 'ordered'
                                ? 'No products have been added to this order yet'
                                : 'No items match your search filter',
                            textAlign: TextAlign.center,
                            style: const TextStyle(fontSize: 13, color: AppConstants.textSecondary),
                          ),
                        ],
                      ),
                    ),
                  )
                : ListView.separated(
                    padding: const EdgeInsets.all(12),
                    itemCount: filtered.length,
                    separatorBuilder: (_, __) => const SizedBox(height: 8),
                    itemBuilder: (context, index) {
                      final product = filtered[index];
                      final pid = product['id'] as String;
                      final currentQty = _quantities[pid] ?? 0;

                      return ProductCard(
                        product: product,
                        quantity: currentQty,
                        onQuantityChanged: (newQty) => _updateQuantity(pid, newQty),
                      );
                    },
                  ),
          ),

          // Sticky Bottom Checkout Dock
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
            decoration: BoxDecoration(
              color: Colors.white,
              boxShadow: [
                BoxShadow(
                  color: Colors.black.withOpacity(0.08),
                  blurRadius: 8,
                  offset: const Offset(0, -3),
                ),
              ],
            ),
            child: SafeArea(
              child: Row(
                children: [
                  Expanded(
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          '$_totalItems Items • $_totalQuantity Units',
                          style: const TextStyle(
                            fontSize: 15,
                            fontWeight: FontWeight.bold,
                            color: AppConstants.textPrimary,
                          ),
                        ),
                        Text(
                          _totalQuantity > 0 ? 'Ready for review' : 'Add at least 1 unit to proceed',
                          style: TextStyle(
                            fontSize: 12,
                            color: _totalQuantity > 0 ? AppConstants.successGreen : AppConstants.textSecondary,
                            fontWeight: _totalQuantity > 0 ? FontWeight.w600 : FontWeight.normal,
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(width: 16),
                  ElevatedButton(
                    onPressed: _totalQuantity > 0 ? widget.onReviewPressed : null,
                    style: ElevatedButton.styleFrom(
                      backgroundColor: AppConstants.primaryTeal,
                      disabledBackgroundColor: AppConstants.textTertiary.withOpacity(0.3),
                      padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 14),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(AppConstants.buttonRadius),
                      ),
                    ),
                    child: const Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Text(
                          'Review Order',
                          style: TextStyle(fontSize: 15, fontWeight: FontWeight.bold, color: Colors.white),
                        ),
                        SizedBox(width: 6),
                        Icon(Icons.arrow_forward_rounded, size: 18, color: Colors.white),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildStepItem(String title, {required bool isActive, required bool isDone}) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
      decoration: BoxDecoration(
        color: isActive ? AppConstants.primaryTeal : (isDone ? const Color(0xFFCCFBF1) : AppConstants.surfaceLight),
        borderRadius: BorderRadius.circular(AppConstants.chipRadius),
      ),
      child: Text(
        title,
        style: TextStyle(
          fontSize: 12,
          fontWeight: FontWeight.bold,
          color: isActive ? Colors.white : (isDone ? AppConstants.primaryTealDark : AppConstants.textSecondary),
        ),
      ),
    );
  }
}
