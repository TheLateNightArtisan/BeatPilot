import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import '../../core/constants/app_constants.dart';
import '../providers/auth_provider.dart';
import 'app_menu_sheet.dart';

class AppBottomNavBar extends ConsumerWidget {
  final int currentIndex;

  const AppBottomNavBar({
    super.key,
    required this.currentIndex,
  });

  void _handleNavigation(BuildContext context, WidgetRef ref, int targetIndex) {
    HapticFeedback.selectionClick();

    if (targetIndex == 4) {
      // Menu bottom sheet
      AppMenuSheet.show(context);
      return;
    }

    if (targetIndex == currentIndex) return;

    final authState = ref.read(authNotifierProvider);
    final role = authState.role ?? 'executive';

    switch (targetIndex) {
      case 0:
        if (role == 'super_admin' || role == 'admin') {
          context.go('/admin');
        } else if (role == 'manager') {
          context.go('/manager');
        } else {
          context.go('/executive');
        }
        break;
      case 1:
        context.push('/executive/new/party');
        break;
      case 2:
        context.push('/executive/history');
        break;
      case 3:
        context.push('/sync-center');
        break;
    }
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    return Container(
      decoration: BoxDecoration(
        color: context.cardBg,
        border: Border(
          top: BorderSide(
            color: context.cardBorder,
            width: 1,
          ),
        ),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withOpacity(context.isDark ? 0.35 : 0.06),
            blurRadius: 10,
            offset: const Offset(0, -3),
          ),
        ],
      ),
      child: SafeArea(
        top: false,
        child: ConstrainedBox(
          constraints: const BoxConstraints(minHeight: 62),
          child: Row(
            mainAxisAlignment: MainAxisAlignment.spaceAround,
            children: [
              _buildNavItem(
                context: context,
                ref: ref,
                index: 0,
                icon: Icons.dashboard_rounded,
                label: 'Home',
                isSelected: currentIndex == 0,
              ),
              _buildCenterActionButton(
                context: context,
                ref: ref,
                isSelected: currentIndex == 1,
              ),
              _buildNavItem(
                context: context,
                ref: ref,
                index: 2,
                icon: Icons.receipt_long_rounded,
                label: 'Orders',
                isSelected: currentIndex == 2,
              ),
              _buildNavItem(
                context: context,
                ref: ref,
                index: 3,
                icon: Icons.sync_rounded,
                label: 'Sync',
                isSelected: currentIndex == 3,
              ),
              _buildNavItem(
                context: context,
                ref: ref,
                index: 4,
                icon: Icons.menu_rounded,
                label: 'Menu',
                isSelected: currentIndex == 4,
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildNavItem({
    required BuildContext context,
    required WidgetRef ref,
    required int index,
    required IconData icon,
    required String label,
    required bool isSelected,
  }) {
    final activeColor = context.isDark ? const Color(0xFF60A5FA) : AppConstants.royalBlue;
    final inactiveColor = context.textSecondary;

    return Expanded(
      child: InkWell(
        onTap: () => _handleNavigation(context, ref, index),
        borderRadius: BorderRadius.circular(12),
        splashColor: activeColor.withOpacity(0.1),
        highlightColor: Colors.transparent,
        child: Padding(
          padding: const EdgeInsets.symmetric(vertical: 6),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              AnimatedContainer(
                duration: const Duration(milliseconds: 200),
                padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 4),
                decoration: BoxDecoration(
                  color: isSelected ? activeColor.withOpacity(0.14) : Colors.transparent,
                  borderRadius: BorderRadius.circular(16),
                ),
                child: Icon(
                  icon,
                  size: 22,
                  color: isSelected ? activeColor : inactiveColor,
                ),
              ),
              const SizedBox(height: 2),
              Flexible(
                child: Text(
                  label,
                  style: TextStyle(
                    fontSize: 11,
                    fontWeight: isSelected ? FontWeight.bold : FontWeight.w500,
                    color: isSelected ? activeColor : inactiveColor,
                  ),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildCenterActionButton({
    required BuildContext context,
    required WidgetRef ref,
    required bool isSelected,
  }) {
    return Expanded(
      child: InkWell(
        onTap: () => _handleNavigation(context, ref, 1),
        borderRadius: BorderRadius.circular(12),
        splashColor: AppConstants.primaryOrange.withOpacity(0.2),
        highlightColor: Colors.transparent,
        child: Padding(
          padding: const EdgeInsets.symmetric(vertical: 4),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 6),
                decoration: BoxDecoration(
                  gradient: const LinearGradient(
                    colors: [Color(0xFFFF8A00), AppConstants.primaryOrange],
                    begin: Alignment.topLeft,
                    end: Alignment.bottomRight,
                  ),
                  borderRadius: BorderRadius.circular(20),
                  boxShadow: [
                    BoxShadow(
                      color: AppConstants.primaryOrange.withOpacity(0.4),
                      blurRadius: 8,
                      offset: const Offset(0, 2),
                    ),
                  ],
                ),
                child: const Icon(
                  Icons.add_shopping_cart_rounded,
                  size: 20,
                  color: Colors.white,
                ),
              ),
              const SizedBox(height: 2),
              const Flexible(
                child: Text(
                  'New Order',
                  style: TextStyle(
                    fontSize: 11,
                    fontWeight: FontWeight.bold,
                    color: AppConstants.primaryOrange,
                  ),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
