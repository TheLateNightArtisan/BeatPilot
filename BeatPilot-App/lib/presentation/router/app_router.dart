import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import '../../domain/models/booking_draft.dart';
import '../providers/auth_provider.dart';
import '../providers/sync_provider.dart';
import '../screens/admin/admin_dashboard_screen.dart';
import '../screens/auth/login_screen.dart';
import '../screens/bookings/quarantined_bookings_screen.dart';
import '../screens/executive/booking_detail_screen.dart';
import '../screens/executive/booking_history_screen.dart';
import '../screens/executive/executive_home_screen.dart';
import '../screens/executive/new_booking/review_booking_screen.dart';
import '../screens/executive/new_booking/select_beat_party_screen.dart';
import '../screens/executive/new_booking/select_products_screen.dart';
import '../screens/manager/manager_dashboard_screen.dart';
import '../screens/master/master_beats_screen.dart';
import '../screens/master/master_categories_screen.dart';
import '../screens/master/master_executives_screen.dart';
import '../screens/master/master_parties_screen.dart';
import '../screens/master/master_products_screen.dart';
import '../screens/notifications/notifications_screen.dart';
import '../screens/profile/profile_screen.dart';
import '../screens/sync/sync_center_screen.dart';
import '../widgets/app_bottom_nav_bar.dart';

final rootNavigatorKey = GlobalKey<NavigatorState>();
final shellNavigatorKey = GlobalKey<NavigatorState>();

int _resolveBottomNavIndex(String path) {
  if (path.startsWith('/executive/new')) return 1;
  if (path.startsWith('/executive/history') || path.startsWith('/executive/booking')) return 2;
  if (path.startsWith('/sync-center')) return 3;
  if (path.startsWith('/profile')) return 4;
  return 0;
}

String _resolveHomeRoute(String? role) {
  if (role == 'super_admin' || role == 'admin') return '/admin';
  if (role == 'manager') return '/manager';
  return '/executive';
}

/// Resolves the logical parent route when Android back is pressed on a route with an empty stack.
String? _resolveFallbackParentRoute(String path, String? role) {
  final home = _resolveHomeRoute(role);
  if (path == '/executive' || path == '/manager' || path == '/admin' || path == '/login') {
    return null; // Already at a root screen
  }
  if (path.startsWith('/executive/new/review')) return '/executive/new/products';
  if (path.startsWith('/executive/new/products')) return '/executive/new/party';
  if (path.startsWith('/executive/new/party')) return home;
  if (path.startsWith('/executive/booking/')) return '/executive/history';
  return home;
}

class _AndroidBackGuard extends ConsumerStatefulWidget {
  final String currentPath;
  final Widget child;

  const _AndroidBackGuard({
    required this.currentPath,
    required this.child,
  });

  @override
  ConsumerState<_AndroidBackGuard> createState() => _AndroidBackGuardState();
}

class _AndroidBackGuardState extends ConsumerState<_AndroidBackGuard> {
  DateTime? _lastBackPressed;

  @override
  Widget build(BuildContext context) {
    final role = ref.watch(authNotifierProvider).role;

    return PopScope(
      canPop: false,
      onPopInvoked: (didPop) {
        if (didPop) return;

        // 1. Dismiss any open modal bottom sheet / dialog on the root navigator first
        final rootNav = rootNavigatorKey.currentState;
        if (rootNav != null && rootNav.canPop()) {
          rootNav.pop();
          return;
        }

        // 2. Pop within the shell navigator stack if there is a previous screen
        final shellNav = shellNavigatorKey.currentState;
        if (shellNav != null && shellNav.canPop()) {
          shellNav.pop();
          return;
        }

        // 3. Navigate to logical parent / role dashboard instead of closing the app
        final fallback = _resolveFallbackParentRoute(widget.currentPath, role);
        if (fallback != null && mounted) {
          context.go(fallback);
          return;
        }

        // 4. Root home screen: require double-back within 2 seconds to exit cleanly
        final now = DateTime.now();
        if (_lastBackPressed == null || now.difference(_lastBackPressed!) > const Duration(seconds: 2)) {
          _lastBackPressed = now;
          if (mounted) {
            ScaffoldMessenger.of(context)
              ..hideCurrentSnackBar()
              ..showSnackBar(
                const SnackBar(
                  content: Text('Press back again to exit BeatPilot'),
                  duration: Duration(seconds: 2),
                ),
              );
          }
          return;
        }

        SystemNavigator.pop();
      },
      child: widget.child,
    );
  }
}

