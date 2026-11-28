import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../../core/constants/app_constants.dart';
import '../../providers/auth_provider.dart';

class MasterProductsScreen extends ConsumerStatefulWidget {
  const MasterProductsScreen({super.key});

  @override
  ConsumerState<MasterProductsScreen> createState() => _MasterProductsScreenState();
}

class _MasterProductsScreenState extends ConsumerState<MasterProductsScreen> {
  bool _isLoading = true;
  List<Map<String, dynamic>> _products = [];

  @override
  void initState() {
    super.initState();
    _loadProducts();
  }

  Future<void> _loadProducts() async {
    setState(() => _isLoading = true);
    try {
      final masterApi = ref.read(masterApiProvider);
      final list = await masterApi.getProducts();
      setState(() {
        _products = list;
        _isLoading = false;
      });
    } catch (e) {
      if (mounted) {
        setState(() => _isLoading = false);
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Failed to load products.')),
        );
      }
    }
  }

  void _showAddProductDialog() {
    final nameCtrl = TextEditingController();
    String unit = 'box';
    final sortCtrl = TextEditingController(text: '${_products.length + 1}');

    showDialog(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setDialogState) => AlertDialog(
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(AppConstants.cardRadius)),
          title: const Text('Add Product to Catalog', style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold)),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              TextField(
                controller: nameCtrl,
                decoration: const InputDecoration(labelText: 'Product Name *', hintText: 'e.g. Basmati Rice 5kg Box'),
              ),
              const SizedBox(height: 12),
              DropdownButtonFormField<String>(
                value: unit,
                decoration: const InputDecoration(labelText: 'Order Unit'),
                items: const [
                  DropdownMenuItem(value: 'box', child: Text('Box')),
                  DropdownMenuItem(value: 'case', child: Text('Case / Carton')),
                  DropdownMenuItem(value: 'tin', child: Text('Tin')),
                  DropdownMenuItem(value: 'bag', child: Text('Bag / Sack')),
                  DropdownMenuItem(value: 'pack', child: Text('Pack / Pouch')),
                  DropdownMenuItem(value: 'kg', child: Text('Kilogram (kg)')),
                  DropdownMenuItem(value: 'pcs', child: Text('Pieces (pcs)')),
                ],
                onChanged: (val) {
                  if (val != null) setDialogState(() => unit = val);
                },
              ),
              const SizedBox(height: 12),
              TextField(
                controller: sortCtrl,
                keyboardType: TextInputType.number,
                decoration: const InputDecoration(labelText: 'Display Order', hintText: '1, 2, 3...'),
              ),
            ],
          ),
          actions: [
            TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('Cancel')),
            ElevatedButton(
              onPressed: () async {
                final name = nameCtrl.text.trim();
                if (name.isEmpty) return;
                final sortOrder = int.tryParse(sortCtrl.text.trim()) ?? 0;
                Navigator.pop(ctx);
                setState(() => _isLoading = true);
                try {
                  await ref.read(masterApiProvider).createProduct(
                    name: name,
                    unit: unit,
                    sortOrder: sortOrder,
                  );
                  await _loadProducts();
                } catch (_) {
                  if (mounted) {
                    setState(() => _isLoading = false);
                    ScaffoldMessenger.of(context).showSnackBar(
                      const SnackBar(content: Text('Could not add product.')),
                    );
                  }
                }
              },
              child: const Text('Add Product'),
            ),
          ],
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Product Catalog'),
        actions: [
          IconButton(icon: const Icon(Icons.refresh_rounded), onPressed: _loadProducts),
        ],
      ),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: _showAddProductDialog,
        icon: const Icon(Icons.add_rounded),
        label: const Text('Add Product'),
      ),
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
                          'Your field executives need items to take orders. Add your first product SKU or import via Web Admin panel.',
                          textAlign: TextAlign.center,
                          style: TextStyle(fontSize: 13, color: context.textSecondary),
                        ),
                        const SizedBox(height: 24),
                        ElevatedButton.icon(
                          onPressed: _showAddProductDialog,
                          icon: const Icon(Icons.add_rounded),
                          label: const Text('Add First Product'),
                        ),
                      ],
                    ),
                  ),
                )
              : ListView.builder(
                  padding: const EdgeInsets.all(16),
                  itemCount: _products.length,
                  itemBuilder: (ctx, i) {
                    final p = _products[i];
                    return Card(
                      margin: const EdgeInsets.only(bottom: 10),
                      child: ListTile(
                        leading: CircleAvatar(
                          backgroundColor: AppConstants.softOrangeTint,
                          child: const Icon(Icons.inventory_2_rounded, color: AppConstants.primaryOrange, size: 20),
                        ),
                        title: Text(
                          p['name'] ?? 'Product',
                          style: TextStyle(fontSize: 15, fontWeight: FontWeight.bold, color: context.textPrimary),
                        ),
                        subtitle: Text(
                          'Unit: ${p['unit'] ?? 'box'} • Order: #${p['sort_order'] ?? i + 1}',
                          style: TextStyle(fontSize: 12, color: context.textSecondary),
                        ),
                      ),
                    );
                  },
                ),
    );
  }
}
