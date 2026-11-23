import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import '../screens/auth/login_screen.dart';
import '../screens/executive/executive_home_screen.dart';
import '../screens/executive/booking_history_screen.dart';
import '../screens/manager/manager_dashboard_screen.dart';
import '../screens/admin/admin_dashboard_screen.dart';
import '../screens/sync/sync_center_screen.dart';

final appRouter = GoRouter(
  initialLocation: '/login',
  routes: [
    GoRoute(
      path: '/login',
      builder: (context, state) => LoginScreen(
        onLogin: (username, password) {},
      ),
    ),
    GoRoute(
      path: '/executive',
      builder: (context, state) => ExecutiveHomeScreen(
        todayBookingsCount: 0,
        todayTotalQty: 0,
        pendingSyncCount: 0,
        onNewBookingPressed: () {},
        onSyncCenterPressed: () => context.push('/sync-center'),
      ),
    ),
    GoRoute(
      path: '/executive/history',
      builder: (context, state) => BookingHistoryScreen(
        bookings: const [],
        onBookingTapped: (id) {},
        onRefresh: () {},
      ),
    ),
    GoRoute(
      path: '/manager',
      builder: (context, state) => ManagerDashboardScreen(
        vendorName: 'Acme FMCG Distribution',
        todayBookings: 0,
        todayCancelled: 0,
        todayQty: 0,
        activeExecutives: 0,
        pendingSyncs: 0,
        topProducts: const [],
        onNewBookingPressed: () {},
        onViewBookingsPressed: () {},
        onSyncCenterPressed: () => context.push('/sync-center'),
      ),
    ),
    GoRoute(
      path: '/admin',
      builder: (context, state) => AdminDashboardScreen(
        totalBookings: 0,
        totalQty: 0,
        activeVendors: 1,
        activeFy: '2026-27',
        onSyncCenterPressed: () => context.push('/sync-center'),
      ),
    ),
    GoRoute(
      path: '/sync-center',
      builder: (context, state) => SyncCenterScreen(
        pendingCount: 0,
        syncedCount: 0,
        conflictCount: 0,
        failedCount: 0,
        isSyncing: false,
        onSyncNow: () {},
        operations: const [],
      ),
    ),
  ],
);
