import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../../core/constants/app_constants.dart';
import '../../../core/utils/csv_parser.dart';
import '../../providers/auth_provider.dart';
import '../../widgets/bulk_csv_upload_sheet.dart';

class MasterExecutivesScreen extends ConsumerStatefulWidget {
  const MasterExecutivesScreen({super.key});

  @override
  ConsumerState<MasterExecutivesScreen> createState() => _MasterExecutivesScreenState();
}

class _MasterExecutivesScreenState extends ConsumerState<MasterExecutivesScreen> {
  bool _isLoading = true;
  List<Map<String, dynamic>> _executives = [];

  @override
  void initState() {
    super.initState();
    _loadExecutives();
  }

  Future<void> _loadExecutives() async {
    setState(() => _isLoading = true);
    try {
      final masterApi = ref.read(masterApiProvider);
      final list = await masterApi.getExecutives();
      setState(() {
        _executives = list;
        _isLoading = false;
      });
    } catch (e) {
      if (mounted) {
        setState(() => _isLoading = false);
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Failed to load executives.')),
        );
      }
    }
  }

  void _showBulkUploadDialog() {
    BulkCsvUploadSheet.show(
      context: context,
      title: 'Bulk Upload Executives (CSV)',
      subtitle: 'Upload a CSV file or paste CSV text with: Full Name, Username, Phone',
      sampleCsv: CsvParser.sampleExecutivesCsv,
      hintCsv: 'Full Name,Username,Phone\nExecutive One,exec_user_1,0000000001',
      accentColor: const Color(0xFF2563EB),
      entityPluralLabel: 'Executives',
      parser: CsvParser.parseExecutivesCsv,
      previewFormatter: (r) => '${r['name']} (@${r['username']})',
      onSubmit: (rows, rawCsv) => ref.read(masterApiProvider).bulkUploadExecutives(
            executives: rows,
            csvText: rawCsv,
          ),
      onCompleted: _loadExecutives,
    );
  }

  void _showAddExecutiveDialog() {
    final nameCtrl = TextEditingController();
    final usernameCtrl = TextEditingController();
    final phoneCtrl = TextEditingController();

    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(AppConstants.cardRadius)),
        title: const Text('Add Booking Executive', style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold)),
        content: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              TextField(
                controller: nameCtrl,
                decoration: const InputDecoration(labelText: 'Executive Full Name *', hintText: 'Enter full name'),
              ),
              const SizedBox(height: 12),
              TextField(
                controller: usernameCtrl,
                decoration: const InputDecoration(labelText: 'Username (for login) *', hintText: 'Enter login username'),
              ),
              const SizedBox(height: 12),
              TextField(
                controller: phoneCtrl,
                keyboardType: TextInputType.phone,
                decoration: const InputDecoration(labelText: 'Mobile Number', hintText: 'Enter mobile number'),
              ),
              const SizedBox(height: 12),
              Container(
                padding: const EdgeInsets.all(10),
                decoration: BoxDecoration(
                  color: context.softBlue,
                  borderRadius: BorderRadius.circular(8),
                  border: Border.all(color: context.softBlueBorder),
                ),
                child: Row(
                  children: [
                    Icon(Icons.pin_rounded, color: context.brandPrimary, size: 18),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Text(
                        'No password needed. The executive will set their 6-digit MPIN directly on their mobile app upon first login.',
                        style: TextStyle(fontSize: 11, color: context.softBlueText, height: 1.3),
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('Cancel')),
          ElevatedButton(
            onPressed: () async {
              final name = nameCtrl.text.trim();
              final username = usernameCtrl.text.trim();

              if (name.isEmpty || username.isEmpty) {
                ScaffoldMessenger.of(context).showSnackBar(
                  const SnackBar(content: Text('Name and username are required.')),
                );
                return;
              }

              Navigator.pop(ctx);
              setState(() => _isLoading = true);
              try {
                await ref.read(masterApiProvider).createExecutive(
                  name: name,
                  username: username,
                  phone: phoneCtrl.text.trim(),
                );
                await _loadExecutives();
                if (mounted) {
                  ScaffoldMessenger.of(context).showSnackBar(
                    const SnackBar(content: Text('Executive added successfully!')),
                  );
                }
              } catch (_) {
                if (mounted) {
                  setState(() => _isLoading = false);
                  ScaffoldMessenger.of(context).showSnackBar(
                    const SnackBar(content: Text('Could not add executive.')),
                  );
                }
              }
            },
            child: const Text('Add Executive'),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Booking Executives'),
        actions: [
          IconButton(
            icon: const Icon(Icons.upload_file_rounded),
            tooltip: 'Bulk Upload CSV',
            onPressed: _showBulkUploadDialog,
          ),
          IconButton(icon: const Icon(Icons.refresh_rounded), onPressed: _loadExecutives),
        ],
      ),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: _showAddExecutiveDialog,
        icon: const Icon(Icons.person_add_rounded),
        label: const Text('Add Executive'),
      ),
      body: _isLoading
          ? const Center(child: CircularProgressIndicator())
          : _executives.isEmpty
              ? Center(
                  child: Padding(
                    padding: const EdgeInsets.all(24),
                    child: Column(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        const Icon(Icons.badge_outlined, size: 64, color: Color(0xFF2563EB)),
                        const SizedBox(height: 16),
                        Text(
                          'No Booking Executives Added',
                          style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold, color: context.textPrimary),
                        ),
                        const SizedBox(height: 8),
                        Text(
                          'Create accounts for your field sales executives so they can install BeatPilot and book orders on their phones.',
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
                              onPressed: _showAddExecutiveDialog,
                              icon: const Icon(Icons.person_add_rounded),
                              label: const Text('Add Executive'),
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
                  itemCount: _executives.length,
                  itemBuilder: (ctx, i) {
                    final exec = _executives[i];
                    return Card(
                      margin: const EdgeInsets.only(bottom: 12),
                      child: ListTile(
                        leading: CircleAvatar(
                          backgroundColor: const Color(0xFFDBEAFE),
                          child: const Icon(Icons.person_outline_rounded, color: Color(0xFF2563EB)),
                        ),
                        title: Text(
                          exec['name'] ?? 'Executive',
                          style: TextStyle(fontSize: 15, fontWeight: FontWeight.bold, color: context.textPrimary),
                        ),
                        subtitle: Text(
                          '@${exec['username'] ?? ''} • ${exec['phone'] ?? 'No phone'}',
                          style: TextStyle(fontSize: 12, color: context.textSecondary),
                        ),
                        trailing: Container(
                          padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                          decoration: BoxDecoration(
                            color: const Color(0xFFDCFCE7),
                            borderRadius: BorderRadius.circular(10),
                          ),
                          child: const Text(
                            'Active',
                            style: TextStyle(fontSize: 10, fontWeight: FontWeight.bold, color: Color(0xFF16A34A)),
                          ),
                        ),
                      ),
                    );
                  },
                ),
    );
  }
}
