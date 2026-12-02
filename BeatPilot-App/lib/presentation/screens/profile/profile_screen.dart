import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import '../../../core/constants/app_constants.dart';
import '../../providers/auth_provider.dart';

class ProfileScreen extends ConsumerStatefulWidget {
  const ProfileScreen({super.key});

  @override
  ConsumerState<ProfileScreen> createState() => _ProfileScreenState();
}

class _ProfileScreenState extends ConsumerState<ProfileScreen> {
  bool _isRefreshing = false;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      _refreshProfile();
    });
  }

  Future<void> _refreshProfile() async {
    setState(() => _isRefreshing = true);
    await ref.read(authNotifierProvider.notifier).refreshProfile();
    if (mounted) {
      setState(() => _isRefreshing = false);
    }
  }

  String _roleLabel(String role) {
    switch (role) {
      case 'super_admin':
        return 'Super Admin';
      case 'admin':
        return 'Head Office Admin';
      case 'manager':
        return 'Distributor Admin';
      default:
        return 'Booking Executive';
    }
  }

  void _showChangePasswordDialog() {
    final formKey = GlobalKey<FormState>();
    final currentCtrl = TextEditingController();
    final newCtrl = TextEditingController();
    final confirmCtrl = TextEditingController();
    bool obscureCurrent = true;
    bool obscureNew = true;
    bool isSubmitting = false;

    showDialog(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setDialogState) => AlertDialog(
          backgroundColor: context.cardBg,
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(AppConstants.cardRadius)),
          title: const Row(
            children: [
              Icon(Icons.lock_outline_rounded, color: AppConstants.royalBlue, size: 22),
              SizedBox(width: 8),
              Text('Change Password', style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold)),
            ],
          ),
          content: Form(
            key: formKey,
            child: SingleChildScrollView(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  TextFormField(
                    controller: currentCtrl,
                    obscureText: obscureCurrent,
                    decoration: InputDecoration(
                      labelText: 'Current Password *',
                      hintText: 'Enter current password',
                      suffixIcon: IconButton(
                        icon: Icon(obscureCurrent ? Icons.visibility_off_outlined : Icons.visibility_outlined),
                        onPressed: () => setDialogState(() => obscureCurrent = !obscureCurrent),
                      ),
                    ),
                    validator: (val) => (val == null || val.isEmpty) ? 'Enter current password' : null,
                  ),
                  const SizedBox(height: 12),
                  TextFormField(
                    controller: newCtrl,
                    obscureText: obscureNew,
                    decoration: InputDecoration(
                      labelText: 'New Password *',
                      hintText: 'Minimum 6 characters',
                      suffixIcon: IconButton(
                        icon: Icon(obscureNew ? Icons.visibility_off_outlined : Icons.visibility_outlined),
                        onPressed: () => setDialogState(() => obscureNew = !obscureNew),
                      ),
                    ),
                    validator: (val) => (val == null || val.length < 6) ? 'Minimum 6 characters required' : null,
                  ),
                  const SizedBox(height: 12),
                  TextFormField(
                    controller: confirmCtrl,
                    obscureText: true,
                    decoration: const InputDecoration(
                      labelText: 'Confirm New Password *',
                      hintText: 'Re-enter new password',
                    ),
                    validator: (val) => (val != newCtrl.text) ? 'Passwords do not match' : null,
                  ),
                ],
              ),
            ),
          ),
          actions: [
            TextButton(onPressed: isSubmitting ? null : () => Navigator.pop(ctx), child: const Text('Cancel')),
            ElevatedButton(
              onPressed: isSubmitting
                  ? null
                  : () async {
                      if (!(formKey.currentState?.validate() ?? false)) return;
                      setDialogState(() => isSubmitting = true);
                      final res = await ref.read(authNotifierProvider.notifier).changePassword(
                            currentPassword: currentCtrl.text,
                            newPassword: newCtrl.text,
                          );
                      if (!mounted) return;
                      setDialogState(() => isSubmitting = false);
                      if (res.success) {
                        Navigator.pop(ctx);
                      }
                      ScaffoldMessenger.of(context).showSnackBar(
                        SnackBar(
                          content: Text(res.message),
                          backgroundColor: res.success ? AppConstants.successGreen : AppConstants.errorRed,
                        ),
                      );
                    },
              child: isSubmitting
                  ? const SizedBox(
                      width: 18,
                      height: 18,
                      child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white),
                    )
                  : const Text('Update Password'),
            ),
          ],
        ),
      ),
    );
  }

  void _showChangeMpinDialog() {
    final authState = ref.read(authNotifierProvider);
    final hasExistingMpin = authState.hasMpin;

    final formKey = GlobalKey<FormState>();
    final currentMpinCtrl = TextEditingController();
    final currentPasswordCtrl = TextEditingController();
    final newMpinCtrl = TextEditingController();
    final confirmMpinCtrl = TextEditingController();
    bool verifyWithPassword = !hasExistingMpin;
    bool isSubmitting = false;

    showDialog(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setDialogState) => AlertDialog(
          backgroundColor: context.cardBg,
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(AppConstants.cardRadius)),
          title: Row(
            children: [
              const Icon(Icons.pin_rounded, color: AppConstants.primaryOrange, size: 22),
              const SizedBox(width: 8),
              Text(
                hasExistingMpin ? 'Change 6-Digit MPIN' : 'Set 6-Digit MPIN',
                style: const TextStyle(fontSize: 16, fontWeight: FontWeight.bold),
              ),
            ],
          ),
          content: Form(
            key: formKey,
            child: SingleChildScrollView(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  if (!verifyWithPassword) ...[
                    TextFormField(
                      controller: currentMpinCtrl,
                      keyboardType: TextInputType.number,
                      maxLength: 6,
                      obscureText: true,
                      inputFormatters: [FilteringTextInputFormatter.digitsOnly],
                      decoration: const InputDecoration(
                        labelText: 'Current 6-Digit MPIN *',
                        hintText: 'Enter current MPIN',
                        counterText: '',
                      ),
                      validator: (val) =>
                          (val == null || val.trim().length != 6) ? 'Enter your current 6-digit MPIN' : null,
                    ),
                  ] else ...[
                    TextFormField(
                      controller: currentPasswordCtrl,
                      obscureText: true,
                      decoration: const InputDecoration(
                        labelText: 'Account Password *',
                        hintText: 'Enter account password to verify',
                      ),
                      validator: (val) => (val == null || val.isEmpty) ? 'Enter your password' : null,
                    ),
                  ],
                  if (hasExistingMpin)
                    Align(
                      alignment: Alignment.centerRight,
                      child: TextButton(
                        onPressed: () => setDialogState(() => verifyWithPassword = !verifyWithPassword),
                        child: Text(
                          verifyWithPassword ? 'Verify with Current MPIN instead' : 'Forgot MPIN? Verify with Password',
                          style: const TextStyle(fontSize: 12),
                        ),
                      ),
                    )
                  else
                    const SizedBox(height: 12),
                  TextFormField(
                    controller: newMpinCtrl,
                    keyboardType: TextInputType.number,
                    maxLength: 6,
                    obscureText: true,
                    inputFormatters: [FilteringTextInputFormatter.digitsOnly],
                    decoration: const InputDecoration(
                      labelText: 'New 6-Digit MPIN *',
                      hintText: 'Enter new 6-digit PIN',
                      counterText: '',
                    ),
                    validator: (val) => (val == null || val.trim().length != 6) ? 'MPIN must be exactly 6 digits' : null,
                  ),
                  const SizedBox(height: 12),
                  TextFormField(
                    controller: confirmMpinCtrl,
                    keyboardType: TextInputType.number,
                    maxLength: 6,
                    obscureText: true,
                    inputFormatters: [FilteringTextInputFormatter.digitsOnly],
                    decoration: const InputDecoration(
                      labelText: 'Confirm 6-Digit MPIN *',
                      hintText: 'Re-enter new 6-digit PIN',
                      counterText: '',
                    ),
                    validator: (val) => (val != newMpinCtrl.text.trim()) ? '6-digit MPIN does not match' : null,
                  ),
                ],
              ),
            ),
          ),
          actions: [
            TextButton(onPressed: isSubmitting ? null : () => Navigator.pop(ctx), child: const Text('Cancel')),
            ElevatedButton(
              onPressed: isSubmitting
                  ? null
                  : () async {
                      if (!(formKey.currentState?.validate() ?? false)) return;
                      setDialogState(() => isSubmitting = true);
                      final res = await ref.read(authNotifierProvider.notifier).changeMpin(
                            newMpinCtrl.text.trim(),
                            currentMpin: !verifyWithPassword ? currentMpinCtrl.text.trim() : null,
                            currentPassword: verifyWithPassword ? currentPasswordCtrl.text : null,
                          );
                      if (!mounted) return;
                      setDialogState(() => isSubmitting = false);
                      if (res.success) {
                        Navigator.pop(ctx);
                      }
                      ScaffoldMessenger.of(context).showSnackBar(
                        SnackBar(
                          content: Text(res.message),
                          backgroundColor: res.success ? AppConstants.successGreen : AppConstants.errorRed,
                        ),
                      );
                    },
              child: isSubmitting
                  ? const SizedBox(
                      width: 18,
                      height: 18,
                      child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white),
                    )
                  : const Text('Update MPIN'),
            ),
          ],
        ),
      ),
    );
  }

  Future<void> _exportPersonalData() async {
    try {
      final data = await ref.read(authApiProvider).exportMyData();
      if (!mounted) return;
      final pretty = const JsonEncoder.withIndent('  ').convert(data);
      showDialog(
        context: context,
        builder: (ctx) => AlertDialog(
          backgroundColor: context.cardBg,
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(AppConstants.cardRadius)),
          title: const Text('My Data Export (DPDP Sec. 11)', style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold)),
          content: SizedBox(
            width: double.maxFinite,
            child: SingleChildScrollView(
              child: SelectableText(
                pretty,
                style: const TextStyle(fontFamily: 'monospace', fontSize: 11),
              ),
            ),
          ),
          actions: [
            TextButton(
              onPressed: () {
                Clipboard.setData(ClipboardData(text: pretty));
                ScaffoldMessenger.of(context).showSnackBar(
                  const SnackBar(content: Text('Exported data copied to clipboard.')),
                );
              },
              child: const Text('Copy JSON'),
            ),
            TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('Close')),
          ],
        ),
      );
    } catch (_) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Could not export personal data right now.')),
        );
      }
    }
  }

  void _confirmDeleteAccount() {
    final passCtrl = TextEditingController();
    final confirmCtrl = TextEditingController();
    bool isDeleting = false;

    showDialog(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setDialogState) => AlertDialog(
          backgroundColor: context.cardBg,
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(AppConstants.cardRadius)),
          title: const Row(
            children: [
              Icon(Icons.delete_forever_rounded, color: AppConstants.errorRed, size: 22),
              SizedBox(width: 8),
              Text('Delete Account', style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold, color: AppConstants.errorRed)),
            ],
          ),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                'Under DPDP Act Section 12, your personal profile and device tokens will be permanently anonymized. Statutory GST order history is preserved for 72 months.',
                style: TextStyle(fontSize: 12, color: context.textSecondary, height: 1.4),
              ),
              const SizedBox(height: 12),
              TextField(
                controller: passCtrl,
                obscureText: true,
                decoration: const InputDecoration(labelText: 'Account Password *', hintText: 'Enter password'),
              ),
              const SizedBox(height: 10),
              TextField(
                controller: confirmCtrl,
                decoration: const InputDecoration(labelText: 'Type CONFIRM to proceed *', hintText: 'CONFIRM'),
              ),
            ],
          ),
          actions: [
            TextButton(onPressed: isDeleting ? null : () => Navigator.pop(ctx), child: const Text('Cancel')),
            ElevatedButton(
              style: ElevatedButton.styleFrom(backgroundColor: AppConstants.errorRed),
              onPressed: isDeleting
                  ? null
                  : () async {
                      if (confirmCtrl.text.trim().toUpperCase() != 'CONFIRM' || passCtrl.text.isEmpty) {
                        ScaffoldMessenger.of(context).showSnackBar(
                          const SnackBar(content: Text('Enter password and type CONFIRM to delete account.')),
                        );
                        return;
                      }
                      setDialogState(() => isDeleting = true);
                      try {
                        await ref.read(authApiProvider).deleteAccount(passCtrl.text);
                        if (!mounted) return;
                        Navigator.pop(ctx);
                        await ref.read(authNotifierProvider.notifier).logout();
                        if (mounted) context.go('/login');
                      } catch (_) {
                        if (!mounted) return;
                        setDialogState(() => isDeleting = false);
                        ScaffoldMessenger.of(context).showSnackBar(
                          const SnackBar(
                            content: Text('Verification failed. Could not delete account.'),
                            backgroundColor: AppConstants.errorRed,
                          ),
                        );
                      }
                    },
              child: isDeleting
                  ? const SizedBox(
                      width: 18,
                      height: 18,
                      child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white),
                    )
                  : const Text('Permanently Delete', style: TextStyle(color: Colors.white)),
            ),
          ],
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final authState = ref.watch(authNotifierProvider);
    final name = authState.name ?? 'BeatPilot User';
    final username = authState.username ?? '-';
    final role = authState.role ?? 'executive';
    final businessName = (authState.tenantName != null && authState.tenantName!.isNotEmpty)
        ? authState.tenantName!
        : 'Enterprise Account';
    final phone = (authState.phone != null && authState.phone!.isNotEmpty) ? authState.phone! : 'Not linked';

    return Scaffold(
      backgroundColor: context.surfaceBg,
      appBar: AppBar(
        title: const Text('My Profile & Security'),
        actions: [
          IconButton(
            icon: _isRefreshing
                ? const SizedBox(
                    width: 18,
                    height: 18,
                    child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white),
                  )
                : const Icon(Icons.refresh_rounded),
            onPressed: _isRefreshing ? null : _refreshProfile,
            tooltip: 'Refresh Profile',
          ),
        ],
      ),
      body: SingleChildScrollView(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            // Identity Banner Card
            Card(
              color: context.cardBg,
              child: Padding(
                padding: const EdgeInsets.all(18),
                child: Column(
                  children: [
                    CircleAvatar(
                      radius: 34,
                      backgroundColor: AppConstants.deepBlue,
                      child: Text(
                        name.isNotEmpty ? name[0].toUpperCase() : 'U',
                        style: const TextStyle(fontSize: 28, fontWeight: FontWeight.bold, color: Colors.white),
                      ),
                    ),
                    const SizedBox(height: 12),
                    Text(
                      name,
                      style: TextStyle(fontSize: 20, fontWeight: FontWeight.bold, color: context.textPrimary),
                      textAlign: TextAlign.center,
                    ),
                    const SizedBox(height: 4),
                    Text(
                      '@$username',
                      style: TextStyle(fontSize: 13, color: context.textSecondary),
                    ),
                    const SizedBox(height: 10),
                    Wrap(
                      spacing: 8,
                      runSpacing: 6,
                      alignment: WrapAlignment.center,
                      children: [
                        Container(
                          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                          decoration: BoxDecoration(
                            color: context.softBlue,
                            borderRadius: BorderRadius.circular(AppConstants.chipRadius),
                            border: Border.all(color: context.softBlueBorder),
                          ),
                          child: Text(
                            _roleLabel(role),
                            style: TextStyle(fontSize: 11, fontWeight: FontWeight.bold, color: context.softBlueText),
                          ),
                        ),
                        Container(
                          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                          decoration: BoxDecoration(
                            color: context.softOrange,
                            borderRadius: BorderRadius.circular(AppConstants.chipRadius),
                            border: Border.all(color: context.softOrangeBorder),
                          ),
                          child: Text(
                            businessName,
                            style: TextStyle(fontSize: 11, fontWeight: FontWeight.bold, color: context.softOrangeText),
                          ),
                        ),
                      ],
                    ),
                    const Divider(height: 28),
                    _infoRow(context, Icons.business_rounded, 'Business / Distributor', businessName),
                    const SizedBox(height: 10),
                    _infoRow(context, Icons.phone_outlined, 'Registered Phone', phone),
                  ],
                ),
              ),
            ),
            const SizedBox(height: 20),

            // Security & Credentials Section
            Text(
              'AUTHENTICATION & SECURITY',
              style: TextStyle(
                fontSize: 11,
                fontWeight: FontWeight.bold,
                letterSpacing: 0.8,
                color: context.textSecondary,
              ),
            ),
            const SizedBox(height: 10),
            Card(
              color: context.cardBg,
              child: Column(
                children: [
                  ListTile(
                    leading: Container(
                      padding: const EdgeInsets.all(8),
                      decoration: BoxDecoration(
                        color: AppConstants.royalBlue.withOpacity(0.12),
                        borderRadius: BorderRadius.circular(10),
                      ),
                      child: const Icon(Icons.lock_reset_rounded, color: AppConstants.royalBlue, size: 22),
                    ),
                    title: Text('Change Password', style: TextStyle(fontWeight: FontWeight.w600, color: context.textPrimary)),
                    subtitle: Text('Verify current password & set a new one', style: TextStyle(fontSize: 12, color: context.textSecondary)),
                    trailing: const Icon(Icons.chevron_right_rounded),
                    onTap: _showChangePasswordDialog,
                  ),
                  const Divider(height: 1),
                  ListTile(
                    leading: Container(
                      padding: const EdgeInsets.all(8),
                      decoration: BoxDecoration(
                        color: AppConstants.primaryOrange.withOpacity(0.12),
                        borderRadius: BorderRadius.circular(10),
                      ),
                      child: const Icon(Icons.pin_rounded, color: AppConstants.primaryOrange, size: 22),
                    ),
                    title: Text(
                      authState.hasMpin ? 'Change 6-Digit MPIN' : 'Set 6-Digit MPIN',
                      style: TextStyle(fontWeight: FontWeight.w600, color: context.textPrimary),
                    ),
                    subtitle: Text(
                      'Protected by 2/min limit & 3-strike account lock',
                      style: TextStyle(fontSize: 12, color: context.textSecondary),
                    ),
                    trailing: const Icon(Icons.chevron_right_rounded),
                    onTap: _showChangeMpinDialog,
                  ),
                ],
              ),
            ),
            const SizedBox(height: 20),

            // Privacy & DPDP Rights Section
            Text(
              'PRIVACY & DPDP DATA RIGHTS',
              style: TextStyle(
                fontSize: 11,
                fontWeight: FontWeight.bold,
                letterSpacing: 0.8,
                color: context.textSecondary,
              ),
            ),
            const SizedBox(height: 10),
            Card(
              color: context.cardBg,
              child: Column(
                children: [
                  ListTile(
                    leading: Container(
                      padding: const EdgeInsets.all(8),
                      decoration: BoxDecoration(
                        color: AppConstants.successGreen.withOpacity(0.12),
                        borderRadius: BorderRadius.circular(10),
                      ),
                      child: const Icon(Icons.download_rounded, color: AppConstants.successGreen, size: 22),
                    ),
                    title: Text('Export My Personal Data', style: TextStyle(fontWeight: FontWeight.w600, color: context.textPrimary)),
                    subtitle: Text('DPDP Act Section 11 data access copy', style: TextStyle(fontSize: 12, color: context.textSecondary)),
                    trailing: const Icon(Icons.chevron_right_rounded),
                    onTap: _exportPersonalData,
                  ),
                  const Divider(height: 1),
                  ListTile(
                    leading: Container(
                      padding: const EdgeInsets.all(8),
                      decoration: BoxDecoration(
                        color: AppConstants.errorRed.withOpacity(0.12),
                        borderRadius: BorderRadius.circular(10),
                      ),
                      child: const Icon(Icons.delete_outline_rounded, color: AppConstants.errorRed, size: 22),
                    ),
                    title: const Text('Request Account Deletion', style: TextStyle(fontWeight: FontWeight.w600, color: AppConstants.errorRed)),
                    subtitle: Text('DPDP Section 12 profile erasure', style: TextStyle(fontSize: 12, color: context.textSecondary)),
                    trailing: const Icon(Icons.chevron_right_rounded, color: AppConstants.errorRed),
                    onTap: _confirmDeleteAccount,
                  ),
                ],
              ),
            ),
            const SizedBox(height: 24),
          ],
        ),
      ),
    );
  }

  Widget _infoRow(BuildContext context, IconData icon, String label, String value) {
    return Row(
      children: [
        Icon(icon, size: 18, color: context.textSecondary),
        const SizedBox(width: 10),
        Text(
          '$label:',
          style: TextStyle(fontSize: 12, color: context.textSecondary),
        ),
        const SizedBox(width: 8),
        Expanded(
          child: Text(
            value,
            textAlign: TextAlign.right,
            style: TextStyle(fontSize: 13, fontWeight: FontWeight.w600, color: context.textPrimary),
          ),
        ),
      ],
    );
  }
}
