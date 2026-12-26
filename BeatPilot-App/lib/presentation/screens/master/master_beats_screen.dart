import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../../core/constants/app_constants.dart';
import '../../../core/utils/csv_parser.dart';
import '../../../data/remote/master_api.dart';
import '../../providers/auth_provider.dart';
import '../../widgets/bulk_csv_upload_sheet.dart';

class MasterBeatsScreen extends ConsumerStatefulWidget {
  const MasterBeatsScreen({super.key});

  @override
  ConsumerState<MasterBeatsScreen> createState() => _MasterBeatsScreenState();
}

class _MasterBeatsScreenState extends ConsumerState<MasterBeatsScreen> {
  bool _isLoading = true;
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
      final beats = await masterApi.getBeats();
      final areas = await masterApi.getAreas();
      setState(() {
        _beats = beats;
        _areas = areas;
        _isLoading = false;
      });
    } catch (e) {
      if (mounted) {
        setState(() => _isLoading = false);
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Failed to load beats.')),
        );
      }
    }
  }

  void _showBulkUploadDialog() {
    BulkCsvUploadSheet.show(
      context: context,
      title: 'Bulk Upload Beats & Areas (CSV)',
      subtitle: 'Upload a CSV file or paste CSV text with: Beat Name, Beat Code, Area Name',
      sampleCsv: CsvParser.sampleBeatsCsv,
      hintCsv: 'Beat Name,Beat Code,Area Name\nNorth Market Beat,BT-N01,Sector 1 Commercial Hub',
      accentColor: AppConstants.royalBlue,
      entityPluralLabel: 'Beat / Area rows',
      parser: CsvParser.parseBeatsAndAreasCsv,
      previewFormatter: (r) {
        final code = (r['code']?.toString().isNotEmpty == true) ? ' [${r['code']}]' : '';
        final area = (r['area_name']?.toString().isNotEmpty == true) ? ' → ${r['area_name']}' : '';
        return '${r['beat_name']}$code$area';
      },
      onSubmit: (rows, rawCsv) {
        final trimmed = rawCsv.trim();
        return ref.read(masterApiProvider).bulkUploadBeats(
              csvText: trimmed.isNotEmpty ? trimmed : null,
              beats: trimmed.isEmpty ? rows : null,
            );
      },
      onCompleted: _loadData,
    );
  }

  void _showBeatDialog({Map<String, dynamic>? existing}) {
    final isEdit = existing != null;
    final nameCtrl = TextEditingController(text: existing?['name']?.toString() ?? '');
    final codeCtrl = TextEditingController(text: existing?['code']?.toString() ?? '');

    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(AppConstants.cardRadius)),
        title: Text(
          isEdit ? 'Edit Route Beat' : 'Add New Route Beat',
          style: const TextStyle(fontSize: 16, fontWeight: FontWeight.bold),
        ),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            TextField(
              controller: nameCtrl,
              decoration: const InputDecoration(labelText: 'Beat Name *', hintText: 'e.g. North Market Beat'),
            ),
            const SizedBox(height: 12),
            TextField(
              controller: codeCtrl,
              decoration: const InputDecoration(labelText: 'Beat Code (Optional)', hintText: 'e.g. BT-01'),
            ),
          ],
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('Cancel')),
          ElevatedButton(
            onPressed: () async {
              final name = nameCtrl.text.trim();
              if (name.isEmpty) return;
              Navigator.pop(ctx);
              setState(() => _isLoading = true);
              try {
                final api = ref.read(masterApiProvider);
                if (isEdit) {
                  await api.updateBeat(
                    id: existing['id'].toString(),
                    name: name,
                    code: codeCtrl.text.trim(),
                  );
                } else {
                  await api.createBeat(name: name, code: codeCtrl.text.trim());
                }
                await _loadData();
                if (mounted) {
                  ScaffoldMessenger.of(context).showSnackBar(
                    SnackBar(content: Text(isEdit ? 'Beat updated!' : 'Beat added!')),
                  );
                }
              } catch (e) {
                if (mounted) {
                  setState(() => _isLoading = false);
                  ScaffoldMessenger.of(context).showSnackBar(
                    SnackBar(
                      content: Text(
                        MasterApi.extractErrorMessage(e, isEdit ? 'Could not update beat.' : 'Could not add beat.'),
                      ),
                    ),
                  );
                }
              }
            },
            child: Text(isEdit ? 'Save Changes' : 'Add Beat'),
          ),
        ],
      ),
    );
  }

  void _showAreaDialog({Map<String, dynamic>? existing, String? initialBeatId}) {
    final isEdit = existing != null;
    if (_beats.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Please add at least one Beat first before creating an Area.')),
      );
      return;
    }

    final nameCtrl = TextEditingController(text: existing?['name']?.toString() ?? '');
    final candidateBeatId = existing?['beat_id']?.toString() ?? initialBeatId;
    final hasMatchingBeat = candidateBeatId != null && _beats.any((b) => b['id']?.toString() == candidateBeatId);
    String selectedBeatId = hasMatchingBeat ? candidateBeatId : _beats.first['id'].toString();

    showDialog(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setDialogState) => AlertDialog(
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(AppConstants.cardRadius)),
          title: Text(
            isEdit ? 'Edit Sub-Area' : 'Add Sub-Area',
            style: const TextStyle(fontSize: 16, fontWeight: FontWeight.bold),
          ),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              DropdownButtonFormField<String>(
                value: selectedBeatId,
                decoration: const InputDecoration(labelText: 'Assign to Beat *'),
                items: _beats.map((b) => DropdownMenuItem(
                  value: b['id'].toString(),
                  child: Text(b['name']?.toString() ?? 'Beat'),
                )).toList(),
                onChanged: (val) {
                  if (val != null) setDialogState(() => selectedBeatId = val);
                },
              ),
              const SizedBox(height: 12),
              TextField(
                controller: nameCtrl,
                decoration: const InputDecoration(labelText: 'Area Name *', hintText: 'e.g. Clock Tower Circle'),
              ),
            ],
          ),
          actions: [
            TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('Cancel')),
            ElevatedButton(
              onPressed: () async {
                final name = nameCtrl.text.trim();
                if (name.isEmpty) return;
                Navigator.pop(ctx);
                setState(() => _isLoading = true);
                try {
                  final api = ref.read(masterApiProvider);
                  if (isEdit) {
                    await api.updateArea(
                      id: existing['id'].toString(),
                      beatId: selectedBeatId,
                      name: name,
                    );
                  } else {
                    await api.createArea(beatId: selectedBeatId, name: name);
                  }
                  await _loadData();
                  if (mounted) {
                    ScaffoldMessenger.of(context).showSnackBar(
                      SnackBar(content: Text(isEdit ? 'Area updated!' : 'Area added!')),
                    );
                  }
                } catch (e) {
                  if (mounted) {
                    setState(() => _isLoading = false);
                    ScaffoldMessenger.of(context).showSnackBar(
                      SnackBar(
                        content: Text(
                          MasterApi.extractErrorMessage(e, isEdit ? 'Could not update area.' : 'Could not add area.'),
                        ),
                      ),
                    );
                  }
                }
              },
              child: Text(isEdit ? 'Save Changes' : 'Add Area'),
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
        title: const Text('Route Beats & Areas'),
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
        onPressed: () => _showBeatDialog(),
        icon: const Icon(Icons.add_rounded),
        label: const Text('New Beat'),
      ),
      body: _isLoading
          ? const Center(child: CircularProgressIndicator())
          : _beats.isEmpty
              ? Center(
                  child: Padding(
                    padding: const EdgeInsets.all(24),
                    child: Column(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        const Icon(Icons.route_outlined, size: 64, color: AppConstants.royalBlue),
                        const SizedBox(height: 16),
                        Text(
                          'No Route Beats Found',
                          style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold, color: context.textPrimary),
                        ),
                        const SizedBox(height: 8),
                        Text(
                          'Route beats divide your market into daily executive visiting territories. Create your first beat to get started.',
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
                              onPressed: () => _showBeatDialog(),
                              icon: const Icon(Icons.add_rounded),
                              label: const Text('Create Beat'),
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
                  itemCount: _beats.length,
                  itemBuilder: (ctx, i) {
                    final beat = _beats[i];
                    final beatId = beat['id'];
                    final beatAreas = _areas.where((a) => a['beat_id'] == beatId).toList();

                    return Card(
                      margin: const EdgeInsets.only(bottom: 14),
                      child: Padding(
                        padding: const EdgeInsets.all(16),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Row(
                              mainAxisAlignment: MainAxisAlignment.spaceBetween,
                              children: [
                                Expanded(
                                  child: Text(
                                    beat['name'] ?? 'Beat',
                                    style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold, color: context.textPrimary),
                                  ),
                                ),
                                if (beat['code'] != null && beat['code'].toString().isNotEmpty)
                                  Container(
                                    padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
                                    decoration: BoxDecoration(
                                      color: context.softBlue,
                                      borderRadius: BorderRadius.circular(6),
                                      border: Border.all(color: context.softBlueBorder),
                                    ),
                                    child: Text(
                                      beat['code'].toString(),
                                      style: TextStyle(fontSize: 11, fontWeight: FontWeight.bold, color: context.softBlueText),
                                    ),
                                  ),
                                const SizedBox(width: 4),
                                IconButton(
                                  icon: const Icon(Icons.edit_outlined, size: 18),
                                  tooltip: 'Edit Beat',
                                  visualDensity: VisualDensity.compact,
                                  constraints: const BoxConstraints(),
                                  padding: const EdgeInsets.all(4),
                                  color: context.textSecondary,
                                  onPressed: () => _showBeatDialog(existing: beat),
                                ),
                              ],
                            ),
                            const SizedBox(height: 10),
                            Row(
                              mainAxisAlignment: MainAxisAlignment.spaceBetween,
                              children: [
                                Text(
                                  '${beatAreas.length} Areas in this beat',
                                  style: TextStyle(fontSize: 12, color: context.textSecondary),
                                ),
                                TextButton.icon(
                                  onPressed: () => _showAreaDialog(initialBeatId: beatId?.toString()),
                                  icon: const Icon(Icons.add_circle_outline_rounded, size: 16),
                                  label: const Text('+ Area', style: TextStyle(fontSize: 12)),
                                ),
                              ],
                            ),
                            if (beatAreas.isNotEmpty) ...[
                              const Divider(height: 12),
                              Wrap(
                                spacing: 6,
                                runSpacing: 6,
                                children: beatAreas.map((a) => ActionChip(
                                  avatar: Icon(Icons.edit_outlined, size: 14, color: context.textSecondary),
                                  label: Text(
                                    a['name'] ?? '',
                                    style: TextStyle(fontSize: 11, color: context.textPrimary, fontWeight: FontWeight.w500),
                                  ),
                                  tooltip: 'Edit Area',
                                  backgroundColor: context.surfaceBg,
                                  side: BorderSide(color: context.cardBorder),
                                  onPressed: () => _showAreaDialog(existing: a, initialBeatId: beatId?.toString()),
                                )).toList(),
                              ),
                            ],
                          ],
                        ),
                      ),
                    );
                  },
                ),
    );
  }
}
