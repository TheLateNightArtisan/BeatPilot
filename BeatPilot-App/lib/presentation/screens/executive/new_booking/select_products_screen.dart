import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import '../../../../core/constants/app_constants.dart';
import '../../../../domain/models/booking_draft.dart';
import '../../../providers/auth_provider.dart';

class SelectProductsScreen extends ConsumerStatefulWidget {
  final Map<String, dynamic> party;
  final Map<String, dynamic> beat;
  final Map<String, dynamic> area;
  final List<Map<String, dynamic>>? initialProducts;

  const SelectProductsScreen({
    super.key,
    required this.party,
    required this.beat,
    required this.area,
    this.initialProducts,
  });

  @override
  ConsumerState<SelectProductsScreen> createState() => _SelectProductsScreenState();
}

class _SelectProductsScreenState extends ConsumerState<SelectProductsScreen> {
  bool _isLoading = false;
  List<Map<String, dynamic>> _products = [];
  final Map<String, int> _quantities = {};
  String _searchQuery = '';
  final _searchController = TextEditingController();

  @override
  void initState() {
    super.initState();
    if (widget.initialProducts != null && widget.initialProducts!.isNotEmpty) {
      _products = widget.initialProducts!;
    } else {
      _loadProducts();
    }
  }

  Future<void> _loadProducts() async {
    setState(() => _isLoading = true);
    try {
      final list = await ref.read(masterApiProvider).getProducts();
      setState(() {
        _products = list;
        _isLoading = false;
      });
    } catch (_) {
      if (mounted) setState(() => _isLoading = false);
    }
  }

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  int get _totalItems => _quantities.values.where((q) => q > 0).length;
  int get _totalQuantity => _quantities.values.fold(0, (sum, q) => sum + q);

