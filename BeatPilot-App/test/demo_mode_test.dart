import 'package:beatpilot_mobile/core/demo/demo_data.dart';
import 'package:beatpilot_mobile/core/services/booking_register_export_service.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:intl/intl.dart';

void main() {
  setUp(() {
    MockDemoData.reset();
  });

  group('Demo Showcase Dataset & Role Access', () {
    test('authenticates Admin, Manager, and Executive with dummy credentials (PIN 123456 / password)', () {
      for (final rolePair in [
        ('demo_admin', 'admin'),
        ('demo_manager', 'manager'),
        ('demo_exec', 'executive'),
      ]) {
        final byPin = MockDemoData.authenticate(username: rolePair.$1, mpin: '123456');
        expect(byPin.success, isTrue);
        expect(byPin.user?['role'], rolePair.$2);

        final byPass = MockDemoData.authenticate(username: rolePair.$1, password: 'password');
        expect(byPass.success, isTrue);
        expect(byPass.user?['role'], rolePair.$2);
      }

      final badPin = MockDemoData.authenticate(username: 'demo_exec', mpin: '000000');
      expect(badPin.success, isFalse);

      final badPass = MockDemoData.authenticate(username: 'demo_admin', password: 'wrong');
      expect(badPass.success, isFalse);
    });

    test('contains strictly sanitized dummy phone numbers (no real digits)', () {
      for (final p in MockDemoData.getParties()) {
        expect(p['phone'].toString(), startsWith('+00 00000 '));
      }
      for (final e in MockDemoData.executives) {
        expect(e['phone'].toString(), startsWith('+00 00000 '));
      }
      for (final role in ['admin', 'manager', 'executive']) {
        expect(MockDemoData.profileForRole(role)['phone'].toString(), startsWith('+00 00000 '));
      }
    });

    test('enforces role scoping across executive vs admin analytics and bookings', () {
      final allTeamBookings = MockDemoData.getBookingsSnapshot();
      final execOnlyBookings = MockDemoData.getBookingsSnapshot(executiveId: 'demo-user-exec');

      expect(allTeamBookings.length, greaterThan(execOnlyBookings.length));
      expect(
        execOnlyBookings.every((b) => b['executive_id'] == 'demo-user-exec'),
        isTrue,
      );

      final adminOverview = MockDemoData.getDashboardOverview(period: 'week', role: 'admin', userId: 'demo-user-admin');
      final execOverview = MockDemoData.getDashboardOverview(period: 'week', role: 'executive', userId: 'demo-user-exec');

      final adminWeekOrders = (adminOverview['summary'] as Map)['week_orders'] as int;
      final execWeekOrders = (execOverview['summary'] as Map)['week_orders'] as int;
      expect(adminWeekOrders, greaterThan(execWeekOrders));
    });

    test('supports live order creation, cancellation notifications, and quarantine rescue', () {
      final initialNotifs = MockDemoData.getNotifications()['unread_count'] as int;

      final res = MockDemoData.processSyncBatch([
        {
          'op_id': 'op-demo-1',
          'type': 'booking.create',
          'booking_id': 'demo-new-booking-1',
          'payload': {
            'party_id': 'demo-party-01',
            'collection_amount': 1250.0,
            'remarks': 'Demo submit test',
            'items': [
              {
                'item_id': 'i1',
                'product_id': 'demo-prod-01',
                'product_name': 'Yellow Wash Powder 1kg',
                'unit': 'Bag',
                'pack_size': 25,
                'secondary_unit': 'Pkt',
                'quantity': 2,
                'loose_quantity': 5,
              },
            ],
          },
        },
      ], actorUserId: 'demo-user-exec', actorName: 'Demo Executive');

      expect(res.first['status'], 'applied');
      expect((MockDemoData.getNotifications()['unread_count'] as int), initialNotifs + 1);

      final quar = MockDemoData.getQuarantinedBookings();
      expect(quar, isNotEmpty);
      final qId = quar.first['id'].toString();
      MockDemoData.approveQuarantinedBooking(qId);
      expect(MockDemoData.getQuarantinedBookings().where((q) => q['id'] == qId), isEmpty);
    });

    test('generates PDF & XLSX booking registers cleanly from demo data', () async {
      final today = DateFormat('yyyy-MM-dd').format(DateTime.now());
      final pdfBytes = await BookingRegisterExportService.buildOfflineRegister(
        format: 'pdf',
        period: 'daily',
        fromDate: today,
        toDate: today,
        tenantName: MockDemoData.tenantName,
        executiveName: 'All Executives',
        beatLabel: 'All Beats',
        products: MockDemoData.products,
        bookings: MockDemoData.getBookingsSnapshot(),
      );
      expect(pdfBytes.sublist(0, 4), [0x25, 0x50, 0x44, 0x46]); // %PDF

      final xlsxBytes = await BookingRegisterExportService.buildOfflineRegister(
        format: 'xlsx',
        period: 'weekly',
        fromDate: DateFormat('yyyy-MM-dd').format(DateTime.now().subtract(const Duration(days: 6))),
        toDate: today,
        tenantName: MockDemoData.tenantName,
        executiveName: 'Demo Executive',
        beatLabel: 'All Beats',
        products: MockDemoData.products,
        bookings: MockDemoData.getBookingsSnapshot(executiveId: 'demo-user-exec'),
      );
      expect(xlsxBytes.sublist(0, 2), [0x50, 0x4B]); // PK zip header
    });
  });
}
