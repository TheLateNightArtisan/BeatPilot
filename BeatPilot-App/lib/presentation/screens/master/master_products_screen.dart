import 'dart:convert';
import 'dart:io';
import 'package:file_picker/file_picker.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../../core/constants/app_constants.dart';
import '../../../core/utils/csv_parser.dart';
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
                        tooltip: 'Copy Sample CSV Format',
                        icon: const Icon(Icons.copy_rounded, color: AppConstants.royalBlue),
                        onPressed: () {
                          Clipboard.setData(const ClipboardData(text: CsvParser.sampleProductsCsv));
                          ScaffoldMessenger.of(context).showSnackBar(
                            const SnackBar(content: Text('Sample CSV template copied to clipboard!')),
                          );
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
                                    final res = await ref.read(masterApiProvider).bulkUploadProducts(
                                      products: parsedRows,
                                      csvText: csvTextCtrl.text.trim(),
                                    );
                                    Navigator.pop(ctx);
                                    await _loadProducts();
                                    if (mounted) {
                                      final count = res['imported'] ?? parsedRows.length;
                                      ScaffoldMessenger.of(context).showSnackBar(
                                        SnackBar(
                                          content: Text('Successfully imported $count products!'),
                                          backgroundColor: const Color(0xFF16A34A),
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
          IconButton(
            icon: const Icon(Icons.upload_file_rounded),
            tooltip: 'Bulk Upload CSV',
            onPressed: _showBulkUploadDialog,
          ),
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
                        Wrap(
                          spacing: 12,
                          runSpacing: 8,
                          alignment: WrapAlignment.center,
                          children: [
                            ElevatedButton.icon(
                              onPressed: _showAddProductDialog,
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
