import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import '../../domain/models/booking_draft.dart';
import '../screens/admin/admin_dashboard_screen.dart';
import '../screens/auth/login_screen.dart';
import '../screens/executive/booking_detail_screen.dart';
import '../screens/executive/booking_history_screen.dart';
import '../screens/executive/executive_home_screen.dart';
import '../screens/executive/new_booking/review_booking_screen.dart';
import '../screens/executive/new_booking/select_beat_party_screen.dart';
import '../screens/executive/new_booking/select_products_screen.dart';
import '../screens/manager/manager_dashboard_screen.dart';
import '../screens/sync/sync_center_screen.dart';

final appRouter = GoRouter(
  initialLocation: '/login',
  routes: [
    GoRoute(
      path: '/login',
      builder: (context, state) => LoginScreen(
        onLogin: (username, password) {
          context.go('/executive');
        },
      ),
    ),
    GoRoute(
      path: '/executive',
      builder: (context, state) => ExecutiveHomeScreen(
        executiveName: 'Rahul Sharma',
        assignedBeat: 'Central Market Beat',
        visitedShops: 8,
        totalShops: 14,
        todayBookingsCount: 8,
        todayTotalQty: 142,
        pendingSyncCount: 2,
        isOnline: true,
        recentBookings: const [
          {
            'id': 'b1',
            'booking_no': 'BK-2026-001',
            'party_name': 'Shree Ram Supermarket',
            'total_qty': 24,
            'status': 'synced',
          },
          {
            'id': 'b2',
            'booking_no': 'BK-2026-002',
            'party_name': 'Krishna Traders',
            'total_qty': 18,
            'status': 'pending',
          },
        ],
        onNewBookingPressed: () => context.push('/executive/new/party'),
        onSyncCenterPressed: () => context.push('/sync-center'),
        onBookingHistoryPressed: () => context.push('/executive/history'),
        onBookingTapped: (id) => context.push('/executive/booking/$id'),
      ),
    ),
    GoRoute(
      path: '/executive/new/party',
      builder: (context, state) => SelectBeatPartyScreen(
        beats: const [
          {'id': 'beat-1', 'name': 'Central Market Beat'},
          {'id': 'beat-2', 'name': 'Station Road Beat'},
        ],
        areas: const [
          {'id': 'area-1', 'beat_id': 'beat-1', 'name': 'Sector 1 - Main Bazaar'},
          {'id': 'area-2', 'beat_id': 'beat-1', 'name': 'Sector 2 - Wholesale Line'},
          {'id': 'area-3', 'beat_id': 'beat-2', 'name': 'Station Chowk'},
        ],
        parties: const [
          {
            'id': 'party-1',
            'beat_id': 'beat-1',
            'area_id': 'area-1',
            'name': 'Shree Ram Supermarket',
            'owner_name': 'Ramprasad Gupta',
            'address': 'Shop 12, Main Market',
            'phone': '9876543210',
            'area_name': 'Sector 1 - Main Bazaar',
          },
          {
            'id': 'party-2',
            'beat_id': 'beat-1',
            'area_id': 'area-2',
            'name': 'Krishna Kirana & General Store',
            'owner_name': 'Gopal Das',
            'address': 'Plot 4, Wholesale Line',
            'phone': '9876543211',
            'area_name': 'Sector 2 - Wholesale Line',
          },
        ],
        onPartySelected: (beat, area, party) {
          context.push('/executive/new/products', extra: {
            'party': party,
            'beat': beat,
            'area': area,
          });
        },
      ),
    ),
    GoRoute(
      path: '/executive/new/products',
      builder: (context, state) {
        final extra = state.extra as Map<String, dynamic>? ?? {};
        final party = extra['party'] as Map<String, dynamic>? ?? {'name': 'Retailer'};
        final beat = extra['beat'] as Map<String, dynamic>? ?? {'name': 'Beat'};
        final area = extra['area'] as Map<String, dynamic>? ?? {'name': 'Area'};

        return SelectProductsScreen(
          partyName: party['name'] as String? ?? 'Retailer',
          beatName: beat['name'] as String? ?? '',
          areaName: area['name'] as String? ?? '',
          products: const [
            {'id': 'p1', 'name': 'Parle-G Gold 100g', 'unit': 'box', 'has_bookings': true},
            {'id': 'p2', 'name': 'Britannia Good Day Butter 120g', 'unit': 'case', 'has_bookings': true},
            {'id': 'p3', 'name': 'Amul Pure Ghee 1L Tin', 'unit': 'tin', 'has_bookings': false},
            {'id': 'p4', 'name': 'Tata Tea Premium 500g', 'unit': 'pack', 'has_bookings': false},
          ],
          initialQuantities: const {},
          onQuantityChanged: (productId, qty) {},
          onReviewPressed: () {
            final draft = BookingDraft(
              beatId: beat['id'] as String? ?? 'beat-1',
              beatName: beat['name'] as String? ?? 'Central Market',
              areaId: area['id'] as String? ?? 'area-1',
              areaName: area['name'] as String? ?? 'Sector 1',
              partyId: party['id'] as String? ?? 'party-1',
              partyName: party['name'] as String? ?? 'Shree Ram Supermarket',
              items: {
                'p1': BookingItemDraft(productId: 'p1', productName: 'Parle-G Gold 100g', unit: 'box', quantity: 10),
                'p2': BookingItemDraft(productId: 'p2', productName: 'Britannia Good Day Butter 120g', unit: 'case', quantity: 5),
              },
            );
            context.push('/executive/new/review', extra: draft);
          },
        );
      },
    ),
    GoRoute(
      path: '/executive/new/review',
      builder: (context, state) {
        final draft = state.extra as BookingDraft? ??
            const BookingDraft(
              partyName: 'Shree Ram Supermarket',
              beatName: 'Central Market Beat',
              areaName: 'Sector 1 - Main Bazaar',
              items: {},
            );

        return ReviewBookingScreen(
          draft: draft,
          isOnline: true,
          onSubmit: (remarks) {
            context.go('/executive');
          },
          onEditItems: () => context.pop(),
        );
      },
    ),
    GoRoute(
      path: '/executive/history',
      builder: (context, state) => BookingHistoryScreen(
        bookings: const [
          {
            'id': 'b1',
            'booking_no': 'BK-2026-001',
            'party_name': 'Shree Ram Supermarket',
            'beat_name': 'Central Market',
            'booking_date': '2026-11-23',
            'item_count': 2,
            'total_qty': 15,
            'status': 'synced',
          },
          {
            'id': 'b2',
            'booking_no': 'BK-2026-002',
            'party_name': 'Krishna Kirana Store',
            'beat_name': 'Central Market',
            'booking_date': '2026-11-23',
            'item_count': 1,
            'total_qty': 8,
            'status': 'pending',
          },
        ],
        pendingSyncCount: 1,
        isOnline: true,
        onBookingTapped: (id) => context.push('/executive/booking/$id'),
        onNewBookingPressed: () => context.push('/executive/new/party'),
        onRefresh: () {},
      ),
    ),
    GoRoute(
      path: '/executive/booking/:id',
      builder: (context, state) {
        final id = state.pathParameters['id'] ?? 'b1';
        return BookingDetailScreen(
          booking: {
            'id': id,
            'booking_no': 'BK-2026-001',
            'party_name': 'Shree Ram Supermarket',
            'beat_name': 'Central Market Beat',
            'area_name': 'Sector 1 - Main Bazaar',
            'booking_date': 'Nov 23, 2026',
            'status': 'synced',
            'created_by_name': 'Rahul Sharma',
            'created_by_role': 'executive',
            'total_qty': 15,
            'remarks': 'Deliver before 12 PM',
          },
          items: const [
            {'product_name': 'Parle-G Gold 100g', 'unit': 'box', 'quantity': 10},
            {'product_name': 'Britannia Good Day Butter 120g', 'unit': 'case', 'quantity': 5},
          ],
          onCancelBooking: (reason) {
            context.pop();
          },
          onEditBooking: () => context.push('/executive/new/products'),
        );
      },
    ),
    GoRoute(
      path: '/manager',
      builder: (context, state) => ManagerDashboardScreen(
        vendorName: 'Acme FMCG Distribution',
        todayBookings: 18,
        todayCancelled: 1,
        todayQty: 342,
        activeExecutives: 5,
        pendingSyncs: 2,
        isOnline: true,
        topProducts: const [
          {'name': 'Parle-G Gold 100g', 'qty': 120},
          {'name': 'Britannia Good Day Butter 120g', 'qty': 85},
          {'name': 'Amul Pure Ghee 1L Tin', 'qty': 54},
          {'name': 'Tata Tea Premium 500g', 'qty': 45},
          {'name': 'Aashirvaad Shudh Chakki Atta 10kg', 'qty': 38},
        ],
        onNewBookingPressed: () => context.push('/executive/new/party'),
        onViewBookingsPressed: () => context.push('/executive/history'),
        onSyncCenterPressed: () => context.push('/sync-center'),
      ),
    ),
    GoRoute(
      path: '/admin',
      builder: (context, state) => AdminDashboardScreen(
        totalBookings: 63,
        totalQty: 1140,
        activeVendors: 3,
        activeFy: '2026-27',
        pendingSyncs: 2,
        isOnline: true,
        onSyncCenterPressed: () => context.push('/sync-center'),
      ),
    ),
    GoRoute(
      path: '/sync-center',
      builder: (context, state) => SyncCenterScreen(
        pendingCount: 2,
        syncedCount: 61,
        conflictCount: 0,
        failedCount: 0,
        isSyncing: false,
        isOnline: true,
        lastSyncTime: '2 mins ago',
        onSyncNow: () {},
        operations: const [
          {
            'id': 'op-1',
            'type': 'booking.create',
            'booking_id': 'b1029384756',
            'status': 'pending',
          },
          {
            'id': 'op-2',
            'type': 'booking.create',
            'booking_id': 'b9823746152',
            'status': 'pending',
          },
        ],
      ),
    ),
  ],
);