final appRouter = GoRouter(
  navigatorKey: rootNavigatorKey,
  initialLocation: '/login',
  routes: [
    GoRoute(
      path: '/login',
      builder: (context, state) => const LoginScreen(),
    ),
    ShellRoute(
      navigatorKey: shellNavigatorKey,
      builder: (context, state, child) {
        final navIndex = _resolveBottomNavIndex(state.uri.path);
        return Consumer(
          builder: (context, ref, _) {
            // Keep connectivity & offline outbox auto-sync active across all routes
            ref.watch(syncProvider);
            return _AndroidBackGuard(
              currentPath: state.uri.path,
              child: Scaffold(
                resizeToAvoidBottomInset: false,
                body: child,
                bottomNavigationBar: AppBottomNavBar(currentIndex: navIndex),
              ),
            );
          },
        );
      },
      routes: [
        GoRoute(
          path: '/executive',
          builder: (context, state) => const ExecutiveHomeScreen(),
        ),
        GoRoute(
          path: '/manager',
          builder: (context, state) => const ManagerDashboardScreen(),
        ),
        GoRoute(
          path: '/admin',
          builder: (context, state) => const AdminDashboardScreen(),
        ),
        GoRoute(
          path: '/master/beats',
          builder: (context, state) => const MasterBeatsScreen(),
        ),
        GoRoute(
          path: '/master/categories',
          builder: (context, state) => const MasterCategoriesScreen(),
        ),
        GoRoute(
          path: '/master/products',
          builder: (context, state) => const MasterProductsScreen(),
        ),
        GoRoute(
          path: '/master/parties',
          builder: (context, state) => const MasterPartiesScreen(),
        ),
        GoRoute(
          path: '/master/executives',
          builder: (context, state) => const MasterExecutivesScreen(),
        ),
        GoRoute(
          path: '/profile',
          builder: (context, state) => const ProfileScreen(),
        ),
        GoRoute(
          path: '/notifications',
          builder: (context, state) => const NotificationsScreen(),
        ),
        GoRoute(
          path: '/bookings/quarantined',
          builder: (context, state) => const QuarantinedBookingsScreen(),
        ),
        GoRoute(
          path: '/executive/new/party',
          builder: (context, state) => const SelectBeatPartyScreen(),
        ),
        GoRoute(
          path: '/executive/new/products',
          builder: (context, state) {
            final rawExtra = state.extra;
            final extra = rawExtra is Map ? Map<String, dynamic>.from(rawExtra) : <String, dynamic>{};
            final rawParty = extra['party'];
            final party = rawParty is Map ? Map<String, dynamic>.from(rawParty) : <String, dynamic>{'name': 'Retailer'};
            final rawBeat = extra['beat'];
            final beat = rawBeat is Map ? Map<String, dynamic>.from(rawBeat) : <String, dynamic>{'name': 'Beat'};
            final rawArea = extra['area'];
            final area = rawArea is Map ? Map<String, dynamic>.from(rawArea) : <String, dynamic>{'name': 'Area'};

            return SelectProductsScreen(
              party: party,
              beat: beat,
              area: area,
            );
          },
        ),
        GoRoute(
          path: '/executive/new/review',
          builder: (context, state) {
            final extra = state.extra;
            final draft = extra is BookingDraft
                ? extra
                : BookingDraft(
                    partyName: 'Retailer',
                    beatName: 'Beat',
                    areaName: 'Area',
                    items: {},
                  );

            return ReviewBookingScreen(
              draft: draft,
              isOnline: true,
              onEditItems: () => context.pop(),
            );
          },
        ),
        GoRoute(
          path: '/executive/history',
          builder: (context, state) => BookingHistoryScreen(
            onBookingTapped: (id) => context.push('/executive/booking/$id'),
            onNewBookingPressed: () => context.go('/executive/new/party'),
          ),
        ),
        GoRoute(
          path: '/executive/booking/:id',
          builder: (context, state) {
            final id = state.pathParameters['id'] ?? 'b1';
            final rawExtra = state.extra;
            final Map<String, dynamic>? extraBooking = rawExtra is Map
                ? Map<String, dynamic>.from(rawExtra)
                : null;

            final booking = extraBooking ?? {
              'id': id,
              'booking_no': 'Order #$id',
              'party_name': 'Customer Retailer',
              'beat_name': '-',
              'area_name': '-',
              'booking_date': 'Today',
              'status': 'synced',
              'total_qty': 0,
            };

            List<Map<String, dynamic>> items = [];
            final rawItems = booking['items'];
            if (rawItems is List) {
              items = rawItems
                  .whereType<Map>()
                  .map((e) => Map<String, dynamic>.from(e))
                  .toList();
            } else if (rawItems is String && rawItems.isNotEmpty) {
              try {
                final decoded = jsonDecode(rawItems);
                if (decoded is List) {
                  items = decoded
                      .whereType<Map>()
                      .map((e) => Map<String, dynamic>.from(e))
                      .toList();
                }
              } catch (_) {}
            }

            return BookingDetailScreen(
              booking: booking,
              items: items,
              onEditBooking: () => context.push('/executive/new/products'),
            );
          },
        ),
        GoRoute(
          path: '/sync-center',
          builder: (context, state) => Consumer(
            builder: (context, ref, _) {
              final syncState = ref.watch(syncProvider);
              final notifier = ref.read(syncProvider.notifier);
              return SyncCenterScreen(
                pendingCount: syncState.pendingCount,
                syncedCount: syncState.syncedCount,
                conflictCount: syncState.conflictCount,
                failedCount: syncState.failedCount,
                isSyncing: syncState.isSyncing,
                isOnline: syncState.isOnline,
                lastSyncTime: syncState.lastSyncTime ?? 'Not synced yet',
                onSyncNow: () => notifier.syncNow(),
                onRetryOp: (opId) => notifier.retryOperation(opId),
                operations: syncState.operations,
              );
            },
          ),
        ),
      ],
    ),
  ],
);
