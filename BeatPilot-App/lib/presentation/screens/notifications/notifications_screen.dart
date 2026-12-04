import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart';
import '../../../core/constants/app_constants.dart';
import '../../providers/notification_provider.dart';

class NotificationsScreen extends ConsumerStatefulWidget {
  const NotificationsScreen({super.key});

  @override
  ConsumerState<NotificationsScreen> createState() => _NotificationsScreenState();
}

class _NotificationsScreenState extends ConsumerState<NotificationsScreen> {
  @override
  void initState() {
    super.initState();
    Future.microtask(() => ref.read(notificationsProvider.notifier).loadNotifications());
  }

  String _formatTimestamp(String? iso) {
    if (iso == null || iso.isEmpty) return '';
    final dt = DateTime.tryParse(iso)?.toLocal();
    if (dt == null) return '';
    return DateFormat('dd MMM, hh:mm a').format(dt);
  }

  void _showNotificationDetail(Map<String, dynamic> n) {
    final id = n['id']?.toString() ?? '';
    if (id.isNotEmpty) {
      ref.read(notificationsProvider.notifier).markRead(id);
    }

    final type = n['type']?.toString() ?? '';
    if (type == 'booking.quarantined') {
      context.push('/bookings/quarantined');
      return;
    }
    final isCancelled = type == 'booking.cancelled';
    final title = n['title']?.toString() ?? 'Alert';
    final body = n['body']?.toString() ?? '';
    final date = _formatTimestamp(n['created_at']?.toString());

    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(AppConstants.cardRadius)),
        title: Row(
          children: [
            Icon(
              isCancelled ? Icons.cancel_rounded : Icons.shopping_bag_rounded,
              color: isCancelled ? AppConstants.errorRed : AppConstants.successGreen,
            ),
            const SizedBox(width: 10),
            Expanded(
              child: Text(title, style: const TextStyle(fontSize: 16, fontWeight: FontWeight.bold)),
            ),
          ],
        ),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(body, style: const TextStyle(fontSize: 14, height: 1.4)),
            if (date.isNotEmpty) ...[
              const SizedBox(height: 12),
              Text(date, style: TextStyle(fontSize: 12, color: context.textSecondary)),
            ],
          ],
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('Close')),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final notifState = ref.watch(notificationsProvider);
    final items = notifState.items;

    return Scaffold(
      backgroundColor: context.surfaceBg,
      appBar: AppBar(
        title: const Text('Notifications'),
        actions: [
          if (notifState.unreadCount > 0)
            TextButton(
              onPressed: () => ref.read(notificationsProvider.notifier).markAllRead(),
              child: const Text(
                'Mark all read',
                style: TextStyle(color: Colors.white, fontWeight: FontWeight.bold, fontSize: 12),
              ),
            ),
          IconButton(
            icon: const Icon(Icons.refresh_rounded),
            tooltip: 'Refresh',
            onPressed: () => ref.read(notificationsProvider.notifier).loadNotifications(),
          ),
        ],
      ),
      body: notifState.isLoading && items.isEmpty
          ? const Center(child: CircularProgressIndicator())
          : items.isEmpty
              ? Center(
                  child: Padding(
                    padding: const EdgeInsets.all(24),
                    child: Column(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        const Icon(Icons.notifications_none_rounded, size: 64, color: AppConstants.royalBlue),
                        const SizedBox(height: 14),
                        Text(
                          'No Notifications Yet',
                          style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold, color: context.textPrimary),
                        ),
                        const SizedBox(height: 8),
                        Text(
                          'Alerts for new field orders and cancelled bookings will appear here.',
                          textAlign: TextAlign.center,
                          style: TextStyle(fontSize: 13, color: context.textSecondary),
                        ),
                      ],
                    ),
                  ),
                )
              : RefreshIndicator(
                  onRefresh: () => ref.read(notificationsProvider.notifier).loadNotifications(),
                  child: ListView.builder(
                    padding: const EdgeInsets.all(16),
                    itemCount: items.length,
                    itemBuilder: (ctx, i) {
                      final n = items[i];
                      final isRead = n['read'] == true;
                      final type = n['type']?.toString() ?? '';
                      final isCancelled = type == 'booking.cancelled';
                      final isQuarantined = type == 'booking.quarantined';
                      final timeText = _formatTimestamp(n['created_at']?.toString());

                      return Card(
                        margin: const EdgeInsets.only(bottom: 10),
                        color: isRead ? context.cardBg : context.softBlue,
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(AppConstants.cardRadius),
                          side: BorderSide(
                            color: isRead ? context.cardBorder : context.softBlueBorder,
                          ),
                        ),
                        child: InkWell(
                          borderRadius: BorderRadius.circular(AppConstants.cardRadius),
                          onTap: () => _showNotificationDetail(n),
                          child: Padding(
                            padding: const EdgeInsets.all(14),
                            child: Row(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                CircleAvatar(
                                  radius: 20,
                                  backgroundColor: isCancelled
                                      ? context.softRed
                                      : isQuarantined
                                          ? context.softOrange
                                          : context.softGreen,
                                  child: Icon(
                                    isCancelled
                                        ? Icons.cancel_outlined
                                        : isQuarantined
                                            ? Icons.warning_amber_rounded
                                            : Icons.shopping_bag_outlined,
                                    color: isCancelled
                                        ? context.softRedText
                                        : isQuarantined
                                            ? context.softOrangeText
                                            : context.softGreenText,
                                    size: 20,
                                  ),
                                ),
                                const SizedBox(width: 12),
                                Expanded(
                                  child: Column(
                                    crossAxisAlignment: CrossAxisAlignment.start,
                                    children: [
                                      Row(
                                        children: [
                                          Expanded(
                                            child: Text(
                                              n['title']?.toString() ?? 'Alert',
                                              style: TextStyle(
                                                fontSize: 14,
                                                fontWeight: isRead ? FontWeight.w600 : FontWeight.bold,
                                                color: context.textPrimary,
                                              ),
                                            ),
                                          ),
                                          if (!isRead)
                                            Container(
                                              width: 8,
                                              height: 8,
                                              margin: const EdgeInsets.only(left: 6),
                                              decoration: const BoxDecoration(
                                                color: AppConstants.primaryOrange,
                                                shape: BoxShape.circle,
                                              ),
                                            ),
                                        ],
                                      ),
                                      const SizedBox(height: 4),
                                      Text(
                                        n['body']?.toString() ?? '',
                                        style: TextStyle(fontSize: 12.5, color: context.textSecondary),
                                      ),
                                      if (timeText.isNotEmpty) ...[
                                        const SizedBox(height: 6),
                                        Text(
                                          timeText,
                                          style: TextStyle(
                                            fontSize: 11,
                                            color: context.textSecondary.withOpacity(0.8),
                                          ),
                                        ),
                                      ],
                                    ],
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ),
                      );
                    },
                  ),
                ),
    );
  }
}
