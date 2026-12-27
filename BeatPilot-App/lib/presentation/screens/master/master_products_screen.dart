import 'dart:convert';
import 'dart:io';
import 'package:file_picker/file_picker.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../../core/constants/app_constants.dart';
import '../../../core/utils/csv_parser.dart';
import '../../../data/remote/master_api.dart';
import '../../providers/auth_provider.dart';
import '../../widgets/bulk_csv_upload_sheet.dart';

class MasterProductsScreen extends ConsumerStatefulWidget {
  const MasterProductsScreen({super.key});

  @override
  ConsumerState<MasterProductsScreen> createState() => _MasterProductsScreenState();
}

class _MasterProductsScreenState extends ConsumerState<MasterProductsScreen> {
  bool _isLoading = true;
  List<Map<String, dynamic>> _products = [];
  List<Map<String, dynamic>> _categories = [];

  @override
  void initState() {
    super.initState();
    _loadProducts();
  }

  Future<void> _loadProducts() async {
    setState(() => _isLoading = true);
    try {
      final masterApi = ref.read(masterApiProvider);
      final results = await Future.wait([
        masterApi.getProducts(),
        masterApi.getCategories().catchError((_) => <Map<String, dynamic>>[]),
      ]);
      if (mounted) {
        setState(() {
          _products = results[0];
          _categories = results[1];
          _isLoading = false;
        });
      }
    } catch (e) {
      if (mounted) {
        setState(() => _isLoading = false);
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Failed to load products.')),
        );
      }
    }
  }

  void _showBulkUploadDialog() {
    final csvTextCtrl = TextEditingController();
    String? pickedFileName;
    List<Map<String, dynamic>> parsedRows = [];
    bool isProcessing = false;

    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      ),
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setSheetState) {
          void updatePreview(String text) {
            final parsed = CsvParser.parseProductsCsv(text);
            setSheetState(() {
              parsedRows = parsed;
            });
          }

          return Padding(
            padding: EdgeInsets.only(
              left: 20,
              right: 20,
              top: 20,
              bottom: MediaQuery.of(ctx).viewInsets.bottom + 24,
            ),
            child: SingleChildScrollView(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Row(
                        children: [
                          Container(
                            padding: const EdgeInsets.all(8),
                            decoration: BoxDecoration(
                              color: AppConstants.primaryOrange.withOpacity(0.12),
                              borderRadius: BorderRadius.circular(10),
                            ),
                            child: const Icon(Icons.upload_file_rounded, color: AppConstants.primaryOrange, size: 22),
                          ),
                          const SizedBox(width: 12),
                          const Text(
                            'Bulk Upload Products (CSV)',
                            style: TextStyle(fontSize: 17, fontWeight: FontWeight.bold),
                          ),
                        ],
                      ),
                      IconButton(
                        icon: const Icon(Icons.close_rounded),
                        onPressed: () => Navigator.pop(ctx),
                      ),
                    ],
                  ),
                  const SizedBox(height: 8),
                  Text(
                    'Upload a CSV file or paste CSV text with: Product Name, Unit, Pack Size, Secondary Unit, Display Order',
                    style: TextStyle(fontSize: 12, color: context.textSecondary),
                  ),
                  const SizedBox(height: 16),

                  // Pick File Button & Status
                  Row(
                    children: [
                      Expanded(
                        child: OutlinedButton.icon(
                          onPressed: () async {
                            try {
                              final result = await FilePicker.platform.pickFiles(
                                type: FileType.custom,
                                allowedExtensions: ['csv', 'txt'],
                                withData: true,
                              );
                              if (result != null && result.files.isNotEmpty) {
                                final file = result.files.first;
                                String content = '';
                                if (file.bytes != null) {
                                  content = utf8.decode(file.bytes!);
                                } else if (!kIsWeb && file.path != null) {
                                  content = await File(file.path!).readAsString();
                                }
                                csvTextCtrl.text = content;
                                setSheetState(() {
                                  pickedFileName = file.name;
                                });
                                updatePreview(content);
                              }
                            } catch (e) {
                              ScaffoldMessenger.of(context).showSnackBar(
                                SnackBar(content: Text('Error reading file: $e')),
                              );
                            }
                          },
                          icon: const Icon(Icons.folder_open_rounded),
                          label: Text(pickedFileName ?? 'Choose CSV File'),
                        ),
                      ),
                      const SizedBox(width: 8),
                      IconButton(
                        tooltip: 'Download Sample Template CSV',
                        icon: const Icon(Icons.download_rounded, color: AppConstants.royalBlue),
                        onPressed: () async {
                          try {
                            await BulkCsvUploadSheet.downloadCsvTemplate(
                              context,
                              filename: 'beatpilot_products_sample_template.csv',
                              content: CsvParser.sampleProductsCsv,
                            );
                          } catch (e) {
                            if (mounted) {
                              ScaffoldMessenger.of(context).showSnackBar(
                                SnackBar(content: Text('Could not download sample template: $e')),
                              );
                            }
                          }
                        },
                      ),
                    ],
                  ),
                  const SizedBox(height: 12),

                  // CSV Text Box
                  TextField(
                    controller: csvTextCtrl,
                    maxLines: 4,
                    decoration: const InputDecoration(
                      labelText: 'Or Paste CSV Content Here',
                      hintText: 'Product Name,Unit,Pack Size,Secondary Unit,Display Order\nBasmati Rice 5kg Box,box,1,Nos,1',
                    ),
                    onChanged: (val) => updatePreview(val),
                  ),
                  const SizedBox(height: 14),

                  // Preview parsed rows
                  if (parsedRows.isNotEmpty) ...[
                    Container(
                      padding: const EdgeInsets.all(12),
                      decoration: BoxDecoration(
                        color: AppConstants.primaryOrange.withOpacity(0.08),
                        borderRadius: BorderRadius.circular(10),
                        border: Border.all(color: AppConstants.primaryOrange.withOpacity(0.3)),
                      ),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Row(
                            children: [
                              const Icon(Icons.check_circle_outline, color: AppConstants.primaryOrange, size: 18),
                              const SizedBox(width: 6),
                              Text(
                                '${parsedRows.length} Products detected ready to import',
                                style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 13, color: AppConstants.primaryOrange),
                              ),
                            ],
                          ),
                          const SizedBox(height: 8),
                          ...parsedRows.take(3).map((r) => Padding(
                            padding: const EdgeInsets.only(bottom: 4),
                            child: Text(
                              '• ${r['name']} (${r['unit']} • Pack: ${r['pack_size']} ${r['secondary_unit']})',
                              style: const TextStyle(fontSize: 12),
                              overflow: TextOverflow.ellipsis,
                            ),
                          )),
                          if (parsedRows.length > 3)
                            Text(
                              '+ ${parsedRows.length - 3} more products...',
                              style: TextStyle(fontSize: 11, fontStyle: FontStyle.italic, color: context.textSecondary),
                            ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 16),
                  ],

                  // Action Buttons
                  Row(
                    children: [
                      Expanded(
                        child: OutlinedButton(
                          onPressed: () => Navigator.pop(ctx),
                          child: const Text('Cancel'),
                        ),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        flex: 2,
                        child: ElevatedButton.icon(
                          onPressed: (parsedRows.isEmpty || isProcessing)
                              ? null
                              : () async {
                                  setSheetState(() => isProcessing = true);
                                  try {
                                    final rawCsv = csvTextCtrl.text.trim();
                                    final res = await ref.read(masterApiProvider).bulkUploadProducts(
                                      csvText: rawCsv.isNotEmpty ? rawCsv : null,
                                      products: rawCsv.isEmpty ? parsedRows : null,
                                    );
                                    Navigator.pop(ctx);
                                    await _loadProducts();
                                    if (mounted) {
                                      final count = (res['imported'] as num?)?.toInt() ?? 0;
                                      final skipped = (res['skipped'] as num?)?.toInt() ?? 0;
                                      final errs = (res['errors'] is List) ? (res['errors'] as List) : const [];
                                      final summary = skipped > 0
                                          ? 'Imported $count products ($skipped skipped${errs.isNotEmpty ? ': ${errs.first}' : ''}).'
                                          : 'Successfully imported $count products!';
                                      ScaffoldMessenger.of(context).showSnackBar(
                                        SnackBar(
                                          content: Text(summary),
                                          backgroundColor: count > 0 ? const Color(0xFF16A34A) : AppConstants.primaryOrange,
                                        ),
                                      );
                                    }
                                  } catch (e) {
                                    setSheetState(() => isProcessing = false);
                                    if (mounted) {
                                      ScaffoldMessenger.of(context).showSnackBar(
                                        SnackBar(content: Text('Failed to import: $e')),
                                      );
                                    }
                                  }
                                },
                          icon: isProcessing
                              ? const SizedBox(width: 16, height: 16, child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white))
                              : const Icon(Icons.cloud_upload_rounded),
                          label: Text(isProcessing ? 'Importing...' : 'Import ${parsedRows.isNotEmpty ? '(${parsedRows.length})' : ''}'),
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),
          );
        },
      ),
    );
  }

  void _showProductDialog({Map<String, dynamic>? existing}) {
    final isEdit = existing != null;
    final nameCtrl = TextEditingController(text: existing?['name']?.toString() ?? '');
    final skuCtrl = TextEditingController(text: existing?['sku']?.toString() ?? '');
    final shortNameCtrl = TextEditingController(text: existing?['short_name']?.toString() ?? '');
    final packCtrl = TextEditingController(text: '${existing?['pack_size'] ?? 1}');
    final secUnitCtrl = TextEditingController(text: existing?['secondary_unit']?.toString() ?? 'Nos');
    final sortCtrl = TextEditingController(
      text: isEdit ? '${existing['sort_order'] ?? 0}' : '${_products.length + 1}',
    );
    bool isActive = existing?['is_active'] != false;
    final rawCatId = (existing?['category_id'] ?? existing?['category']?['id'])?.toString();
    final hasCat = rawCatId != null && _categories.any((c) => c['id']?.toString() == rawCatId);
    String? selectedCategoryId = hasCat ? rawCatId : null;

    const standardUnits = <MapEntry<String, String>>[
      MapEntry('box', 'Box'),
      MapEntry('case', 'Case / Carton'),
      MapEntry('tin', 'Tin'),
      MapEntry('bag', 'Bag / Sack'),
      MapEntry('pack', 'Pack / Pouch'),
      MapEntry('kg', 'Kilogram (kg)'),
      MapEntry('ltr', 'Litre (ltr)'),
      MapEntry('btl', 'Bottle (btl)'),
      MapEntry('pcs', 'Pieces (pcs)'),
    ];

    final rawUnit = (existing?['unit']?.toString() ?? 'box').trim();
    final matchedUnit = standardUnits
        .where((e) => e.key.toLowerCase() == rawUnit.toLowerCase())
        .map((e) => e.key)
        .firstOrNull;
    String unit = matchedUnit ?? (rawUnit.isNotEmpty ? rawUnit : 'box');
    final unitOptions = [
      ...standardUnits,
      if (matchedUnit == null && rawUnit.isNotEmpty) MapEntry(rawUnit, rawUnit),
    ];

    showDialog(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setDialogState) => AlertDialog(
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(AppConstants.cardRadius)),
          title: Text(
            isEdit ? 'Edit Product' : 'Add Product to Catalog',
            style: const TextStyle(fontSize: 16, fontWeight: FontWeight.bold),
          ),
          content: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                TextField(
                  controller: nameCtrl,
                  style: TextStyle(color: context.textPrimary),
                  decoration: const InputDecoration(
                    labelText: 'Product Name *',
                    hintText: 'e.g. Nirma Super Cake 140 g',
                  ),
                ),
                const SizedBox(height: 6),
                Align(
                  alignment: Alignment.centerLeft,
                  child: Text(
                    'Past orders keep their original item name snapshot when renamed.',
                    style: TextStyle(fontSize: 11, color: context.textSecondary),
                  ),
                ),
                const SizedBox(height: 12),
                DropdownButtonFormField<String?>(
                  value: selectedCategoryId,
                  isExpanded: true,
                  decoration: const InputDecoration(
                    labelText: 'Category (Optional)',
                    prefixIcon: Icon(Icons.category_outlined),
                  ),
                  items: [
                    const DropdownMenuItem<String?>(
                      value: null,
                      child: Text('Uncategorized / General'),
                    ),
                    ..._categories.map((c) => DropdownMenuItem<String?>(
                          value: c['id']?.toString(),
                          child: Text(
                            c['name']?.toString() ?? 'Category',
                            overflow: TextOverflow.ellipsis,
                          ),
                        )),
                  ],
                  onChanged: (val) => setDialogState(() => selectedCategoryId = val),
                ),
                const SizedBox(height: 12),
                Row(
                  children: [
                    Expanded(
                      child: TextField(
                        controller: skuCtrl,
                        textCapitalization: TextCapitalization.characters,
                        decoration: const InputDecoration(
                          labelText: 'SKU (Optional)',
                          hintText: 'e.g. NRM-SC-140',
                        ),
                      ),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: TextField(
                        controller: shortNameCtrl,
                        decoration: const InputDecoration(
                          labelText: 'Print Label',
                          hintText: 'Optional short name',
                        ),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 12),
                DropdownButtonFormField<String>(
                  value: unit,
                  decoration: const InputDecoration(labelText: 'Main Unit (UoM) *'),
                  items: unitOptions
                      .map((u) => DropdownMenuItem(value: u.key, child: Text(u.value)))
                      .toList(),
                  onChanged: (val) {
                    if (val != null) setDialogState(() => unit = val);
                  },
                ),
                const SizedBox(height: 12),
                Row(
                  children: [
                    Expanded(
                      child: TextField(
                        controller: secUnitCtrl,
                        decoration: const InputDecoration(
                          labelText: 'Loose Unit (UoM) *',
                          hintText: 'Nos, Pcs, Pouch',
                        ),
                      ),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: TextField(
                        controller: packCtrl,
                        keyboardType: TextInputType.number,
                        decoration: InputDecoration(
                          labelText: 'Loose Qty / $unit *',
                          hintText: 'e.g. 12 or 24',
                        ),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 6),
                Align(
                  alignment: Alignment.centerLeft,
                  child: Text(
                    'Conversion: 1 $unit = ${(int.tryParse(packCtrl.text.trim()) ?? 1).clamp(1, 999999)} ${secUnitCtrl.text.trim().isEmpty ? 'Nos' : secUnitCtrl.text.trim()}',
                    style: TextStyle(fontSize: 11, color: context.textSecondary),
                  ),
                ),
                const SizedBox(height: 12),
                TextField(
                  controller: sortCtrl,
                  keyboardType: TextInputType.number,
                  decoration: const InputDecoration(labelText: 'Display Order', hintText: '1, 2, 3...'),
                ),
                if (isEdit) ...[
                  const SizedBox(height: 8),
                  SwitchListTile(
                    contentPadding: EdgeInsets.zero,
                    title: const Text('Active Product', style: TextStyle(fontSize: 14, fontWeight: FontWeight.w600)),
                    subtitle: Text(
                      isActive ? 'Visible for new bookings' : 'Hidden from new bookings',
                      style: TextStyle(fontSize: 11, color: context.textSecondary),
                    ),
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
                final packSize = (int.tryParse(packCtrl.text.trim()) ?? 1).clamp(1, 999999);
                final secondaryUnit = secUnitCtrl.text.trim().isEmpty ? 'Nos' : secUnitCtrl.text.trim();
                final sortOrder = int.tryParse(sortCtrl.text.trim()) ?? 0;
                Navigator.pop(ctx);
                setState(() => _isLoading = true);
                try {
                  final api = ref.read(masterApiProvider);
                  if (isEdit) {
                    await api.updateProduct(
                      id: existing['id'].toString(),
                      name: name,
                      categoryId: selectedCategoryId,
                      updateCategory: true,
                      sku: skuCtrl.text.trim(),
                      shortName: shortNameCtrl.text.trim(),
                      unit: unit,
                      packSize: packSize,
                      secondaryUnit: secondaryUnit,
                      sortOrder: sortOrder,
                      isActive: isActive,
                    );
                  } else {
                    await api.createProduct(
                      name: name,
                      categoryId: selectedCategoryId,
                      sku: skuCtrl.text.trim(),
                      shortName: shortNameCtrl.text.trim(),
                      unit: unit,
                      packSize: packSize,
                      secondaryUnit: secondaryUnit,
                      sortOrder: sortOrder,
                    );
                  }
                  await _loadProducts();
                  if (mounted) {
                    ScaffoldMessenger.of(context).showSnackBar(
                      SnackBar(content: Text(isEdit ? 'Product updated!' : 'Product added!')),
                    );
                  }
                } catch (e) {
                  if (mounted) {
                    setState(() => _isLoading = false);
                    ScaffoldMessenger.of(context).showSnackBar(
                      SnackBar(
                        content: Text(
                          MasterApi.extractErrorMessage(e, isEdit ? 'Could not update product.' : 'Could not add product.'),
                        ),
                      ),
                    );
                  }
                }
              },
              child: Text(isEdit ? 'Save Changes' : 'Add Product'),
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
          IconButton(
            icon: const Icon(Icons.upload_file_rounded),
            tooltip: 'Bulk Upload CSV',
            onPressed: _showBulkUploadDialog,
          ),
          IconButton(icon: const Icon(Icons.refresh_rounded), onPressed: _loadProducts),
        ],
      ),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: () => _showProductDialog(),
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
                        Wrap(
                          spacing: 12,
                          runSpacing: 8,
                          alignment: WrapAlignment.center,
                          children: [
                            ElevatedButton.icon(
                              onPressed: () => _showProductDialog(),
                              icon: const Icon(Icons.add_rounded),
                              label: const Text('Add Product'),
                            ),
                            OutlinedButton.icon(
                              onPressed: _showBulkUploadDialog,
                              icon: const Icon(Icons.upload_file_rounded),
                              label: const Text('Bulk CSV Upload'),
                            ),
                          ],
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
                    final isActive = p['is_active'] != false;
                    return Card(
                      margin: const EdgeInsets.only(bottom: 10),
                      child: ListTile(
                        onTap: () => _showProductDialog(existing: p),
                        leading: CircleAvatar(
                          backgroundColor: isActive ? context.softOrange : context.surfaceBg,
                          child: Icon(
                            Icons.inventory_2_rounded,
                            color: isActive ? context.softOrangeText : context.textSecondary,
                            size: 20,
                          ),
                        ),
                        title: Row(
                          children: [
                            Expanded(
                              child: Text(
                                p['name'] ?? 'Product',
                                style: TextStyle(
                                  fontSize: 15,
                                  fontWeight: FontWeight.bold,
                                  color: isActive ? context.textPrimary : context.textSecondary,
                                ),
                              ),
                            ),
                            if (!isActive)
                              Container(
                                padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                                decoration: BoxDecoration(
                                  color: const Color(0xFFFEE2E2),
                                  borderRadius: BorderRadius.circular(6),
                                ),
                                child: const Text(
                                  'Inactive',
                                  style: TextStyle(fontSize: 10, fontWeight: FontWeight.bold, color: Color(0xFFB91C1C)),
                                ),
                              ),
                          ],
                        ),
                        subtitle: Text(
                          '${(p['category']?['name']?.toString().isNotEmpty == true) ? '${p['category']['name']} • ' : ''}1 ${p['unit'] ?? 'box'} = ${p['pack_size'] ?? 1} ${p['secondary_unit'] ?? 'Nos'} • Order: #${p['sort_order'] ?? i + 1}',
                          style: TextStyle(fontSize: 12, color: context.textSecondary),
                          maxLines: 2,
                          overflow: TextOverflow.ellipsis,
                        ),
                        trailing: IconButton(
                          icon: const Icon(Icons.edit_outlined, size: 20),
                          tooltip: 'Edit Product',
                          color: context.textSecondary,
                          onPressed: () => _showProductDialog(existing: p),
                        ),
                      ),
                    );
                  },
                ),
    );
  }
}
