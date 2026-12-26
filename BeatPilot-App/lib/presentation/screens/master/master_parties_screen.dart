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

class MasterPartiesScreen extends ConsumerStatefulWidget {
  const MasterPartiesScreen({super.key});

  @override
  ConsumerState<MasterPartiesScreen> createState() => _MasterPartiesScreenState();
}

class _MasterPartiesScreenState extends ConsumerState<MasterPartiesScreen> {
  bool _isLoading = true;
  List<Map<String, dynamic>> _parties = [];
  List<Map<String, dynamic>> _beats = [];
  List<Map<String, dynamic>> _areas = [];

  @override
  void initState() {
    super.initState();
    _loadData();
  }

  Future<void> _loadData() async {
    setState(() => _isLoading = true);
    try {
      final masterApi = ref.read(masterApiProvider);
      final parties = await masterApi.getParties();
      final beats = await masterApi.getBeats();
      final areas = await masterApi.getAreas();
      setState(() {
        _parties = parties;
        _beats = beats;
        _areas = areas;
        _isLoading = false;
      });
    } catch (e) {
      if (mounted) {
        setState(() => _isLoading = false);
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Failed to load parties.')),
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
            final parsed = CsvParser.parsePartiesCsv(text);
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
                              color: const Color(0xFF16A34A).withOpacity(0.12),
                              borderRadius: BorderRadius.circular(10),
                            ),
                            child: const Icon(Icons.upload_file_rounded, color: Color(0xFF16A34A), size: 22),
                          ),
                          const SizedBox(width: 12),
                          const Text(
                            'Bulk Upload Retailers (CSV)',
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
                    'Upload a CSV file or paste CSV text with: Shop Name, Beat Name, Area Name, Owner Name, Phone, Address',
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
                              filename: 'beatpilot_parties_sample_template.csv',
                              content: CsvParser.samplePartiesCsv,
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
                      hintText: 'Shop Name,Beat Name,Area Name,Owner Name,Phone,Address\nStore 1,North Beat,Main Market,Owner,0000000000,Shop 1',
                    ),
                    onChanged: (val) => updatePreview(val),
                  ),
                  const SizedBox(height: 14),

