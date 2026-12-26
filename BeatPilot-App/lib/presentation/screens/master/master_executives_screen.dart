import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../../core/constants/app_constants.dart';
import '../../../core/utils/csv_parser.dart';
import '../../../data/remote/master_api.dart';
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
      onSubmit: (rows, rawCsv) {
        final trimmed = rawCsv.trim();
        return ref.read(masterApiProvider).bulkUploadExecutives(
              csvText: trimmed.isNotEmpty ? trimmed : null,
              executives: trimmed.isEmpty ? rows : null,
            );
      },
      onCompleted: _loadExecutives,
    );
  }

  void _showExecutiveDialog({Map<String, dynamic>? existing}) {
    final isEdit = existing != null;
    final nameCtrl = TextEditingController(text: existing?['name']?.toString() ?? '');
    final usernameCtrl = TextEditingController(text: existing?['username']?.toString() ?? '');
    final phoneCtrl = TextEditingController(text: existing?['phone']?.toString() ?? '');
    bool isActive = existing?['is_active'] != false;

    showDialog(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setDialogState) => AlertDialog(
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(AppConstants.cardRadius)),
          title: Text(
            isEdit ? 'Edit Booking Executive' : 'Add Booking Executive',
            style: const TextStyle(fontSize: 16, fontWeight: FontWeight.bold),
          ),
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
                if (isEdit) ...[
                  const SizedBox(height: 8),
                  SwitchListTile(
                    contentPadding: EdgeInsets.zero,
                    title: Text('Account Active', style: TextStyle(fontSize: 14, fontWeight: FontWeight.w600, color: context.textPrimary)),
                    subtitle: Text(
                      'Inactive executives cannot log in',
                      style: TextStyle(fontSize: 11, color: context.textSecondary),
                    ),
                    value: isActive,
                    onChanged: (val) => setDialogState(() => isActive = val),
                  ),
                ] else ...[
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
                  final api = ref.read(masterApiProvider);
                  if (isEdit) {
                    await api.updateExecutive(
                      id: existing['id'].toString(),
                      name: name,
                      username: username,
                      phone: phoneCtrl.text.trim(),
                      isActive: isActive,
                    );
                  } else {
                    await api.createExecutive(
                      name: name,
                      username: username,
                      phone: phoneCtrl.text.trim(),
                    );
                  }
                  await _loadExecutives();
                  if (mounted) {
                    ScaffoldMessenger.of(context).showSnackBar(
                      SnackBar(
                        content: Text(isEdit ? 'Executive updated successfully!' : 'Executive added successfully!'),
                      ),
                    );
                  }
                } catch (e) {
                  if (mounted) {
                    setState(() => _isLoading = false);
                    ScaffoldMessenger.of(context).showSnackBar(
                      SnackBar(
                        content: Text(
                          MasterApi.extractErrorMessage(
                            e,
                            isEdit ? 'Could not update executive.' : 'Could not add executive.',
                          ),
                        ),
                      ),
                    );
                  }
                }
              },
              child: Text(isEdit ? 'Save Changes' : 'Add Executive'),
            ),
          ],
        ),
      ),
    );
  }

  Future<void> _confirmForceLogoutExecutive(Map<String, dynamic> exec) async {
    final name = exec['name']?.toString() ?? 'this executive';
    final id = exec['id']?.toString() ?? '';
    if (id.isEmpty) return;

    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Force Logout User?'),
        content: Text(
          'This will immediately revoke active sessions for $name. Their next sync will require signing in again.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('Cancel'),
          ),
          ElevatedButton(
            style: ElevatedButton.styleFrom(
              backgroundColor: AppConstants.errorRed,
              foregroundColor: Colors.white,
            ),
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text('Force Logout'),
          ),
        ],
      ),
    );
    if (confirmed != true || !mounted) return;

    try {
      await ref.read(masterApiProvider).forceLogoutExecutive(id);
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Force logged out $name.')),
      );
    } catch (_) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Failed to force logout user.'),
          backgroundColor: AppConstants.errorRed,
        ),
      );
    }
  }

  Future<void> _confirmForceLogoutAll() async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Force Logout All Staff?'),
        content: const Text(
          'This will immediately revoke active sessions for all staff and other admins in your business (your current session remains active).',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('Cancel'),
          ),
          ElevatedButton(
            style: ElevatedButton.styleFrom(
              backgroundColor: AppConstants.errorRed,
              foregroundColor: Colors.white,
            ),
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text('Force Logout All'),
          ),
        ],
      ),
    );
    if (confirmed != true || !mounted) return;

    try {
      await ref.read(masterApiProvider).forceLogoutAllUsers();
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('All other staff sessions have been logged out.')),
      );
    } catch (_) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Failed to force logout all users.'),
          backgroundColor: AppConstants.errorRed,
        ),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Booking Executives'),
        actions: [
          IconButton(
            icon: const Icon(Icons.logout_rounded),
            tooltip: 'Force Logout All Staff',
            onPressed: _confirmForceLogoutAll,
          ),
          IconButton(
            icon: const Icon(Icons.upload_file_rounded),
            tooltip: 'Bulk Upload CSV',
            onPressed: _showBulkUploadDialog,
          ),
          IconButton(icon: const Icon(Icons.refresh_rounded), onPressed: _loadExecutives),
        ],
      ),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: () => _showExecutiveDialog(),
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
                              onPressed: () => _showExecutiveDialog(),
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
                    final isActive = exec['is_active'] != false;
                    return Card(
                      margin: const EdgeInsets.only(bottom: 12),
                      child: ListTile(
                        onTap: () => _showExecutiveDialog(existing: exec),
                        leading: CircleAvatar(
                          backgroundColor: isActive ? context.softBlue : context.surfaceBg,
                          child: Icon(
                            Icons.person_outline_rounded,
                            color: isActive ? context.softBlueText : context.textSecondary,
                          ),
                        ),
                        title: Text(
                          exec['name'] ?? 'Executive',
                          style: TextStyle(fontSize: 15, fontWeight: FontWeight.bold, color: context.textPrimary),
                        ),
                        subtitle: Text(
                          '@${exec['username'] ?? ''} • ${(exec['phone'] != null && exec['phone'].toString().isNotEmpty) ? exec['phone'] : 'No phone'}',
                          style: TextStyle(fontSize: 12, color: context.textSecondary),
                        ),
                        trailing: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Container(
                              padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                              decoration: BoxDecoration(
                                color: isActive ? context.softGreen : context.softRed,
                                borderRadius: BorderRadius.circular(10),
                                border: Border.all(color: isActive ? context.softGreenBorder : context.softRedBorder),
                              ),
                              child: Text(
                                isActive ? 'Active' : 'Inactive',
                                style: TextStyle(
                                  fontSize: 10,
                                  fontWeight: FontWeight.bold,
                                  color: isActive ? context.softGreenText : context.softRedText,
                                ),
                              ),
                            ),
                            const SizedBox(width: 4),
                            IconButton(
                              icon: const Icon(Icons.logout_rounded, size: 19),
                              tooltip: 'Force Logout',
                              visualDensity: VisualDensity.compact,
                              constraints: const BoxConstraints(),
                              padding: const EdgeInsets.all(4),
                              color: AppConstants.errorRed,
                              onPressed: () => _confirmForceLogoutExecutive(exec),
                            ),
                            IconButton(
                              icon: const Icon(Icons.edit_outlined, size: 20),
                              tooltip: 'Edit Executive',
                              visualDensity: VisualDensity.compact,
                              constraints: const BoxConstraints(),
                              padding: const EdgeInsets.all(4),
                              color: context.textSecondary,
                              onPressed: () => _showExecutiveDialog(existing: exec),
                            ),
                          ],
                        ),
                      ),
                    );
                  },
                ),
    );
  }
}