  @override
  Widget build(BuildContext context) {
    final partyName = widget.party['name'] as String? ?? 'Retailer Shop';
    final beatName = widget.beat['name'] as String? ?? '';
    final areaName = widget.area['name'] as String? ?? '';

    final filteredProducts = _products.where((p) {
      if (_searchQuery.isEmpty) return true;
      final name = (p['name'] as String?)?.toLowerCase() ?? '';
      return name.contains(_searchQuery.toLowerCase());
    }).toList();

    final authRole = ref.watch(authNotifierProvider).role ?? 'executive';
    final isManagerOrAdmin = ['super_admin', 'admin', 'manager'].contains(authRole);

    return Scaffold(
      backgroundColor: context.surfaceBg,
      appBar: AppBar(
        title: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(partyName, style: const TextStyle(fontSize: 16, fontWeight: FontWeight.bold)),
            if (beatName.isNotEmpty || areaName.isNotEmpty)
              Text(
                '$beatName • $areaName',
                style: const TextStyle(fontSize: 11, color: Colors.white70),
              ),
          ],
        ),
      ),
      bottomNavigationBar: _totalQuantity > 0
          ? Container(
              padding: const EdgeInsets.all(16),
              decoration: BoxDecoration(
                color: context.cardBg,
                boxShadow: [
                  BoxShadow(color: Colors.black.withOpacity(0.06), blurRadius: 10, offset: const Offset(0, -4)),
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
                            '$_totalQuantity units',
                            style: const TextStyle(fontSize: 16, fontWeight: FontWeight.bold, color: AppConstants.royalBlue),
                          ),
                          Text('$_totalItems products selected', style: TextStyle(fontSize: 12, color: context.textSecondary)),
                        ],
                      ),
                    ),
                    ElevatedButton(
                      onPressed: () {
                        final itemsMap = <String, BookingItemDraft>{};
                        for (final p in _products) {
                          final pId = p['id'] as String;
                          final qty = _quantities[pId] ?? 0;
                          if (qty > 0) {
                            itemsMap[pId] = BookingItemDraft(
                              productId: pId,
                              productName: p['name'] as String? ?? 'Product',
                              unit: p['unit'] as String?,
                              quantity: qty,
                            );
                          }
                        }

                        final draft = BookingDraft(
                          partyId: widget.party['id'] as String? ?? '',
                          partyName: partyName,
                          beatId: widget.beat['id'] as String? ?? '',
                          beatName: beatName,
                          areaId: widget.area['id'] as String? ?? '',
                          areaName: areaName,
                          items: itemsMap,
                        );

                        context.push('/executive/new/review', extra: draft);
                      },
                      child: const Text('Review Order'),
                    ),
                  ],
                ),
              ),
            )
          : null,
      body: _isLoading
          ? const Center(child: CircularProgressIndicator())
          : _products.isEmpty
              ? Center(
                  child: Padding(
                    padding: const EdgeInsets.all(24),
                    child: Column(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        const Icon(Icons.inventory_2_outlined, size: 64, color: AppConstants.primaryOrange),
                        const SizedBox(height: 16),
                        Text(
                          'No Products in Catalog',
                          style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold, color: context.textPrimary),
                        ),
                        const SizedBox(height: 8),
                        Text(
                          isManagerOrAdmin
                              ? 'Your catalog is empty. Add products so booking staff can take orders.'
                              : 'No products are registered. Ask your manager to setup products or sync.',
                          textAlign: TextAlign.center,
                          style: TextStyle(fontSize: 13, color: context.textSecondary),
                        ),
                        const SizedBox(height: 24),
                        if (isManagerOrAdmin) ...[
                          ElevatedButton.icon(
                            onPressed: () async {
                              await context.push('/master/products');
                              _loadProducts();
                            },
                            icon: const Icon(Icons.add_rounded),
                            label: const Text('Add Products'),
                          ),
                        ] else ...[
                          ElevatedButton.icon(
                            onPressed: _loadProducts,
                            icon: const Icon(Icons.sync_rounded),
                            label: const Text('Sync Products'),
                          ),
                        ],
                      ],
                    ),
                  ),
                )
              : Column(
                  children: [
                    Container(
                      color: context.cardBg,
                      padding: const EdgeInsets.all(14),
                      child: TextField(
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
                        ),
                        onChanged: (val) => setState(() => _searchQuery = val.trim()),
                      ),
                    ),
                    const Divider(height: 1),
                    Expanded(
                      child: ListView.builder(
                        padding: const EdgeInsets.all(16),
                        itemCount: filteredProducts.length,
                        itemBuilder: (ctx, i) {
                          final p = filteredProducts[i];
                          final pId = p['id'] as String;
                          final qty = _quantities[pId] ?? 0;

                          return Card(
                            color: context.cardBg,
                            margin: const EdgeInsets.only(bottom: 12),
                            child: Padding(
                              padding: const EdgeInsets.all(14),
                              child: Row(
                                children: [
                                  CircleAvatar(
                                    backgroundColor: context.isDark ? AppConstants.surfaceDark : AppConstants.softOrangeTint,
                                    child: const Icon(Icons.inventory_2_rounded, color: AppConstants.primaryOrange, size: 20),
                                  ),
                                  const SizedBox(width: 12),
                                  Expanded(
                                    child: Column(
                                      crossAxisAlignment: CrossAxisAlignment.start,
                                      children: [
                                        Text(
                                          p['name'] as String? ?? 'Product',
                                          style: TextStyle(fontWeight: FontWeight.bold, fontSize: 14, color: context.textPrimary),
                                        ),
                                        const SizedBox(height: 2),
                                        Text(
                                          'Unit: ${p['unit'] ?? 'box'}',
                                          style: TextStyle(fontSize: 12, color: context.textSecondary),
                                        ),
                                      ],
                                    ),
                                  ),
                                  Row(
                                    mainAxisSize: MainAxisSize.min,
                                    children: [
                                      if (qty > 0) ...[
                                        IconButton(
                                          icon: const Icon(Icons.remove_circle_outline_rounded, color: AppConstants.royalBlue),
                                          onPressed: () {
                                            setState(() {
                                              if (qty == 1) {
                                                _quantities.remove(pId);
                                              } else {
                                                _quantities[pId] = qty - 1;
                                              }
                                            });
                                          },
                                        ),
                                        Text(
                                          '$qty',
                                          style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold, color: context.textPrimary),
                                        ),
                                      ],
                                      IconButton(
                                        icon: const Icon(Icons.add_circle_rounded, color: AppConstants.royalBlue),
                                        onPressed: () {
                                          setState(() {
                                            _quantities[pId] = qty + 1;
                                          });
                                        },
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
                  ],
                ),
    );
  }
}