                  // Preview parsed rows
                  if (parsedRows.isNotEmpty) ...[
                    Container(
                      padding: const EdgeInsets.all(12),
                      decoration: BoxDecoration(
                        color: context.softGreen,
                        borderRadius: BorderRadius.circular(10),
                        border: Border.all(color: context.softGreenBorder),
                      ),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Row(
                            children: [
                              Icon(Icons.check_circle_outline, color: context.softGreenText, size: 18),
                              const SizedBox(width: 6),
                              Text(
                                '${parsedRows.length} Retailer Shops detected ready to import',
                                style: TextStyle(fontWeight: FontWeight.bold, fontSize: 13, color: context.softGreenText),
                              ),
                            ],
                          ),
                          const SizedBox(height: 8),
                          ...parsedRows.take(3).map((r) => Padding(
                            padding: const EdgeInsets.only(bottom: 4),
                            child: Text(
                              '• ${r['name']} (${r['beat_name']}${(r['area_name']?.toString().isNotEmpty == true) ? ' • ${r['area_name']}' : ''})',
                              style: const TextStyle(fontSize: 12),
                              overflow: TextOverflow.ellipsis,
                            ),
                          )),
                          if (parsedRows.length > 3)
                            Text(
                              '+ ${parsedRows.length - 3} more retailers...',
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
                                    final res = await ref.read(masterApiProvider).bulkUploadParties(
                                      csvText: rawCsv.isNotEmpty ? rawCsv : null,
                                      parties: rawCsv.isEmpty ? parsedRows : null,
                                    );
                                    Navigator.pop(ctx);
                                    await _loadData();
                                    if (mounted) {
                                      final count = (res['imported'] as num?)?.toInt() ?? 0;
                                      final skipped = (res['skipped'] as num?)?.toInt() ?? 0;
                                      final errs = (res['errors'] is List) ? (res['errors'] as List) : const [];
                                      final summary = skipped > 0
                                          ? 'Imported $count retailers ($skipped skipped${errs.isNotEmpty ? ': ${errs.first}' : ''}).'
                                          : 'Successfully imported $count retailers!';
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

  void _showPartyDialog({Map<String, dynamic>? existing}) {
    final isEdit = existing != null;
    if (_beats.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Please create at least one Beat and Area before adding a Retailer shop.')),
      );
      return;
    }

    final nameCtrl = TextEditingController(text: existing?['name']?.toString() ?? '');
    final ownerCtrl = TextEditingController(text: existing?['owner_name']?.toString() ?? '');
    final phoneCtrl = TextEditingController(text: existing?['phone']?.toString() ?? '');
    final addrCtrl = TextEditingController(text: existing?['address']?.toString() ?? '');
    bool isActive = existing?['is_active'] != false;

    final existingBeatId = existing?['beat_id']?.toString();
    final hasBeat = existingBeatId != null && _beats.any((b) => b['id']?.toString() == existingBeatId);
    String selectedBeatId = hasBeat ? existingBeatId : _beats.first['id'].toString();

    List<Map<String, dynamic>> filteredAreas =
        _areas.where((a) => a['beat_id']?.toString() == selectedBeatId).toList();
    final existingAreaId = existing?['area_id']?.toString();
    final hasArea = existingAreaId != null && filteredAreas.any((a) => a['id']?.toString() == existingAreaId);
    String? selectedAreaId = hasArea
        ? existingAreaId
        : (filteredAreas.isNotEmpty ? filteredAreas.first['id'].toString() : null);

    showDialog(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setDialogState) => AlertDialog(
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(AppConstants.cardRadius)),
          title: Text(
            isEdit ? 'Edit Retailer / Shop' : 'Add Retailer / Shop',
            style: const TextStyle(fontSize: 16, fontWeight: FontWeight.bold),
          ),
          content: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                DropdownButtonFormField<String>(
                  value: selectedBeatId,
                  decoration: const InputDecoration(labelText: 'Route Beat *'),
                  items: _beats.map((b) => DropdownMenuItem(
                    value: b['id'].toString(),
                    child: Text(b['name']?.toString() ?? 'Beat'),
                  )).toList(),
                  onChanged: (val) {
                    if (val != null) {
                      setDialogState(() {
                        selectedBeatId = val;
                        filteredAreas = _areas.where((a) => a['beat_id']?.toString() == selectedBeatId).toList();
                        selectedAreaId = filteredAreas.isNotEmpty ? filteredAreas.first['id'].toString() : null;
                      });
                    }
                  },
                ),
                const SizedBox(height: 12),
                DropdownButtonFormField<String?>(
                  value: selectedAreaId,
                  decoration: const InputDecoration(labelText: 'Sub-Area (Optional)'),
                  items: [
                    const DropdownMenuItem<String?>(
                      value: null,
                      child: Text('No Sub-Area (Direct on Beat)'),
                    ),
                    ...filteredAreas.map((a) => DropdownMenuItem<String?>(
                      value: a['id'].toString(),
                      child: Text(a['name']?.toString() ?? 'Area'),
                    )),
                  ],
                  onChanged: (val) => setDialogState(() => selectedAreaId = val),
                ),
                const SizedBox(height: 12),
                TextField(
                  controller: nameCtrl,
                  decoration: const InputDecoration(labelText: 'Shop / Business Name *', hintText: 'Enter shop name'),
                ),
                const SizedBox(height: 12),
                TextField(
                  controller: ownerCtrl,
                  decoration: const InputDecoration(labelText: 'Owner / Contact Person', hintText: 'Enter owner name'),
                ),
                const SizedBox(height: 12),
                TextField(
                  controller: phoneCtrl,
                  keyboardType: TextInputType.phone,
                  decoration: const InputDecoration(labelText: 'Phone Number', hintText: 'Enter phone number'),
                ),
                const SizedBox(height: 12),
                TextField(
                  controller: addrCtrl,
                  decoration: const InputDecoration(labelText: 'Shop Address', hintText: 'Enter shop address'),
                ),
                if (isEdit) ...[
                  const SizedBox(height: 8),
                  SwitchListTile(
                    contentPadding: EdgeInsets.zero,
                    title: const Text('Active Retailer', style: TextStyle(fontSize: 14, fontWeight: FontWeight.w600)),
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
                if (name.isEmpty) {
                  ScaffoldMessenger.of(context).showSnackBar(
                    const SnackBar(content: Text('Shop name is required')),
                  );
                  return;
                }
                Navigator.pop(ctx);
                setState(() => _isLoading = true);
                try {
                  final api = ref.read(masterApiProvider);
                  if (isEdit) {
                    await api.updateParty(
                      id: existing['id'].toString(),
                      beatId: selectedBeatId,
                      areaId: selectedAreaId,
                      name: name,
                      ownerName: ownerCtrl.text.trim(),
                      phone: phoneCtrl.text.trim(),
                      address: addrCtrl.text.trim(),
                      isActive: isActive,
                    );
                  } else {
                    await api.createParty(
                      beatId: selectedBeatId,
                      areaId: selectedAreaId,
                      name: name,
                      ownerName: ownerCtrl.text.trim(),
                      phone: phoneCtrl.text.trim(),
                      address: addrCtrl.text.trim(),
                    );
                  }
                  await _loadData();
                  if (mounted) {
                    ScaffoldMessenger.of(context).showSnackBar(
                      SnackBar(content: Text(isEdit ? 'Retailer updated!' : 'Retailer added!')),
                    );
                  }
                } catch (e) {
                  if (mounted) {
                    setState(() => _isLoading = false);
                    ScaffoldMessenger.of(context).showSnackBar(
                      SnackBar(
                        content: Text(
                          MasterApi.extractErrorMessage(e, isEdit ? 'Could not update shop.' : 'Could not add shop.'),
                        ),
                      ),
                    );
                  }
                }
              },
              child: Text(isEdit ? 'Save Changes' : 'Add Shop'),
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
        title: const Text('Retailers & Parties'),
        actions: [
          IconButton(
            icon: const Icon(Icons.upload_file_rounded),
            tooltip: 'Bulk Upload CSV',
            onPressed: _showBulkUploadDialog,
          ),
          IconButton(icon: const Icon(Icons.refresh_rounded), onPressed: _loadData),
        ],
      ),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: () => _showPartyDialog(),
        icon: const Icon(Icons.add_business_rounded),
        label: const Text('Add Retailer'),
      ),
      body: _isLoading
          ? const Center(child: CircularProgressIndicator())
          : _parties.isEmpty
              ? Center(
                  child: Padding(
                    padding: const EdgeInsets.all(24),
                    child: Column(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        const Icon(Icons.storefront_outlined, size: 64, color: Color(0xFF16A34A)),
                        const SizedBox(height: 16),
                        Text(
                          'No Retailers Added Yet',
                          style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold, color: context.textPrimary),
                        ),
                        const SizedBox(height: 8),
                        Text(
                          'Add the shops and retailers on your beats so executives can select them to take orders.',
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
                              onPressed: () => _showPartyDialog(),
                              icon: const Icon(Icons.add_rounded),
                              label: const Text('Add Retailer'),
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
                  itemCount: _parties.length,
                  itemBuilder: (ctx, i) {
                    final party = _parties[i];
                    final isActive = party['is_active'] != false;
                    final beat = party['beat']?['name'] ?? '';
                    final area = party['area']?['name'] ?? '';

                    return Card(
                      margin: const EdgeInsets.only(bottom: 12),
                      child: InkWell(
                        borderRadius: BorderRadius.circular(AppConstants.cardRadius),
                        onTap: () => _showPartyDialog(existing: party),
                        child: Padding(
                          padding: const EdgeInsets.all(14),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Row(
                                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                                children: [
                                  Expanded(
                                    child: Text(
                                      party['name'] ?? 'Shop',
                                      style: TextStyle(
                                        fontSize: 16,
                                        fontWeight: FontWeight.bold,
                                        color: isActive ? context.textPrimary : context.textSecondary,
                                      ),
                                    ),
                                  ),
                                  if (!isActive) ...[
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
                                    const SizedBox(width: 6),
                                  ],
                                  if (party['phone'] != null && party['phone'].toString().isNotEmpty) ...[
                                    Text(
                                      party['phone'].toString(),
                                      style: TextStyle(fontSize: 12, fontWeight: FontWeight.bold, color: context.brandPrimary),
                                    ),
                                    const SizedBox(width: 4),
                                  ],
                                  IconButton(
                                    icon: const Icon(Icons.edit_outlined, size: 19),
                                    tooltip: 'Edit Retailer',
                                    visualDensity: VisualDensity.compact,
                                    constraints: const BoxConstraints(),
                                    padding: const EdgeInsets.all(4),
                                    color: context.textSecondary,
                                    onPressed: () => _showPartyDialog(existing: party),
                                  ),
                                ],
                              ),
                              if (party['owner_name'] != null && party['owner_name'].toString().isNotEmpty) ...[
                                const SizedBox(height: 4),
                                Text('Prop: ${party['owner_name']}', style: TextStyle(fontSize: 13, color: context.textSecondary)),
                              ],
                              const SizedBox(height: 8),
                              Row(
                                children: [
                                  Icon(Icons.route_outlined, size: 14, color: context.softOrangeText),
                                  const SizedBox(width: 4),
                                  Text(
                                    beat.isNotEmpty ? beat : 'Beat',
                                    style: TextStyle(fontSize: 11, fontWeight: FontWeight.w600, color: context.textPrimary),
                                  ),
                                  const SizedBox(width: 8),
                                  Icon(Icons.location_on_outlined, size: 14, color: context.brandPrimary),
                                  const SizedBox(width: 4),
                                  Text(
                                    area.isNotEmpty ? area : 'No area',
                                    style: TextStyle(fontSize: 11, fontWeight: FontWeight.w600, color: context.textSecondary),
                                  ),
                                ],
                              ),
                            ],
                          ),
                        ),
                      ),
                    );
                  },
                ),
    );
  }
}
