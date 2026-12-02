import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import '../../core/constants/app_constants.dart';
import '../providers/auth_provider.dart';
import '../router/app_router.dart';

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
    final businessName = authState.tenantName;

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
        maxHeight: MediaQuery.of(context).size.height * 0.80,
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

            // Profile Identity Header
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 14),
              decoration: BoxDecoration(
                border: Border(
                  bottom: BorderSide(color: context.cardBorder),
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
                            businessName != null && businessName.isNotEmpty
                                ? '@$username • $businessName'
                                : '@$username',
                            style: TextStyle(fontSize: 12, color: context.textSecondary),
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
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

            // Focused Menu Options: Profile, Policy, Logout
            Flexible(
              child: ListView(
                shrinkWrap: true,
                padding: const EdgeInsets.symmetric(vertical: 10),
                children: [
                  _buildMenuTile(
                    context: context,
                    icon: Icons.person_outline_rounded,
                    iconColor: AppConstants.deepBlue,
                    title: 'Profile & Security',
                    subtitle: 'Account info, Change Password & MPIN',
                    onTap: () {
                      Navigator.pop(context);
                      context.push('/profile');
                    },
                  ),
                  _buildMenuTile(
                    context: context,
                    icon: Icons.shield_outlined,
                    iconColor: AppConstants.royalBlue,
                    title: 'Privacy Policy & DPDP Notice',
                    subtitle: 'India DPDP Act 2023 compliance & rights',
                    onTap: () {
                      final navContext = rootNavigatorKey.currentContext ?? context;
                      Navigator.pop(context);
                      _showPrivacyNotice(navContext);
                    },
                  ),
                  const Divider(height: 20),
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
                      final authNotifier = ref.read(authNotifierProvider.notifier);
                      final navContext = rootNavigatorKey.currentContext ?? context;
                      Navigator.pop(context);
                      _confirmLogout(navContext, authNotifier);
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
            onPressed: () {
              Navigator.pop(ctx);
              appRouter.push('/profile');
            },
            child: const Text('Manage Data Rights'),
          ),
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: const Text('Close'),
          ),
        ],
      ),
    );
  }

  void _confirmLogout(BuildContext context, AuthNotifier authNotifier) {
    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: context.cardBg,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(AppConstants.cardRadius)),
        title: const Text('Confirm Logout'),
        content: const Text(
            'Are you sure you want to log out of BeatPilot? Any unsynced orders will remain safely stored on this device.'),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: const Text('Cancel'),
          ),
          ElevatedButton(
            style: ElevatedButton.styleFrom(backgroundColor: AppConstants.errorRed),
            onPressed: () async {
              Navigator.pop(ctx);
              await authNotifier.logout();
              appRouter.go('/login');
            },
            child: const Text('Logout', style: TextStyle(color: Colors.white, fontWeight: FontWeight.bold)),
          ),
        ],
      ),
    );
  }
}
