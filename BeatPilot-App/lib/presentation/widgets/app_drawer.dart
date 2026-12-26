import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import '../../core/constants/app_constants.dart';
import '../providers/auth_provider.dart';

class AppDrawer extends ConsumerWidget {
  const AppDrawer({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final authState = ref.watch(authNotifierProvider);
    final role = authState.role ?? 'executive';
    final name = authState.name ?? 'BeatPilot User';
    final username = authState.username ?? '';
    final isManagerOrAdmin = ['super_admin', 'admin', 'manager'].contains(role);

    String roleDisplay;
    Color roleBadgeBg;
    Color roleBadgeText;

    switch (role) {
      case 'super_admin':
        roleDisplay = 'Super Admin';
        roleBadgeBg = context.softRed;
        roleBadgeText = context.softRedText;
        break;
      case 'admin':
        roleDisplay = 'Head Office Admin';
        roleBadgeBg = context.softBlue;
        roleBadgeText = context.softBlueText;
        break;
      case 'manager':
        roleDisplay = 'Distributor Admin';
        roleBadgeBg = context.softGreen;
        roleBadgeText = context.softGreenText;
        break;
      default:
        roleDisplay = 'Booking Executive';
        roleBadgeBg = context.softOrange;
        roleBadgeText = context.softOrangeText;
    }

    return Drawer(
      backgroundColor: context.cardBg,
      child: SafeArea(
        child: Column(
          children: [
            // User Profile Header
            Container(
              width: double.infinity,
              padding: const EdgeInsets.all(20),
              decoration: BoxDecoration(
                color: context.isDark ? AppConstants.surfaceDark : AppConstants.softBlueTint,
                border: Border(
                  bottom: BorderSide(
                    color: context.isDark ? AppConstants.borderDark : AppConstants.borderLight,
                  ),
                ),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  CircleAvatar(
                    radius: 28,
                    backgroundColor: AppConstants.deepBlue,
                    child: Text(
                      name.isNotEmpty ? name[0].toUpperCase() : 'U',
                      style: const TextStyle(fontSize: 22, fontWeight: FontWeight.bold, color: Colors.white),
                    ),
                  ),
                  const SizedBox(height: 12),
                  Text(
                    name,
                    style: TextStyle(
                      fontSize: 18,
                      fontWeight: FontWeight.bold,
                      color: context.textPrimary,
                    ),
                  ),
                  if (username.isNotEmpty) ...[
                    const SizedBox(height: 2),
                    Text(
                      '@$username',
                      style: TextStyle(fontSize: 13, color: context.textSecondary),
                    ),
                  ],
                  const SizedBox(height: 10),
                  Container(
                    padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                    decoration: BoxDecoration(
                      color: roleBadgeBg,
                      borderRadius: BorderRadius.circular(12),
                    ),
                    child: Text(
                      roleDisplay,
                      style: TextStyle(
                        fontSize: 11,
                        fontWeight: FontWeight.bold,
                        color: roleBadgeText,
                      ),
                    ),
                  ),
                ],
              ),
            ),

            // Navigation Options
            Expanded(
              child: ListView(
                padding: const EdgeInsets.symmetric(vertical: 8),
                children: [
                  // Role-based home link
                  ListTile(
                    leading: const Icon(Icons.dashboard_rounded, color: AppConstants.royalBlue),
                    title: Text('Dashboard', style: TextStyle(color: context.textPrimary, fontWeight: FontWeight.w600)),
                    onTap: () {
                      Navigator.pop(context);
                      if (role == 'super_admin' || role == 'admin') {
                        context.go('/admin');
                      } else if (role == 'manager') {
                        context.go('/manager');
                      } else {
                        context.go('/executive');
                      }
                    },
                  ),

                  // Booking menu
                  ListTile(
                    leading: const Icon(Icons.shopping_bag_outlined, color: AppConstants.primaryOrange),
                    title: Text('New Booking', style: TextStyle(color: context.textPrimary, fontWeight: FontWeight.w600)),
                    onTap: () {
                      Navigator.pop(context);
                      context.push('/executive/new/party');
                    },
                  ),
                  ListTile(
                    leading: const Icon(Icons.history_rounded, color: AppConstants.textSecondary),
                    title: Text('Order History', style: TextStyle(color: context.textPrimary)),
                    onTap: () {
                      Navigator.pop(context);
                      context.push('/executive/history');
                    },
                  ),

                  const Divider(),

                  // Master Data Management (For Admin & Vendor Manager)
                  if (isManagerOrAdmin) ...[
                    Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 6),
                      child: Text(
                        'MASTER DATA MANAGEMENT',
                        style: TextStyle(
                          fontSize: 11,
                          fontWeight: FontWeight.bold,
                          letterSpacing: 0.8,
                          color: context.textSecondary,
                        ),
                      ),
                    ),
                    ListTile(
                      leading: const Icon(Icons.tune_rounded, color: AppConstants.royalBlue),
                      title: Text('Setup Beats & Areas', style: TextStyle(color: context.textPrimary)),
                      subtitle: Text('Add route beats and sub-areas', style: TextStyle(fontSize: 11, color: context.textSecondary)),
                      onTap: () {
                        Navigator.pop(context);
                        context.push('/master/beats');
                      },
                    ),
                    ListTile(
                      leading: const Icon(Icons.category_outlined, color: Color(0xFF7C3AED)),
                      title: Text('Manage Categories', style: TextStyle(color: context.textPrimary)),
                      subtitle: Text('Organize products by category', style: TextStyle(fontSize: 11, color: context.textSecondary)),
                      onTap: () {
                        Navigator.pop(context);
                        context.push('/master/categories');
                      },
                    ),
                    ListTile(
                      leading: const Icon(Icons.inventory_2_outlined, color: AppConstants.primaryOrange),
                      title: Text('Manage Products', style: TextStyle(color: context.textPrimary)),
                      subtitle: Text('Add catalog items and units', style: TextStyle(fontSize: 11, color: context.textSecondary)),
                      onTap: () {
                        Navigator.pop(context);
                        context.push('/master/products');
                      },
                    ),
                    ListTile(
                      leading: const Icon(Icons.storefront_rounded, color: Color(0xFF16A34A)),
                      title: Text('Manage Retailers / Parties', style: TextStyle(color: context.textPrimary)),
                      subtitle: Text('Add shops and contact details', style: TextStyle(fontSize: 11, color: context.textSecondary)),
                      onTap: () {
                        Navigator.pop(context);
                        context.push('/master/parties');
                      },
                    ),
                    ListTile(
                      leading: const Icon(Icons.badge_outlined, color: Color(0xFF2563EB)),
                      title: Text('Manage Executives', style: TextStyle(color: context.textPrimary)),
                      subtitle: Text('Create field booking staff login', style: TextStyle(fontSize: 11, color: context.textSecondary)),
                      onTap: () {
                        Navigator.pop(context);
                        context.push('/master/executives');
                      },
                    ),
                    const Divider(),
                  ],

                  // Sync Center
                  ListTile(
                    leading: const Icon(Icons.sync_rounded, color: AppConstants.royalBlue),
                    title: Text('Sync Center', style: TextStyle(color: context.textPrimary)),
                    onTap: () {
                      Navigator.pop(context);
                      context.push('/sync-center');
                    },
                  ),
                ],
              ),
            ),

            // Change MPIN, Logout & Version Footer
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
              decoration: BoxDecoration(
                border: Border(
                  top: BorderSide(
                    color: context.isDark ? AppConstants.borderDark : AppConstants.borderLight,
                  ),
                ),
              ),
              child: Column(
                children: [
                  ListTile(
                    leading: const Icon(Icons.pin_rounded, color: AppConstants.primaryOrange),
                    title: Text(
                      'Change 6-Digit MPIN',
                      style: TextStyle(
                        color: context.textPrimary,
                        fontWeight: FontWeight.w600,
                        fontSize: 14,
                      ),
                    ),
                    onTap: () {
                      Navigator.pop(context);
                      _showChangeMpinDialog(context, ref);
                    },
                  ),
                  ListTile(
                    leading: const Icon(Icons.logout_rounded, color: AppConstants.errorRed),
                    title: const Text(
                      'Logout',
                      style: TextStyle(
                        color: AppConstants.errorRed,
                        fontWeight: FontWeight.bold,
                        fontSize: 15,
                      ),
                    ),
                    onTap: () async {
                      Navigator.pop(context);
                      await ref.read(authNotifierProvider.notifier).logout();
                      if (context.mounted) {
                        context.go('/login');
                      }
                    },
                  ),
                  Text(
                    'BeatPilot v${AppConstants.appVersion}',
                    style: TextStyle(fontSize: 11, color: context.textSecondary),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  void _showChangeMpinDialog(BuildContext context, WidgetRef ref) {
    final formKey = GlobalKey<FormState>();
    final newMpinCtrl = TextEditingController();
    final confirmMpinCtrl = TextEditingController();

    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(AppConstants.cardRadius)),
        title: const Row(
          children: [
            Icon(Icons.pin_rounded, color: AppConstants.primaryOrange, size: 22),
            SizedBox(width: 8),
            Text('Change 6-Digit MPIN', style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold)),
          ],
        ),
        content: Form(
          key: formKey,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              TextFormField(
                controller: newMpinCtrl,
                keyboardType: TextInputType.number,
                maxLength: 6,
                obscureText: true,
                decoration: const InputDecoration(
                  labelText: 'New 6-Digit MPIN *',
                  hintText: '••••••',
                  counterText: '',
                ),
                validator: (val) {
                  if (val == null || val.trim().length != 6) {
                    return 'MPIN must be exactly 6 digits';
                  }
                  return null;
                },
              ),
              const SizedBox(height: 12),
              TextFormField(
                controller: confirmMpinCtrl,
                keyboardType: TextInputType.number,
                maxLength: 6,
                obscureText: true,
                decoration: const InputDecoration(
                  labelText: 'Confirm 6-Digit MPIN *',
                  hintText: '••••••',
                  counterText: '',
                ),
                validator: (val) {
                  if (val != newMpinCtrl.text.trim()) {
                    return '6-digit MPIN does not match';
                  }
                  return null;
                },
              ),
            ],
          ),
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('Cancel')),
          ElevatedButton(
            onPressed: () async {
              if (!(formKey.currentState?.validate() ?? false)) return;
              Navigator.pop(ctx);
              final res = await ref.read(authNotifierProvider.notifier).changeMpin(newMpinCtrl.text.trim());
              if (context.mounted) {
                ScaffoldMessenger.of(context).showSnackBar(
                  SnackBar(
                    content: Text(res.message),
                    backgroundColor: res.success ? AppConstants.successGreen : AppConstants.errorRed,
                  ),
                );
              }
            },
            child: const Text('Update MPIN'),
          ),
        ],
      ),
    );
  }
}
