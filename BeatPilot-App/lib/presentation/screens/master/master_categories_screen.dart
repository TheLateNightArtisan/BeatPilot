import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../../core/constants/app_constants.dart';
import '../../providers/auth_provider.dart';

class MasterCategoriesScreen extends ConsumerStatefulWidget {
  const MasterCategoriesScreen({super.key});

  @override
  ConsumerState<MasterCategoriesScreen> createState() => _MasterCategoriesScreenState();
}

class _MasterCategoriesScreenState extends ConsumerState<MasterCategoriesScreen> {
  static const List<String> _paletteHex = [
    '#2B4C7E',
    '#EA580C',
    '#16A34A',
    '#7C3AED',
    '#0284C7',
    '#DC2626',
    '#CA8A04',
    '#0D9488',
  ];

  bool _isLoading = true;
  List<Map<String, dynamic>> _categories = [];
  String _searchQuery = '';

  @override
  void initState() {
    super.initState();
    _loadCategories();
  }

  Color _parseHex(String? hex) {
    final clean = (hex ?? '#2B4C7E').replaceAll('#', '');
    if (clean.length == 6) {
      final val = int.tryParse('FF$clean', radix: 16);
      if (val != null) return Color(val);
    }
    return AppConstants.royalBlue;
  }

  Future<void> _loadCategories() async {
    setState(() => _isLoading = true);
    try {
      final list = await ref.read(masterApiProvider).getCategories();
      if (mounted) {
        setState(() {
          _categories = list;
          _isLoading = false;
        });
      }
    } catch (e) {
      if (mounted) {
        setState(() => _isLoading = false);
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Failed to load categories: $e')),
        );
      }
    }
  }

  void _showCategoryDialog({Map<String, dynamic>? existing}) {
    final isEdit = existing != null;
    final nameCtrl = TextEditingController(text: existing?['name']?.toString() ?? '');
    final codeCtrl = TextEditingController(text: existing?['code']?.toString() ?? '');
    final sortCtrl = TextEditingController(
      text: isEdit ? '${existing['sort_order'] ?? 0}' : '${_categories.length + 1}',
    );
    String selectedColor = existing?['color_hex']?.toString() ?? _paletteHex.first;
    bool isActive = existing?['is_active'] != false;

    showDialog(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setDialogState) => AlertDialog(
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(AppConstants.cardRadius)),
          title: Text(
            isEdit ? 'Edit Category' : 'Add Product Category',
            style: const TextStyle(fontSize: 16, fontWeight: FontWeight.bold),
          ),
          content: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                TextField(
                  controller: nameCtrl,
                  decoration: const InputDecoration(
                    labelText: 'Category Name *',
                    hintText: 'e.g. Detergent Powder',
                  ),
                ),
                const SizedBox(height: 12),
                TextField(
                  controller: codeCtrl,
                  textCapitalization: TextCapitalization.characters,
                  decoration: const InputDecoration(
                    labelText: 'Category Code (Optional)',
                    hintText: 'e.g. DET_POW',
                  ),
                ),
                const SizedBox(height: 12),
                TextField(
                  controller: sortCtrl,
                  keyboardType: TextInputType.number,
                  decoration: const InputDecoration(
                    labelText: 'Display Order',
                    hintText: 'e.g. 1',
                  ),
                ),
                const SizedBox(height: 14),
                Text(
                  'Badge Color',
                  style: TextStyle(fontSize: 12, fontWeight: FontWeight.w600, color: context.textSecondary),
                ),
                const SizedBox(height: 8),
                Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  children: _paletteHex.map((hex) {
                    final color = _parseHex(hex);
                    final isSelected = selectedColor.toUpperCase() == hex.toUpperCase();
                    return GestureDetector(
                      onTap: () => setDialogState(() => selectedColor = hex),
                      child: Container(
                        width: 28,
                        height: 28,
                        decoration: BoxDecoration(
                          color: color,
                          shape: BoxShape.circle,
                          border: isSelected ? Border.all(color: context.textPrimary, width: 2.5) : null,
                        ),
                        child: isSelected ? const Icon(Icons.check, color: Colors.white, size: 16) : null,
                      ),
                    );
                  }).toList(),
                ),
                if (isEdit) ...[
                  const SizedBox(height: 12),
                  SwitchListTile(
                    contentPadding: EdgeInsets.zero,
                    title: const Text('Active', style: TextStyle(fontSize: 14)),
                    value: isActive,
                    onChanged: (v) => setDialogState(() => isActive = v),
                  ),
                ],
              ],
            ),
          ),
          actions: [
            TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('Cancel')),
            ElevatedButton(
              onPressed: () async {
                final name = nameCtrl.text.trim();
                if (name.isEmpty) return;
                final code = codeCtrl.text.trim();
                final sortOrder = int.tryParse(sortCtrl.text.trim()) ?? 0;
                Navigator.pop(ctx);
                try {
                  if (isEdit) {
                    await ref.read(masterApiProvider).updateCategory(
                          id: existing['id'].toString(),
                          name: name,
                          code: code,
                          colorHex: selectedColor,
                          sortOrder: sortOrder,
                          isActive: isActive,
                        );
                  } else {
                    await ref.read(masterApiProvider).createCategory(
                          name: name,
                          code: code.isEmpty ? null : code,
                          colorHex: selectedColor,
                          sortOrder: sortOrder,
                        );
                  }
                  await _loadCategories();
                  if (mounted) {
                    ScaffoldMessenger.of(context).showSnackBar(
                      SnackBar(
                        content: Text(isEdit ? 'Category updated' : 'Category created'),
                        backgroundColor: const Color(0xFF16A34A),
                      ),
                    );
                  }
                } catch (e) {
                  if (mounted) {
                    ScaffoldMessenger.of(context).showSnackBar(
                      SnackBar(content: Text('Error saving category: $e')),
                    );
                  }
                }
              },
              child: Text(isEdit ? 'Save' : 'Create'),
            ),
          ],
        ),
      ),
    );
  }

  Future<void> _deactivateCategory(Map<String, dynamic> cat) async {
    try {
      await ref.read(masterApiProvider).deactivateCategory(cat['id'].toString());
      await _loadCategories();
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('${cat['name']} deactivated')),
        );
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Failed to deactivate: $e')),
        );
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final filtered = _categories.where((c) {
      if (_searchQuery.trim().isEmpty) return true;
      final q = _searchQuery.toLowerCase();
      return (c['name']?.toString().toLowerCase().contains(q) ?? false) ||
          (c['code']?.toString().toLowerCase().contains(q) ?? false);
    }).toList();

    return Scaffold(
      appBar: AppBar(
        title: const Text('Product Categories'),
        actions: [
          IconButton(
            tooltip: 'Refresh',
            icon: const Icon(Icons.refresh_rounded),
            onPressed: _loadCategories,
          ),
        ],
      ),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: () => _showCategoryDialog(),
        backgroundColor: AppConstants.primaryOrange,
        foregroundColor: Colors.white,
        icon: const Icon(Icons.add_rounded),
        label: const Text('Add Category'),
      ),
      body: Column(
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 12, 16, 8),
            child: TextField(
              decoration: const InputDecoration(
                hintText: 'Search categories by name or code...',
                prefixIcon: Icon(Icons.search_rounded),
              ),
              onChanged: (val) => setState(() => _searchQuery = val),
            ),
          ),
          Expanded(
            child: _isLoading
                ? const Center(child: CircularProgressIndicator())
                : filtered.isEmpty
                    ? Center(
                        child: Column(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Icon(Icons.category_outlined, size: 48, color: context.textSecondary),
                            const SizedBox(height: 12),
                            Text(
                              'No categories yet',
                              style: TextStyle(fontSize: 16, fontWeight: FontWeight.w600, color: context.textPrimary),
                            ),
                            const SizedBox(height: 4),
                            Text(
                              'Add categories before bulk-uploading SKU CSVs with a Category column.',
                              style: TextStyle(fontSize: 12, color: context.textSecondary),
                              textAlign: TextAlign.center,
                            ),
                          ],
                        ),
                      )
                    : RefreshIndicator(
                        onRefresh: _loadCategories,
                        child: ListView.separated(
                          padding: const EdgeInsets.fromLTRB(16, 8, 16, 96),
                          itemCount: filtered.length,
                          separatorBuilder: (_, __) => const SizedBox(height: 8),
                          itemBuilder: (ctx, idx) {
                            final cat = filtered[idx];
                            final color = _parseHex(cat['color_hex']?.toString());
                            final isActive = cat['is_active'] != false;
                            final code = cat['code']?.toString() ?? '';
                            final count = (cat['products_count'] as num?)?.toInt() ?? 0;

                            return Card(
                              child: ListTile(
                                leading: Container(
                                  width: 36,
                                  height: 36,
                                  decoration: BoxDecoration(
                                    color: color.withOpacity(0.15),
                                    borderRadius: BorderRadius.circular(10),
                                    border: Border.all(color: color.withOpacity(0.4)),
                                  ),
                                  child: Icon(Icons.label_rounded, color: color, size: 20),
                                ),
                                title: Text(
                                  cat['name']?.toString() ?? '',
                                  style: TextStyle(
                                    fontWeight: FontWeight.w600,
                                    color: isActive ? context.textPrimary : context.textSecondary,
                                  ),
                                ),
                                subtitle: Text(
                                  '${code.isNotEmpty ? '$code • ' : ''}$count product(s)${isActive ? '' : ' • Inactive'}',
                                  style: TextStyle(fontSize: 12, color: context.textSecondary),
                                ),
                                trailing: Row(
                                  mainAxisSize: MainAxisSize.min,
                                  children: [
                                    IconButton(
                                      tooltip: 'Edit',
                                      icon: const Icon(Icons.edit_outlined, size: 20),
                                      onPressed: () => _showCategoryDialog(existing: cat),
                                    ),
                                    if (isActive)
                                      IconButton(
                                        tooltip: 'Deactivate',
                                        icon: const Icon(Icons.block_rounded, size: 20, color: AppConstants.primaryOrange),
                                        onPressed: () => _deactivateCategory(cat),
                                      ),
                                  ],
                                ),
                              ),
                            );
                          },
                        ),
                      ),
          ),
        ],
      ),
    );
  }
}
