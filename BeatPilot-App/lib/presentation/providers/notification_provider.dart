import 'dart:async';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../core/constants/app_constants.dart';
import '../../core/services/notification_service.dart';
import '../../data/remote/master_api.dart';
import '../router/app_router.dart';
import 'auth_provider.dart';
import 'booking_provider.dart';

class NotificationsState {
  final List<Map<String, dynamic>> items;
  final int unreadCount;
  final bool isLoading;

  const NotificationsState({
    this.items = const [],
    this.unreadCount = 0,
    this.isLoading = false,
  });

  NotificationsState copyWith({
    List<Map<String, dynamic>>? items,
    int? unreadCount,
    bool? isLoading,
  }) {
    return NotificationsState(
      items: items ?? this.items,
      unreadCount: unreadCount ?? this.unreadCount,
      isLoading: isLoading ?? this.isLoading,
    );
  }
}

class NotificationsNotifier extends StateNotifier<NotificationsState> {
  final MasterApi _masterApi;
  final Ref _ref;
  final bool _canReceive;

  StreamSubscription<Map<String, dynamic>>? _fgSub;
  StreamSubscription<Map<String, dynamic>>? _openSub;
  Timer? _pollTimer;
  String? _lastAlertId;

  NotificationsNotifier(
    this._masterApi,
    this._ref, {
    required bool canReceive,
  })  : _canReceive = canReceive,
        super(const NotificationsState()) {
    if (_canReceive) {
      _fgSub = NotificationService().foregroundMessageStream.listen((event) {
        _showInAppBanner(
          event['title']?.toString() ?? 'BeatPilot Update',
          event['body']?.toString() ?? '',
        );
        _ref.read(bookingRevisionProvider.notifier).state++;
        loadNotifications(silent: true);
      });

      _openSub = NotificationService().notificationOpenedStream.listen((_) {
        loadNotifications(silent: true);
        appRouter.push('/notifications');
      });

      _pollTimer = Timer.periodic(const Duration(seconds: 30), (_) {
        loadNotifications(silent: true);
      });

      loadNotifications(silent: true);
    }
  }

  Future<void> loadNotifications({bool silent = false}) async {
    if (!_canReceive) return;
    if (!silent) {
      state = state.copyWith(isLoading: true);
    }
    try {
      final res = await _masterApi.getNotifications();
      final list = (res['items'] as List<Map<String, dynamic>>?) ?? [];
      final unread = (res['unread_count'] as int?) ?? 0;

      // Trigger subtle alert if a brand new unread notification arrived while active
      if (silent && list.isNotEmpty) {
        final latest = list.first;
        final latestId = latest['id']?.toString();
        final isUnread = latest['read'] != true;
        if (_lastAlertId != null && latestId != null && latestId != _lastAlertId && isUnread) {
          _showInAppBanner(
            latest['title']?.toString() ?? 'Order Alert',
            latest['body']?.toString() ?? '',
          );
          _ref.read(bookingRevisionProvider.notifier).state++;
        }
        _lastAlertId = latestId;
      } else if (list.isNotEmpty) {
        _lastAlertId ??= list.first['id']?.toString();
      }

      if (mounted) {
        state = state.copyWith(items: list, unreadCount: unread, isLoading: false);
      }
    } catch (_) {
      if (mounted && !silent) {
        state = state.copyWith(isLoading: false);
      }
    }
  }

  Future<void> markRead(String id) async {
    if (!_canReceive) return;
    final idx = state.items.indexWhere((n) => n['id']?.toString() == id);
    if (idx != -1 && state.items[idx]['read'] != true) {
      final updated = state.items.map((n) {
        if (n['id']?.toString() == id) {
          return {...n, 'read': true};
        }
        return n;
      }).toList();
      final nextUnread = (state.unreadCount - 1).clamp(0, 9999);
      state = state.copyWith(items: updated, unreadCount: nextUnread);
    }
    try {
      await _masterApi.markNotificationRead(id);
    } catch (_) {}
  }

  Future<void> markAllRead() async {
    if (!_canReceive) return;
    final updated = state.items.map((n) => {...n, 'read': true}).toList();
    state = state.copyWith(items: updated, unreadCount: 0);
    try {
      await _masterApi.markAllNotificationsRead();
    } catch (_) {}
  }

  void _showInAppBanner(String title, String body) {
    final ctx = rootNavigatorKey.currentContext;
    if (ctx == null) return;
    final messenger = ScaffoldMessenger.maybeOf(ctx);
    if (messenger == null) return;
    messenger.showSnackBar(
      SnackBar(
        behavior: SnackBarBehavior.floating,
        backgroundColor: AppConstants.royalBlue,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
        duration: const Duration(seconds: 4),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(title, style: const TextStyle(fontWeight: FontWeight.bold, color: Colors.white)),
            if (body.isNotEmpty)
              Text(
                body,
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(fontSize: 12, color: Colors.white70),
              ),
          ],
        ),
        action: SnackBarAction(
          label: 'VIEW',
          textColor: AppConstants.accentYellow,
          onPressed: () => appRouter.push('/notifications'),
        ),
      ),
    );
  }

  @override
  void dispose() {
    _fgSub?.cancel();
    _openSub?.cancel();
    _pollTimer?.cancel();
    super.dispose();
  }
}

final notificationsProvider =
    StateNotifierProvider<NotificationsNotifier, NotificationsState>((ref) {
  final auth = ref.watch(authNotifierProvider);
  final masterApi = ref.watch(masterApiProvider);
  final canReceive = auth.isAuthenticated &&
      auth.role != null &&
      auth.role != 'executive';
  return NotificationsNotifier(masterApi, ref, canReceive: canReceive);
});
