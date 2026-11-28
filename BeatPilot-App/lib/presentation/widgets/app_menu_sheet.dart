import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import '../../core/constants/app_constants.dart';
import '../providers/auth_provider.dart';

class AppMenuSheet extends ConsumerWidget {
  const AppMenuSheet({super.key});

  static Future<void> show(BuildContext context) {
    HapticFeedback.lightImpact();
    return showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (ctx) => const AppMenuSheet(),
    );
  }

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

    return Container(
      constraints: BoxConstraints(
        maxHeight: MediaQuery.of(context).size.height * 0.88,
      ),
      decoration: BoxDecoration(
        color: context.cardBg,
        borderRadius: const BorderRadius.vertical(top: Radius.circular(24)),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withOpacity(0.18),
            blurRadius: 20,
            offset: const Offset(0, -4),
          ),
        ],
      ),
      child: SafeArea(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            // Drag handle pill
            Center(
              child: Container(
                margin: const EdgeInsets.only(top: 12, bottom: 8),
                width: 40,
                height: 4,
                decoration: BoxDecoration(
                  color: context.isDark ? Colors.white24 : Colors.black12,
                  borderRadius: BorderRadius.circular(2),
                ),
              ),
            ),

            // Profile Header
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 14),
              decoration: BoxDecoration(
                border: Border(
                  bottom: BorderSide(
                    color: context.cardBorder,
                  ),
                ),
              ),
              child: Row(
                children: [
                  CircleAvatar(
                    radius: 26,
                    backgroundColor: AppConstants.deepBlue,
                    child: Text(
                      name.isNotEmpty ? name[0].toUpperCase() : 'U',
                      style: const TextStyle(fontSize: 20, fontWeight: FontWeight.bold, color: Colors.white),
                    ),
                  ),
                  const SizedBox(width: 14),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          name,
                          style: TextStyle(
                            fontSize: 17,
                            fontWeight: FontWeight.bold,
                            color: context.textPrimary,
                          ),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                        ),
                        if (username.isNotEmpty)
                          Text(
                            '@$username',
                            style: TextStyle(fontSize: 12, color: context.textSecondary),
                          ),
                        const SizedBox(height: 4),
                        Container(
                          padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
                          decoration: BoxDecoration(
                            color: roleBadgeBg,
                            borderRadius: BorderRadius.circular(10),
                          ),
                          child: Text(
                            roleDisplay,
                            style: TextStyle(
                              fontSize: 10,
                              fontWeight: FontWeight.bold,
                              color: roleBadgeText,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                  IconButton(
                    icon: Icon(Icons.close_rounded, color: context.textSecondary),
                    onPressed: () => Navigator.pop(context),
                  ),
                ],
              ),
            ),

            // Scrollable Menu Content
            Flexible(
              child: ListView(
                shrinkWrap: true,
                padding: const EdgeInsets.symmetric(vertical: 8),
                children: [
                  // Core Navigation Options
                  _buildMenuTile(
                    context: context,
                    icon: Icons.dashboard_rounded,
                    iconColor: AppConstants.royalBlue,
                    title: 'Dashboard',
                    subtitle: 'Home overview & stats',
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
                  _buildMenuTile(
                    context: context,
                    icon: Icons.add_shopping_cart_rounded,
                    iconColor: AppConstants.primaryOrange,
                    title: 'New Booking',
                    subtitle: 'Select retailer & book order',
                    onTap: () {
                      Navigator.pop(context);
                      context.push('/executive/new/party');
                    },
                  ),
                  _buildMenuTile(
                    context: context,
                    icon: Icons.receipt_long_rounded,
                    iconColor: const Color(0xFF0D9488),
                    title: 'Order History',
                    subtitle: 'View today & past orders',
                    onTap: () {
                      Navigator.pop(context);
                      context.push('/executive/history');
                    },
                  ),
                  _buildMenuTile(
                    context: context,
                    icon: Icons.sync_rounded,
                    iconColor: AppConstants.royalBlue,
                    title: 'Sync Center',
                    subtitle: 'Offline queue & cloud sync',
                    onTap: () {
                      Navigator.pop(context);
                      context.push('/sync-center');
                    },
                  ),

                  // Master Data Management (for Admins / Managers)
                  if (isManagerOrAdmin) ...[
                    const Divider(height: 24),
                    Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 6),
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
                    _buildMenuTile(
                      context: context,
                      icon: Icons.tune_rounded,
                      iconColor: AppConstants.royalBlue,
                      title: 'Setup Beats & Areas',
                      subtitle: 'Add route beats and sub-areas',
                      onTap: () {
                        Navigator.pop(context);
                        context.push('/master/beats');
                      },
                    ),
                    _buildMenuTile(
                      context: context,
                      icon: Icons.inventory_2_outlined,
                      iconColor: AppConstants.primaryOrange,
                      title: 'Manage Products',
                      subtitle: 'Add catalog items, prices & units',
                      onTap: () {
                        Navigator.pop(context);
                        context.push('/master/products');
                      },
                    ),
                    _buildMenuTile(
                      context: context,
                      icon: Icons.storefront_rounded,
                      iconColor: const Color(0xFF16A34A),
                      title: 'Manage Retailers / Parties',
                      subtitle: 'Add shops, GST & phone details',
                      onTap: () {
                        Navigator.pop(context);
                        context.push('/master/parties');
                      },
                    ),
                    _buildMenuTile(
                      context: context,
                      icon: Icons.badge_outlined,
                      iconColor: const Color(0xFF2563EB),
                      title: 'Manage Executives',
                      subtitle: 'Field booking staff logins',
                      onTap: () {
                        Navigator.pop(context);
                        context.push('/master/executives');
                      },
                    ),
                  ],

                  const Divider(height: 24),

                  // Security & Preferences
                  _buildMenuTile(
                    context: context,
                    icon: Icons.pin_rounded,
                    iconColor: AppConstants.primaryOrange,
                    title: 'Change 6-Digit MPIN',
                    subtitle: 'Update your quick login PIN',
                    onTap: () {
                      Navigator.pop(context);
                      _showChangeMpinDialog(context, ref);
                    },
                  ),
                  _buildMenuTile(
                    context: context,
                    icon: Icons.shield_outlined,
                    iconColor: AppConstants.royalBlue,
                    title: 'Privacy & DPDP Notice',
                    subtitle: 'India DPDP Act 2023 compliance',
                    onTap: () {
                      Navigator.pop(context);
                      _showPrivacyNotice(context);
                    },
                  ),

                  const Divider(height: 24),

                  // Logout
                  ListTile(
                    contentPadding: const EdgeInsets.symmetric(horizontal: 20, vertical: 2),
                    leading: Container(
                      padding: const EdgeInsets.all(8),
                      decoration: BoxDecoration(
                        color: AppConstants.errorRed.withOpacity(0.12),
                        borderRadius: BorderRadius.circular(10),
                      ),
                      child: const Icon(Icons.logout_rounded, color: AppConstants.errorRed, size: 22),
                    ),
                    title: const Text(
                      'Logout',
                      style: TextStyle(
                        color: AppConstants.errorRed,
                        fontWeight: FontWeight.bold,
                        fontSize: 15,
                      ),
                    ),
                    subtitle: Text(
                      'Sign out of this device',
                      style: TextStyle(fontSize: 12, color: context.textSecondary),
                    ),
                    onTap: () {
                      Navigator.pop(context);
                      _confirmLogout(context, ref);
                    },
                  ),

                  const SizedBox(height: 12),
                  Center(
                    child: Text(
                      'BeatPilot v${AppConstants.appVersion} • Field Operations',
                      style: TextStyle(fontSize: 11, color: context.textSecondary),
                    ),
                  ),
                  const SizedBox(height: 8),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildMenuTile({
    required BuildContext context,
    required IconData icon,
    required Color iconColor,
    required String title,
    required String subtitle,
    required VoidCallback onTap,
  }) {
    return ListTile(
      contentPadding: const EdgeInsets.symmetric(horizontal: 20, vertical: 2),
      leading: Container(
        padding: const EdgeInsets.all(8),
        decoration: BoxDecoration(
          color: iconColor.withOpacity(0.12),
          borderRadius: BorderRadius.circular(10),
        ),
        child: Icon(icon, color: iconColor, size: 22),
      ),
      title: Text(
        title,
        style: TextStyle(
          color: context.textPrimary,
          fontWeight: FontWeight.w600,
          fontSize: 15,
        ),
      ),
      subtitle: Text(
        subtitle,
        style: TextStyle(fontSize: 12, color: context.textSecondary),
      ),
      trailing: Icon(Icons.chevron_right_rounded, size: 20, color: context.textSecondary),
      onTap: onTap,
    );
  }

  void _showChangeMpinDialog(BuildContext context, WidgetRef ref) {
    final formKey = GlobalKey<FormState>();
    final newMpinCtrl = TextEditingController();
    final confirmMpinCtrl = TextEditingController();

    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: context.cardBg,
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
                inputFormatters: [FilteringTextInputFormatter.digitsOnly],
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
                inputFormatters: [FilteringTextInputFormatter.digitsOnly],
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
              final ok = await ref.read(authNotifierProvider.notifier).changeMpin(newMpinCtrl.text.trim());
              if (context.mounted) {
                ScaffoldMessenger.of(context).showSnackBar(
                  SnackBar(
                    content: Text(ok ? '6-Digit MPIN updated successfully!' : 'Failed to update MPIN.'),
                    backgroundColor: ok ? AppConstants.successGreen : AppConstants.errorRed,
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

  void _showPrivacyNotice(BuildContext context) {
    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: context.cardBg,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(AppConstants.cardRadius)),
        title: const Row(
          children: [
            Icon(Icons.shield_outlined, color: AppConstants.royalBlue, size: 22),
            SizedBox(width: 8),
            Text('Privacy & DPDP Notice', style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold)),
          ],
        ),
        content: SingleChildScrollView(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(
                'BeatPilot complies with India\'s Digital Personal Data Protection Act, 2023 (DPDP Act) and Google Play user data safety guidelines.',
                style: TextStyle(fontSize: 12, height: 1.4, color: context.textSecondary),
              ),
              const SizedBox(height: 10),
              Text(
                '• Purpose: Field sales order booking, route management, and offline sync.\n'
                '• Data Collected: Name, phone number, retailer shop details, device identifier.\n'
                '• Security: AES-256 / SQLCipher encrypted storage, TLS 1.3 transit encryption.\n'
                '• Data Rights: Right to access, export, and account deletion under Section 12.\n'
                '• Statutory Retention: 72 months for sales invoices under Indian GST regulations.',
                style: TextStyle(fontSize: 11, height: 1.4, color: context.textPrimary),
              ),
            ],
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: const Text('Close'),
          ),
        ],
      ),
    );
  }

  void _confirmLogout(BuildContext context, WidgetRef ref) {
    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: context.cardBg,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(AppConstants.cardRadius)),
        title: const Text('Confirm Logout'),
        content: const Text('Are you sure you want to log out of BeatPilot? Any unsynced orders will remain safely stored on this device.'),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: const Text('Cancel'),
          ),
          ElevatedButton(
            style: ElevatedButton.styleFrom(backgroundColor: AppConstants.errorRed),
            onPressed: () async {
              Navigator.pop(ctx);
              await ref.read(authNotifierProvider.notifier).logout();
              if (context.mounted) {
                context.go('/login');
              }
            },
            child: const Text('Logout', style: TextStyle(color: Colors.white, fontWeight: FontWeight.bold)),
          ),
        ],
      ),
    );
  }
}
