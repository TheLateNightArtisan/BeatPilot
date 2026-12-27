import 'package:intl/intl.dart';

/// Embedded, 100%-Sanitized Offline Demo Dataset & Stateful Simulator.
///
/// Uses strictly dummy organization/staff/retailer names, dummy `+00 00000 xxxxx`
/// phone numbers, and generic unbranded SKU names so zero production or PII data
/// is ever exposed in public builds or showcase APKs.
///
/// Demo Credentials (all roles):
/// - Admin:     username `demo_admin`   | PIN `123456` | password `password`
/// - Manager:   username `demo_manager` | PIN `123456` | password `password`
/// - Executive: username `demo_exec`    | PIN `123456` | password `password`
class MockDemoData {
  static const String tenantId = 'demo-tenant-01';
  static const String tenantName = 'Demo FMCG Distributors';
  static const String demoPinDefault = '123456';
  static const String demoPasswordDefault = 'password';

  static bool _initialized = false;
  static int _idCounter = 100;
  static int _bookingSeq = 105;

  static final Map<String, Map<String, dynamic>> _accounts = {};
  static final List<Map<String, dynamic>> _beats = [];
  static final List<Map<String, dynamic>> _areas = [];
  static final List<Map<String, dynamic>> _parties = [];
  static final List<Map<String, dynamic>> _products = [];
  static final List<Map<String, dynamic>> _executives = [];
  static final List<Map<String, dynamic>> _bookings = [];
  static final List<Map<String, dynamic>> _quarantinedBookings = [];
  static final List<Map<String, dynamic>> _notifications = [];

  static void ensureInitialized() {
    if (_initialized) return;
    reset();
  }

  /// Resets the in-memory showcase sandbox back to its initial rich state.
  static void reset() {
    _initialized = true;
    _idCounter = 100;
    _bookingSeq = 105;

    _accounts
      ..clear()
      ..addAll({
        'admin': {
          'id': 'demo-user-admin',
          'username': 'demo_admin',
          'aliases': ['demo_admin', 'admin'],
          'name': 'Demo Admin',
          'role': 'admin',
          'phone': '+00 00000 00001',
          'mpin': demoPinDefault,
          'password': demoPasswordDefault,
          'has_mpin': true,
          'is_active': true,
        },
        'manager': {
          'id': 'demo-user-manager',
          'username': 'demo_manager',
          'aliases': ['demo_manager', 'manager1'],
          'name': 'Demo Manager',
          'role': 'manager',
          'phone': '+00 00000 00002',
          'mpin': demoPinDefault,
          'password': demoPasswordDefault,
          'has_mpin': true,
          'is_active': true,
        },
        'executive': {
          'id': 'demo-user-exec',
          'username': 'demo_exec',
          'aliases': ['demo_exec', 'exec1'],
          'name': 'Demo Executive',
          'role': 'executive',
          'phone': '+00 00000 00003',
          'mpin': demoPinDefault,
          'password': demoPasswordDefault,
          'has_mpin': true,
          'is_active': true,
        },
      });

    _beats
      ..clear()
      ..addAll([
        {
          'id': 'demo-beat-01',
          'tenant_id': tenantId,
          'name': 'North Market Beat',
          'code': 'BT-N01',
          'is_active': true,
          'parties_count': 4,
        },
        {
          'id': 'demo-beat-02',
          'tenant_id': tenantId,
          'name': 'Central Bazaar Beat',
          'code': 'BT-C02',
          'is_active': true,
          'parties_count': 2,
        },
        {
          'id': 'demo-beat-03',
          'tenant_id': tenantId,
          'name': 'Highway Commercial Beat',
          'code': 'BT-H03',
          'is_active': true,
          'parties_count': 2,
        },
      ]);

    _areas
      ..clear()
      ..addAll([
        {
          'id': 'demo-area-01',
          'tenant_id': tenantId,
          'beat_id': 'demo-beat-01',
          'name': 'Sector 1 Hub',
          'code': 'AR-01',
          'is_active': true,
        },
        {
          'id': 'demo-area-02',
          'tenant_id': tenantId,
          'beat_id': 'demo-beat-01',
          'name': 'Station Road Market',
          'code': 'AR-02',
          'is_active': true,
        },
        {
          'id': 'demo-area-03',
          'tenant_id': tenantId,
          'beat_id': 'demo-beat-02',
          'name': 'Old Wholesale Lane',
          'code': 'AR-03',
          'is_active': true,
        },
        {
          'id': 'demo-area-04',
          'tenant_id': tenantId,
          'beat_id': 'demo-beat-03',
          'name': 'Industrial Main Road',
          'code': 'AR-04',
          'is_active': true,
        },
      ]);

    _parties
      ..clear()
      ..addAll([
        {
          'id': 'demo-party-01',
          'tenant_id': tenantId,
          'beat_id': 'demo-beat-01',
          'area_id': 'demo-area-01',
          'beat': {'id': 'demo-beat-01', 'name': 'North Market Beat'},
          'area': {'id': 'demo-area-01', 'name': 'Sector 1 Hub'},
          'name': 'Demo Store 1',
          'owner_name': 'Demo Owner 1',
          'phone': '+00 00000 10001',
          'address': 'Shop 4, Commercial Plaza, Sector 1',
          'is_active': true,
        },
        {
          'id': 'demo-party-02',
          'tenant_id': tenantId,
          'beat_id': 'demo-beat-01',
          'area_id': 'demo-area-01',
          'beat': {'id': 'demo-beat-01', 'name': 'North Market Beat'},
          'area': {'id': 'demo-area-01', 'name': 'Sector 1 Hub'},
          'name': 'Demo Mart 2',
          'owner_name': 'Demo Owner 2',
          'phone': '+00 00000 10002',
          'address': '12 Cross Street, Market Lane',
          'is_active': true,
        },
        {
          'id': 'demo-party-03',
          'tenant_id': tenantId,
          'beat_id': 'demo-beat-01',
          'area_id': 'demo-area-02',
          'beat': {'id': 'demo-beat-01', 'name': 'North Market Beat'},
          'area': {'id': 'demo-area-02', 'name': 'Station Road Market'},
          'name': 'Demo Supermart 3',
          'owner_name': 'Demo Owner 3',
          'phone': '+00 00000 10003',
          'address': 'Station Square, Shop 8',
          'is_active': true,
        },
        {
          'id': 'demo-party-04',
          'tenant_id': tenantId,
          'beat_id': 'demo-beat-01',
          'area_id': null, // Showcase Beat-only party without Sub-Area
          'beat': {'id': 'demo-beat-01', 'name': 'North Market Beat'},
          'area': null,
          'name': 'Demo Traders 4',
          'owner_name': 'Demo Owner 4',
          'phone': '+00 00000 10004',
          'address': 'North Avenue Corner Shop',
          'is_active': true,
        },
        {
          'id': 'demo-party-05',
          'tenant_id': tenantId,
          'beat_id': 'demo-beat-02',
          'area_id': 'demo-area-03',
          'beat': {'id': 'demo-beat-02', 'name': 'Central Bazaar Beat'},
          'area': {'id': 'demo-area-03', 'name': 'Old Wholesale Lane'},
          'name': 'Demo Provision 5',
          'owner_name': 'Demo Owner 5',
          'phone': '+00 00000 10005',
          'address': 'Wholesale Block 3',
          'is_active': true,
        },
        {
          'id': 'demo-party-06',
          'tenant_id': tenantId,
          'beat_id': 'demo-beat-02',
          'area_id': null,
          'beat': {'id': 'demo-beat-02', 'name': 'Central Bazaar Beat'},
          'area': null,
          'name': 'Demo Daily Needs 6',
          'owner_name': 'Demo Owner 6',
          'phone': '+00 00000 10006',
          'address': 'Central Square Circle',
          'is_active': true,
        },
        {
          'id': 'demo-party-07',
          'tenant_id': tenantId,
          'beat_id': 'demo-beat-03',
          'area_id': 'demo-area-04',
          'beat': {'id': 'demo-beat-03', 'name': 'Highway Commercial Beat'},
          'area': {'id': 'demo-area-04', 'name': 'Industrial Main Road'},
          'name': 'Demo Wholesale 7',
          'owner_name': 'Demo Owner 7',
          'phone': '+00 00000 10007',
          'address': 'Plot 104, Industrial Estate',
          'is_active': true,
        },
        {
          'id': 'demo-party-08',
          'tenant_id': tenantId,
          'beat_id': 'demo-beat-03',
          'area_id': 'demo-area-04',
          'beat': {'id': 'demo-beat-03', 'name': 'Highway Commercial Beat'},
          'area': {'id': 'demo-area-04', 'name': 'Industrial Main Road'},
          'name': 'Demo Highway Supply 8',
          'owner_name': 'Demo Owner 8',
          'phone': '+00 00000 10008',
          'address': 'Highway Junction, Stall 2',
          'is_active': true,
        },
      ]);

    _products
      ..clear()
      ..addAll([
        {
          'id': 'demo-prod-01',
          'tenant_id': tenantId,
          'name': 'Yellow Wash Powder 1kg',
          'short_name': 'Y-PWD 1K',
          'unit': 'Bag',
          'pack_size': 25,
          'secondary_unit': 'Pkt',
          'sort_order': 1,
          'has_bookings': true,
          'is_active': true,
        },
        {
          'id': 'demo-prod-02',
          'tenant_id': tenantId,
          'name': 'Yellow Wash Powder 2kg',
          'short_name': 'Y-PWD 2K',
          'unit': 'Bag',
          'pack_size': 15,
          'secondary_unit': 'Pkt',
          'sort_order': 2,
          'has_bookings': true,
          'is_active': true,
        },
        {
          'id': 'demo-prod-03',
          'tenant_id': tenantId,
          'name': 'Yellow Wash Powder 500g',
          'short_name': 'Y-PWD 500',
          'unit': 'Bag',
          'pack_size': 50,
          'secondary_unit': 'Pkt',
          'sort_order': 3,
          'has_bookings': false,
          'is_active': true,
        },
        {
          'id': 'demo-prod-04',
          'tenant_id': tenantId,
          'name': 'Super Cake Bar 150g',
          'short_name': 'S-CAKE 150',
          'unit': 'Box',
          'pack_size': 48,
          'secondary_unit': 'Bar',
          'sort_order': 4,
          'has_bookings': true,
          'is_active': true,
        },
        {
          'id': 'demo-prod-05',
          'tenant_id': tenantId,
          'name': 'Active Wash Powder 250g',
          'short_name': 'ACT 250G',
          'unit': 'Bag',
          'pack_size': 40,
          'secondary_unit': 'Pkt',
          'sort_order': 5,
          'has_bookings': false,
          'is_active': true,
        },
        {
          'id': 'demo-prod-06',
          'tenant_id': tenantId,
          'name': 'Classic Beauty Soap 100g',
          'short_name': 'BTY 100G',
          'unit': 'Box',
          'pack_size': 72,
          'secondary_unit': 'Nos',
          'sort_order': 6,
          'has_bookings': true,
          'is_active': true,
        },
        {
          'id': 'demo-prod-07',
          'tenant_id': tenantId,
          'name': 'Citrus Lime Soap 100g',
          'short_name': 'LIME 100G',
          'unit': 'Box',
          'pack_size': 72,
          'secondary_unit': 'Nos',
          'sort_order': 7,
          'has_bookings': false,
          'is_active': true,
        },
        {
          'id': 'demo-prod-08',
          'tenant_id': tenantId,
          'name': 'Pure Rock Salt 1kg',
          'short_name': 'SALT 1K',
          'unit': 'Bag',
          'pack_size': 25,
          'secondary_unit': 'Pkt',
          'sort_order': 8,
          'has_bookings': true,
          'is_active': true,
        },
        {
          'id': 'demo-prod-09',
          'tenant_id': tenantId,
          'name': 'Liquid Detergent 1Ltr',
          'short_name': 'LIQ 1L',
          'unit': 'Carton',
          'pack_size': 12,
          'secondary_unit': 'Btl',
          'sort_order': 9,
          'has_bookings': true,
          'is_active': true,
        },
        {
          'id': 'demo-prod-10',
          'tenant_id': tenantId,
          'name': 'Liquid Detergent 50ml Pouch',
          'short_name': 'LIQ 50M',
          'unit': 'Box',
          'pack_size': 96,
          'secondary_unit': 'Pouch',
          'sort_order': 10,
          'has_bookings': false,
          'is_active': true,
        },
      ]);

    _executives
      ..clear()
      ..addAll([
        {
          'id': 'demo-user-exec',
          'tenant_id': tenantId,
          'name': 'Demo Executive',
          'username': 'demo_exec',
          'phone': '+00 00000 00003',
          'role': 'executive',
          'is_active': true,
        },
        {
          'id': 'demo-user-exec-2',
          'tenant_id': tenantId,
          'name': 'Demo Field Exec 2',
          'username': 'demo_exec2',
          'phone': '+00 00000 00004',
          'role': 'executive',
          'is_active': true,
        },
      ]);

    final now = DateTime.now();
    String dayStr(int daysAgo) =>
        DateFormat('yyyy-MM-dd').format(now.subtract(Duration(days: daysAgo)));
    String isoAgo(int daysAgo, int hoursAgo) => now
        .subtract(Duration(days: daysAgo, hours: hoursAgo))
        .toUtc()
        .toIso8601String();

    _bookings
      ..clear()
      ..addAll([
        {
          'id': 'demo-b-01',
          'booking_no': 'BP-DEMO-101',
          'booking_date': dayStr(0),
          'party_id': 'demo-party-01',
          'party_name': 'Demo Store 1',
          'beat_id': 'demo-beat-01',
          'beat_name': 'North Market Beat',
          'area_id': 'demo-area-01',
          'area_name': 'Sector 1 Hub',
          'executive_id': 'demo-user-exec',
          'executive_name': 'Demo Executive',
          'created_by_name': 'Demo Executive',
          'created_by_role': 'executive',
          'collection_amount': 2450.0,
          'remarks': 'Morning route delivery before 4 PM',
          'status': 'synced',
          'version': 1,
          'item_count': 2,
          'total_qty': 4,
          'total_loose_qty': 12,
          'total_pieces': 160,
          'created_at': isoAgo(0, 3),
          'items': [
            {
              'item_id': 'demo-bi-01',
              'product_id': 'demo-prod-01',
              'product_name': 'Yellow Wash Powder 1kg',
              'unit': 'Bag',
              'pack_size': 25,
              'secondary_unit': 'Pkt',
              'quantity': 2,
              'loose_quantity': 12,
              'total_pieces': 62,
            },
            {
              'item_id': 'demo-bi-02',
              'product_id': 'demo-prod-04',
              'product_name': 'Super Cake Bar 150g',
              'unit': 'Box',
              'pack_size': 48,
              'secondary_unit': 'Bar',
              'quantity': 2,
              'loose_quantity': 0,
              'total_pieces': 96,
            },
          ],
        },
        {
          'id': 'demo-b-02',
          'booking_no': 'BP-DEMO-102',
          'booking_date': dayStr(0),
          'party_id': 'demo-party-04',
          'party_name': 'Demo Traders 4',
          'beat_id': 'demo-beat-01',
          'beat_name': 'North Market Beat',
          'area_id': null,
          'area_name': null,
          'executive_id': 'demo-user-exec',
          'executive_name': 'Demo Executive',
          'created_by_name': 'Demo Executive',
          'created_by_role': 'executive',
          'collection_amount': 1800.0,
          'remarks': 'Counter payment collected',
          'status': 'synced',
          'version': 1,
          'item_count': 2,
          'total_qty': 5,
          'total_loose_qty': 6,
          'total_pieces': 153,
          'created_at': isoAgo(0, 2),
          'items': [
            {
              'item_id': 'demo-bi-03',
              'product_id': 'demo-prod-02',
              'product_name': 'Yellow Wash Powder 2kg',
              'unit': 'Bag',
              'pack_size': 15,
              'secondary_unit': 'Pkt',
              'quantity': 3,
              'loose_quantity': 6,
              'total_pieces': 51,
            },
            {
              'item_id': 'demo-bi-04',
              'product_id': 'demo-prod-08',
              'product_name': 'Pure Rock Salt 1kg',
              'unit': 'Bag',
              'pack_size': 25,
              'secondary_unit': 'Pkt',
              'quantity': 2,
              'loose_quantity': 0,
              'total_pieces': 50,
            },
          ],
        },
        {
          'id': 'demo-b-03',
          'booking_no': 'BP-DEMO-103',
          'booking_date': dayStr(0),
          'party_id': 'demo-party-05',
          'party_name': 'Demo Provision 5',
          'beat_id': 'demo-beat-02',
          'beat_name': 'Central Bazaar Beat',
          'area_id': 'demo-area-03',
          'area_name': 'Old Wholesale Lane',
          'executive_id': 'demo-user-exec-2',
          'executive_name': 'Demo Field Exec 2',
          'created_by_name': 'Demo Field Exec 2',
          'created_by_role': 'executive',
          'collection_amount': 3200.0,
          'remarks': 'Priority wholesale dispatch',
          'status': 'synced',
          'version': 1,
          'item_count': 2,
          'total_qty': 6,
          'total_loose_qty': 0,
          'total_pieces': 168,
          'created_at': isoAgo(0, 1),
          'items': [
            {
              'item_id': 'demo-bi-05',
              'product_id': 'demo-prod-06',
              'product_name': 'Classic Beauty Soap 100g',
              'unit': 'Box',
              'pack_size': 72,
              'secondary_unit': 'Nos',
              'quantity': 2,
              'loose_quantity': 0,
              'total_pieces': 144,
            },
            {
              'item_id': 'demo-bi-06',
              'product_id': 'demo-prod-09',
              'product_name': 'Liquid Detergent 1Ltr',
              'unit': 'Carton',
              'pack_size': 12,
              'secondary_unit': 'Btl',
              'quantity': 4,
              'loose_quantity': 0,
              'total_pieces': 48,
            },
          ],
        },
        {
          'id': 'demo-b-04',
          'booking_no': 'BP-DEMO-104',
          'booking_date': dayStr(1),
          'party_id': 'demo-party-03',
          'party_name': 'Demo Supermart 3',
          'beat_id': 'demo-beat-01',
          'beat_name': 'North Market Beat',
          'area_id': 'demo-area-02',
          'area_name': 'Station Road Market',
          'executive_id': 'demo-user-exec',
          'executive_name': 'Demo Executive',
          'created_by_name': 'Demo Executive',
          'created_by_role': 'executive',
          'collection_amount': 1500.0,
          'remarks': 'Deliver next morning',
          'status': 'synced',
          'version': 1,
          'item_count': 2,
          'total_qty': 4,
          'total_loose_qty': 10,
          'total_pieces': 110,
          'created_at': isoAgo(1, 4),
          'items': [
            {
              'item_id': 'demo-bi-07',
              'product_id': 'demo-prod-01',
              'product_name': 'Yellow Wash Powder 1kg',
              'unit': 'Bag',
              'pack_size': 25,
              'secondary_unit': 'Pkt',
              'quantity': 3,
              'loose_quantity': 10,
              'total_pieces': 85,
            },
            {
              'item_id': 'demo-bi-08',
              'product_id': 'demo-prod-08',
              'product_name': 'Pure Rock Salt 1kg',
              'unit': 'Bag',
              'pack_size': 25,
              'secondary_unit': 'Pkt',
              'quantity': 1,
              'loose_quantity': 0,
              'total_pieces': 25,
            },
          ],
        },
        {
          'id': 'demo-b-05',
          'booking_no': 'BP-DEMO-105',
          'booking_date': dayStr(3),
          'party_id': 'demo-party-07',
          'party_name': 'Demo Wholesale 7',
          'beat_id': 'demo-beat-03',
          'beat_name': 'Highway Commercial Beat',
          'area_id': 'demo-area-04',
          'area_name': 'Industrial Main Road',
          'executive_id': 'demo-user-exec-2',
          'executive_name': 'Demo Field Exec 2',
          'created_by_name': 'Demo Field Exec 2',
          'created_by_role': 'executive',
          'collection_amount': 4100.0,
          'remarks': 'Bulk depot restock',
          'status': 'synced',
          'version': 1,
          'item_count': 2,
          'total_qty': 7,
          'total_loose_qty': 0,
          'total_pieces': 234,
          'created_at': isoAgo(3, 2),
          'items': [
            {
              'item_id': 'demo-bi-09',
              'product_id': 'demo-prod-04',
              'product_name': 'Super Cake Bar 150g',
              'unit': 'Box',
              'pack_size': 48,
              'secondary_unit': 'Bar',
              'quantity': 4,
              'loose_quantity': 0,
              'total_pieces': 192,
            },
            {
              'item_id': 'demo-bi-10',
              'product_id': 'demo-prod-09',
              'product_name': 'Liquid Detergent 1Ltr',
              'unit': 'Carton',
              'pack_size': 12,
              'secondary_unit': 'Btl',
              'quantity': 3,
              'loose_quantity': 0,
              'total_pieces': 36,
            },
          ],
        },
      ]);

    _quarantinedBookings
      ..clear()
      ..addAll([
        {
          'id': 'demo-quar-01',
          'booking_no': 'BP-QUAR-098',
          'booking_date': dayStr(0),
          'party_id': 'demo-party-06',
          'party_name': 'Demo Daily Needs 6',
          'beat_id': 'demo-beat-02',
          'beat_name': 'Central Bazaar Beat',
          'area_id': null,
          'area_name': null,
          'executive_id': 'demo-user-exec-2',
          'executive_name': 'Demo Field Exec 2',
          'created_by_name': 'Demo Field Exec 2',
          'created_by_role': 'executive',
          'collection_amount': 950.0,
          'remarks': 'Captured offline prior to staff shift handover',
          'quarantine_reason': 'Captured offline prior to executive deactivation window',
          'status': 'quarantined',
          'item_count': 2,
          'total_qty': 3,
          'total_loose_qty': 5,
          'total_pieces': 80,
          'created_at': isoAgo(0, 4),
          'items': [
            {
              'item_id': 'demo-qbi-01',
              'product_id': 'demo-prod-01',
              'product_name': 'Yellow Wash Powder 1kg',
              'unit': 'Bag',
              'pack_size': 25,
              'secondary_unit': 'Pkt',
              'quantity': 2,
              'loose_quantity': 5,
              'total_pieces': 55,
            },
            {
              'item_id': 'demo-qbi-02',
              'product_id': 'demo-prod-08',
              'product_name': 'Pure Rock Salt 1kg',
              'unit': 'Bag',
              'pack_size': 25,
              'secondary_unit': 'Pkt',
              'quantity': 1,
              'loose_quantity': 0,
              'total_pieces': 25,
            },
          ],
        },
      ]);

    _notifications
      ..clear()
      ..addAll([
        {
          'id': 'demo-notif-01',
          'type': 'booking.quarantined',
          'title': 'Quarantined Offline Order Waiting',
          'body': 'BP-QUAR-098 for Demo Daily Needs 6 was salvaged under Option B and needs Admin review.',
          'data': {'booking_id': 'demo-quar-01', 'booking_no': 'BP-QUAR-098'},
          'read': false,
          'created_at': isoAgo(0, 1),
        },
        {
          'id': 'demo-notif-02',
          'type': 'booking.submitted',
          'title': 'New Order Submitted',
          'body': 'Demo Executive booked BP-DEMO-102 for Demo Traders 4 (5 units + 6 loose, ₹1,800 collected).',
          'data': {'booking_id': 'demo-b-02', 'booking_no': 'BP-DEMO-102'},
          'read': false,
          'created_at': isoAgo(0, 2),
        },
        {
          'id': 'demo-notif-03',
          'type': 'booking.submitted',
          'title': 'New Order Submitted',
          'body': 'Demo Executive booked BP-DEMO-101 for Demo Store 1 (4 units + 12 loose).',
          'data': {'booking_id': 'demo-b-01', 'booking_no': 'BP-DEMO-101'},
          'read': true,
          'created_at': isoAgo(0, 3),
        },
      ]);
  }

  static String _nextId(String prefix) {
    _idCounter++;
    return '$prefix-$_idCounter';
  }

  static Map<String, dynamic>? findAccountByUsername(String username) {
    ensureInitialized();
    final clean = username.trim().toLowerCase();
    for (final entry in _accounts.values) {
      final aliases = (entry['aliases'] as List<dynamic>).map((e) => e.toString().toLowerCase());
      if (aliases.contains(clean)) {
        return Map<String, dynamic>.from(entry);
      }
    }
    return null;
  }

  static Map<String, dynamic> profileForRole(String role) {
    ensureInitialized();
    final key = _accounts.containsKey(role) ? role : 'executive';
    return Map<String, dynamic>.from(_accounts[key]!);
  }

  static ({bool success, Map<String, dynamic>? user, String? error, String? code}) authenticate({
    required String username,
    String? mpin,
    String? password,
  }) {
    final acc = findAccountByUsername(username);
    if (acc == null) {
      return (
        success: false,
        user: null,
        error: 'Unknown demo user. Use demo_admin, demo_manager, or demo_exec.',
        code: 'DEMO_USER_NOT_FOUND',
      );
    }

    if (mpin != null && mpin.isNotEmpty) {
      if (mpin == acc['mpin']) {
        return (success: true, user: acc, error: null, code: null);
      }
      return (
        success: false,
        user: null,
        error: 'Incorrect demo MPIN. Use 123456 for any demo role.',
        code: 'INVALID_CREDENTIALS',
      );
    }

    if (password != null && password.isNotEmpty) {
      if (password == acc['password']) {
        return (success: true, user: acc, error: null, code: null);
      }
      return (
        success: false,
        user: null,
        error: 'Incorrect demo password. Use "password" for any demo role.',
        code: 'INVALID_CREDENTIALS',
      );
    }

    return (
      success: false,
      user: null,
      error: 'Enter demo MPIN (123456) or password ("password").',
      code: 'CREDENTIALS_REQUIRED',
    );
  }

  static bool updateMpin({
    required String userId,
    required String newMpin,
  }) {
    ensureInitialized();
    for (final key in _accounts.keys) {
      if (_accounts[key]!['id'] == userId) {
        _accounts[key]!['mpin'] = newMpin;
        _accounts[key]!['has_mpin'] = true;
        return true;
      }
    }
    return false;
  }

  static bool updatePassword({
    required String userId,
    required String newPassword,
  }) {
    ensureInitialized();
    for (final key in _accounts.keys) {
      if (_accounts[key]!['id'] == userId) {
        _accounts[key]!['password'] = newPassword;
        return true;
      }
    }
    return false;
  }

  // ---- Master Read & Write Operations ----

  static Map<String, dynamic> get counts {
    ensureInitialized();
    return {
      'beats': _beats.length,
      'areas': _areas.length,
      'parties': _parties.length,
      'products': _products.length,
      'executives': _executives.length,
    };
  }

  static List<Map<String, dynamic>> get beats {
    ensureInitialized();
    return _beats.map((b) => Map<String, dynamic>.from(b)).toList();
  }

  static Map<String, dynamic> createBeat({required String name, String? code}) {
    ensureInitialized();
    final record = {
      'id': _nextId('demo-beat'),
      'tenant_id': tenantId,
      'name': name,
      'code': code ?? '',
      'is_active': true,
      'parties_count': 0,
    };
    _beats.add(record);
    return Map<String, dynamic>.from(record);
  }

  static Map<String, dynamic> updateBeat({
    required String id,
    required String name,
    String? code,
    bool? isActive,
  }) {
    ensureInitialized();
    final idx = _beats.indexWhere((b) => b['id'] == id);
    if (idx != -1) {
      _beats[idx] = {
        ..._beats[idx],
        'name': name,
        'code': code ?? '',
        if (isActive != null) 'is_active': isActive,
      };
      return Map<String, dynamic>.from(_beats[idx]);
    }
    return {'id': id, 'name': name, 'code': code ?? ''};
  }

  static List<Map<String, dynamic>> getAreas({String? beatId}) {
    ensureInitialized();
    return _areas
        .where((a) => beatId == null || a['beat_id'] == beatId)
        .map((a) => Map<String, dynamic>.from(a))
        .toList();
  }

  static Map<String, dynamic> createArea({required String beatId, required String name}) {
    ensureInitialized();
    final record = {
      'id': _nextId('demo-area'),
      'tenant_id': tenantId,
      'beat_id': beatId,
      'name': name,
      'is_active': true,
    };
    _areas.add(record);
    return Map<String, dynamic>.from(record);
  }

  static Map<String, dynamic> updateArea({
    required String id,
    required String beatId,
    required String name,
    bool? isActive,
  }) {
    ensureInitialized();
    final idx = _areas.indexWhere((a) => a['id'] == id);
    if (idx != -1) {
      _areas[idx] = {
        ..._areas[idx],
        'beat_id': beatId,
        'name': name,
        if (isActive != null) 'is_active': isActive,
      };
      return Map<String, dynamic>.from(_areas[idx]);
    }
    return {'id': id, 'beat_id': beatId, 'name': name};
  }

  static Map<String, dynamic> bulkUploadBeats(List<Map<String, dynamic>> rows) {
    ensureInitialized();
    int imported = 0;
    for (final r in rows) {
      final beatName = (r['beat_name'] ?? r['name'] ?? '').toString().trim();
      if (beatName.isEmpty) continue;
      var existing = _beats.where((b) => b['name'].toString().toLowerCase() == beatName.toLowerCase()).firstOrNull;
      existing ??= createBeat(name: beatName, code: r['code']?.toString());
      final areaName = r['area_name']?.toString().trim() ?? '';
      if (areaName.isNotEmpty) {
        final hasArea = _areas.any((a) =>
            a['beat_id'] == existing!['id'] &&
            a['name'].toString().toLowerCase() == areaName.toLowerCase());
        if (!hasArea) {
          createArea(beatId: existing['id'].toString(), name: areaName);
        }
      }
      imported++;
    }
    return {'imported': imported, 'errors': <dynamic>[]};
  }

  static List<Map<String, dynamic>> get products {
    ensureInitialized();
    final list = _products.map((p) => Map<String, dynamic>.from(p)).toList();
    list.sort((a, b) => ((a['sort_order'] as num?)?.toInt() ?? 0)
        .compareTo((b['sort_order'] as num?)?.toInt() ?? 0));
    return list;
  }

  static Map<String, dynamic> createProduct({
    required String name,
    String? categoryId,
    String? sku,
    String? shortName,
    String unit = 'box',
    int packSize = 1,
    String secondaryUnit = 'Nos',
    int sortOrder = 0,
  }) {
    ensureInitialized();
    final cat = (categoryId != null && categoryId.isNotEmpty)
        ? _demoCategories.where((c) => c['id'] == categoryId).firstOrNull
        : null;
    final record = {
      'id': _nextId('demo-prod'),
      'tenant_id': tenantId,
      if (categoryId != null && categoryId.isNotEmpty) 'category_id': categoryId,
      if (cat != null) 'category': {'id': cat['id'], 'name': cat['name'], 'code': cat['code'], 'color_hex': cat['color_hex']},
      if (sku != null && sku.isNotEmpty) 'sku': sku.toUpperCase(),
      'name': name,
      'short_name': (shortName != null && shortName.trim().isNotEmpty)
          ? shortName.trim()
          : (name.length > 10 ? name.substring(0, 10) : name),
      'unit': unit,
      'pack_size': packSize,
      'secondary_unit': secondaryUnit,
      'sort_order': sortOrder,
      'has_bookings': false,
      'is_active': true,
    };
    _products.add(record);
    return Map<String, dynamic>.from(record);
  }

  static Map<String, dynamic> updateProduct({
    required String id,
    required String name,
    String? categoryId,
    bool updateCategory = false,
    String? sku,
    String? shortName,
    String? unit,
    int? packSize,
    String? secondaryUnit,
    int? sortOrder,
    bool? isActive,
  }) {
    ensureInitialized();
    final idx = _products.indexWhere((p) => p['id'] == id);
    if (idx != -1) {
      final cat = (updateCategory && categoryId != null && categoryId.isNotEmpty)
          ? _demoCategories.where((c) => c['id'] == categoryId).firstOrNull
          : null;
      _products[idx] = {
        ..._products[idx],
        'name': name,
        if (updateCategory) 'category_id': (categoryId != null && categoryId.isNotEmpty) ? categoryId : null,
        if (updateCategory) 'category': cat == null ? null : {'id': cat['id'], 'name': cat['name'], 'code': cat['code'], 'color_hex': cat['color_hex']},
        if (sku != null) 'sku': sku.trim().isEmpty ? null : sku.trim().toUpperCase(),
        if (shortName != null) 'short_name': shortName.trim().isEmpty ? null : shortName.trim(),
        if (unit != null) 'unit': unit,
        if (packSize != null) 'pack_size': packSize,
        if (secondaryUnit != null) 'secondary_unit': secondaryUnit,
        if (sortOrder != null) 'sort_order': sortOrder,
        if (isActive != null) 'is_active': isActive,
      };
      return Map<String, dynamic>.from(_products[idx]);
    }
    return {'id': id, 'name': name};
  }

  static Map<String, dynamic> bulkUploadProducts(List<Map<String, dynamic>> rows) {
    ensureInitialized();
    int imported = 0;
    for (final r in rows) {
      final name = r['name']?.toString().trim() ?? '';
      if (name.isEmpty) continue;
      createProduct(
        name: name,
        unit: r['unit']?.toString() ?? 'Box',
        packSize: (r['pack_size'] as num?)?.toInt() ?? 1,
        secondaryUnit: r['secondary_unit']?.toString() ?? 'Nos',
        sortOrder: (r['sort_order'] as num?)?.toInt() ?? (_products.length + 1),
      );
      imported++;
    }
    return {'imported': imported, 'errors': <dynamic>[]};
  }

  static List<Map<String, dynamic>> getParties({String? beatId, String? areaId}) {
    ensureInitialized();
    return _parties.where((p) {
      if (beatId != null && p['beat_id'] != beatId) return false;
      if (areaId != null && p['area_id'] != areaId) return false;
      return true;
    }).map((p) => Map<String, dynamic>.from(p)).toList();
  }

  static Map<String, dynamic> createParty({
    required String beatId,
    String? areaId,
    required String name,
    String? ownerName,
    String? phone,
    String? address,
  }) {
    ensureInitialized();
    final beat = _beats.where((b) => b['id'] == beatId).firstOrNull;
    final cleanArea = (areaId != null && areaId.trim().isNotEmpty) ? areaId.trim() : null;
    final area = cleanArea != null ? _areas.where((a) => a['id'] == cleanArea).firstOrNull : null;
    final record = {
      'id': _nextId('demo-party'),
      'tenant_id': tenantId,
      'beat_id': beatId,
      'area_id': cleanArea,
      'beat': beat != null ? {'id': beat['id'], 'name': beat['name']} : null,
      'area': area != null ? {'id': area['id'], 'name': area['name']} : null,
      'name': name,
      'owner_name': ownerName ?? '',
      'phone': phone ?? '+00 00000 10099',
      'address': address ?? '',
      'is_active': true,
    };
    _parties.add(record);
    return Map<String, dynamic>.from(record);
  }

  static Map<String, dynamic> updateParty({
    required String id,
    required String beatId,
    String? areaId,
    required String name,
    String? ownerName,
    String? phone,
    String? address,
    bool? isActive,
  }) {
    ensureInitialized();
    final beat = _beats.where((b) => b['id'] == beatId).firstOrNull;
    final cleanArea = (areaId != null && areaId.trim().isNotEmpty) ? areaId.trim() : null;
    final area = cleanArea != null ? _areas.where((a) => a['id'] == cleanArea).firstOrNull : null;
    final idx = _parties.indexWhere((p) => p['id'] == id);
    if (idx != -1) {
      _parties[idx] = {
        ..._parties[idx],
        'beat_id': beatId,
        'area_id': cleanArea,
        'beat': beat != null ? {'id': beat['id'], 'name': beat['name']} : null,
        'area': area != null ? {'id': area['id'], 'name': area['name']} : null,
        'name': name,
        'owner_name': ownerName ?? '',
        'phone': phone ?? '',
        'address': address ?? '',
        if (isActive != null) 'is_active': isActive,
      };
      return Map<String, dynamic>.from(_parties[idx]);
    }
    return {'id': id, 'name': name};
  }

  static Map<String, dynamic> bulkUploadParties(List<Map<String, dynamic>> rows) {
    ensureInitialized();
    int imported = 0;
    for (final r in rows) {
      final name = r['name']?.toString().trim() ?? '';
      if (name.isEmpty) continue;
      final beatName = r['beat_name']?.toString().trim() ?? '';
      var beat = _beats.where((b) => b['name'].toString().toLowerCase() == beatName.toLowerCase()).firstOrNull;
      beat ??= _beats.isNotEmpty ? _beats.first : createBeat(name: beatName.isEmpty ? 'General Beat' : beatName);
      createParty(
        beatId: beat['id'].toString(),
        areaId: null,
        name: name,
        ownerName: r['owner_name']?.toString(),
        phone: r['phone']?.toString() ?? '+00 00000 10099',
        address: r['address']?.toString(),
      );
      imported++;
    }
    return {'imported': imported, 'errors': <dynamic>[]};
  }

  static List<Map<String, dynamic>> get executives {
    ensureInitialized();
    return _executives.map((e) => Map<String, dynamic>.from(e)).toList();
  }

  static Map<String, dynamic> createExecutive({
    required String name,
    required String username,
    String? phone,
  }) {
    ensureInitialized();
    final record = {
      'id': _nextId('demo-user-exec'),
      'tenant_id': tenantId,
      'name': name,
      'username': username,
      'phone': phone ?? '+00 00000 00099',
      'role': 'executive',
      'is_active': true,
    };
    _executives.add(record);
    return Map<String, dynamic>.from(record);
  }

  static Map<String, dynamic> updateExecutive({
    required String id,
    required String name,
    required String username,
    String? phone,
    bool? isActive,
  }) {
    ensureInitialized();
    final idx = _executives.indexWhere((e) => e['id'] == id);
    if (idx != -1) {
      _executives[idx] = {
        ..._executives[idx],
        'name': name,
        'username': username,
        'phone': phone ?? '',
        if (isActive != null) 'is_active': isActive,
      };
      return Map<String, dynamic>.from(_executives[idx]);
    }
    return {'id': id, 'name': name, 'username': username};
  }

  static final List<Map<String, dynamic>> _demoCategories = [
    {'id': 'cat-1', 'name': 'Detergent Powder', 'code': 'DET_POW', 'color_hex': '#2B4C7E', 'sort_order': 1, 'is_active': true, 'products_count': 6},
    {'id': 'cat-2', 'name': 'Soap & Cake', 'code': 'SOAP', 'color_hex': '#EA580C', 'sort_order': 2, 'is_active': true, 'products_count': 5},
    {'id': 'cat-3', 'name': 'Salt & Soda', 'code': 'SALT', 'color_hex': '#16A34A', 'sort_order': 3, 'is_active': true, 'products_count': 3},
    {'id': 'cat-4', 'name': 'Liquid', 'code': 'LIQ', 'color_hex': '#7C3AED', 'sort_order': 4, 'is_active': true, 'products_count': 2},
  ];

  static List<Map<String, dynamic>> get categories {
    ensureInitialized();
    return _demoCategories.map((c) => Map<String, dynamic>.from(c)).toList();
  }

  static Map<String, dynamic> createCategory({
    required String name,
    String? code,
    String colorHex = '#2B4C7E',
    int sortOrder = 0,
    bool isActive = true,
  }) {
    ensureInitialized();
    final cat = <String, dynamic>{
      'id': 'cat-${DateTime.now().millisecondsSinceEpoch}',
      'name': name.trim(),
      'code': (code?.trim().isNotEmpty == true) ? code!.trim().toUpperCase() : null,
      'color_hex': colorHex,
      'sort_order': sortOrder,
      'is_active': isActive,
      'products_count': 0,
    };
    _demoCategories.add(cat);
    return Map<String, dynamic>.from(cat);
  }

  static Map<String, dynamic> updateCategory({
    required String id,
    required String name,
    String? code,
    String? colorHex,
    int? sortOrder,
    bool? isActive,
  }) {
    ensureInitialized();
    final idx = _demoCategories.indexWhere((c) => c['id'] == id);
    if (idx >= 0) {
      _demoCategories[idx] = {
        ..._demoCategories[idx],
        'name': name.trim(),
        if (code != null) 'code': code.trim().isEmpty ? null : code.trim().toUpperCase(),
        if (colorHex != null) 'color_hex': colorHex,
        if (sortOrder != null) 'sort_order': sortOrder,
        if (isActive != null) 'is_active': isActive,
      };
      return Map<String, dynamic>.from(_demoCategories[idx]);
    }
    return {'id': id, 'name': name};
  }

  static Map<String, dynamic> deactivateCategory(String id) {
    ensureInitialized();
    final idx = _demoCategories.indexWhere((c) => c['id'] == id);
    if (idx >= 0) {
      _demoCategories[idx] = {..._demoCategories[idx], 'is_active': false};
      return Map<String, dynamic>.from(_demoCategories[idx]);
    }
    return {'id': id, 'is_active': false};
  }

  static Map<String, dynamic> bulkUploadExecutives(List<Map<String, dynamic>> rows) {
    ensureInitialized();
    int imported = 0;
    for (final r in rows) {
      final name = r['name']?.toString().trim() ?? '';
      final username = r['username']?.toString().trim() ?? '';
      if (name.isEmpty || username.isEmpty) continue;
      createExecutive(name: name, username: username, phone: r['phone']?.toString());
      imported++;
    }
    return {'imported': imported, 'errors': <dynamic>[]};
  }

  // ---- Bookings, Sync & Quarantine Simulation ----

  static List<Map<String, dynamic>> getBookingsSnapshot({String? executiveId}) {
    ensureInitialized();
    return _bookings
        .where((b) {
          if ((b['status']?.toString() ?? '').toLowerCase() == 'cancelled') return false;
          if (executiveId != null && executiveId.isNotEmpty) {
            return b['executive_id']?.toString() == executiveId;
          }
          return true;
        })
        .map((b) => Map<String, dynamic>.from(b))
        .toList();
  }

  static List<Map<String, dynamic>> processSyncBatch(
    List<Map<String, dynamic>> ops, {
    String? actorUserId,
    String? actorName,
  }) {
    ensureInitialized();
    final List<Map<String, dynamic>> results = [];

    for (final op in ops) {
      final opId = op['op_id']?.toString() ?? '';
      final type = op['type']?.toString() ?? '';
      final bookingId = op['booking_id']?.toString() ?? _nextId('demo-b');
      final payload = op['payload'] is Map
          ? Map<String, dynamic>.from(op['payload'] as Map)
          : <String, dynamic>{};

      if (type == 'booking.create') {
        final existingIdx = _bookings.indexWhere((b) => b['id'] == bookingId);
        if (existingIdx != -1) {
          results.add({
            'op_id': opId,
            'status': 'duplicate',
            'booking_id': bookingId,
            'booking_no': _bookings[existingIdx]['booking_no'],
          });
          continue;
        }

        _bookingSeq++;
        final bookingNo = 'BP-DEMO-$_bookingSeq';
        final partyId = payload['party_id']?.toString() ?? '';
        final party = _parties.where((p) => p['id'] == partyId).firstOrNull;
        final beatId = party?['beat_id']?.toString() ?? (_beats.isNotEmpty ? _beats.first['id']?.toString() : '');
        final beat = _beats.where((b) => b['id'] == beatId).firstOrNull;
        final areaId = party?['area_id']?.toString();
        final area = areaId != null ? _areas.where((a) => a['id'] == areaId).firstOrNull : null;

        final rawItems = (payload['items'] is List) ? (payload['items'] as List) : const [];
        final List<Map<String, dynamic>> cleanItems = [];
        int totalQty = 0;
        int totalLoose = 0;
        int totalPieces = 0;

        for (final item in rawItems.whereType<Map>()) {
          final m = Map<String, dynamic>.from(item);
          final q = (m['quantity'] as num?)?.toInt() ?? 0;
          final l = (m['loose_quantity'] as num?)?.toInt() ?? 0;
          final ps = ((m['pack_size'] as num?)?.toInt() ?? 1).clamp(1, 999999);
          totalQty += q;
          totalLoose += l;
          totalPieces += (q * ps) + l;
          cleanItems.add({
            ...m,
            'quantity': q,
            'loose_quantity': l,
            'total_pieces': (q * ps) + l,
          });
        }

        final execId = payload['executive_id']?.toString() ?? actorUserId ?? 'demo-user-exec';
        final execRec = _executives.where((e) => e['id'] == execId).firstOrNull;
        final execName = execRec?['name']?.toString() ?? actorName ?? 'Demo Executive';
        final collectionAmt = (payload['collection_amount'] as num?)?.toDouble() ?? 0.0;

        final record = {
          'id': bookingId,
          'booking_no': bookingNo,
          'booking_date': DateFormat('yyyy-MM-dd').format(DateTime.now()),
          'party_id': partyId,
          'party_name': party?['name']?.toString() ?? 'Demo Retailer',
          'beat_id': beatId,
          'beat_name': beat?['name']?.toString() ?? 'Route Beat',
          'area_id': areaId,
          'area_name': area?['name']?.toString(),
          'executive_id': execId,
          'executive_name': execName,
          'created_by_name': execName,
          'created_by_role': 'executive',
          'collection_amount': collectionAmt,
          'remarks': payload['remarks']?.toString() ?? '',
          'status': 'synced',
          'version': 1,
          'item_count': cleanItems.length,
          'total_qty': totalQty,
          'total_loose_qty': totalLoose,
          'total_pieces': totalPieces,
          'created_at': DateTime.now().toUtc().toIso8601String(),
          'items': cleanItems,
        };

        _bookings.insert(0, record);
        _notifications.insert(0, {
          'id': _nextId('demo-notif'),
          'type': 'booking.submitted',
          'title': 'New Order Submitted',
          'body': '$execName booked $bookingNo for ${record['party_name']} ($totalQty units).',
          'data': {'booking_id': bookingId, 'booking_no': bookingNo},
          'read': false,
          'created_at': DateTime.now().toUtc().toIso8601String(),
        });

        results.add({
          'op_id': opId,
          'status': 'applied',
          'booking_id': bookingId,
          'booking_no': bookingNo,
        });
      } else if (type == 'booking.cancel') {
        final idx = _bookings.indexWhere((b) => b['id'] == bookingId);
        if (idx != -1) {
          final bNo = _bookings[idx]['booking_no']?.toString() ?? bookingId;
          final partyName = _bookings[idx]['party_name']?.toString() ?? 'Retailer';
          _bookings.removeAt(idx);
          _notifications.insert(0, {
            'id': _nextId('demo-notif'),
            'type': 'booking.cancelled',
            'title': 'Booking Cancelled',
            'body': '$bNo ($partyName) was cancelled (${payload['reason'] ?? 'Executive request'}).',
            'data': {'booking_id': bookingId, 'booking_no': bNo},
            'read': false,
            'created_at': DateTime.now().toUtc().toIso8601String(),
          });
        }
        results.add({'op_id': opId, 'status': 'applied', 'booking_id': bookingId});
      } else {
        results.add({'op_id': opId, 'status': 'applied', 'booking_id': bookingId});
      }
    }

    return results;
  }

  static List<Map<String, dynamic>> getQuarantinedBookings() {
    ensureInitialized();
    return _quarantinedBookings.map((q) => Map<String, dynamic>.from(q)).toList();
  }

  static void approveQuarantinedBooking(String id) {
    ensureInitialized();
    final idx = _quarantinedBookings.indexWhere((q) => q['id'] == id);
    if (idx == -1) return;
    final rescued = Map<String, dynamic>.from(_quarantinedBookings.removeAt(idx));
    _bookingSeq++;
    rescued['booking_no'] = 'BP-DEMO-$_bookingSeq';
    rescued['status'] = 'synced';
    rescued['version'] = 1;
    _bookings.insert(0, rescued);
  }

  static void discardQuarantinedBooking(String id) {
    ensureInitialized();
    _quarantinedBookings.removeWhere((q) => q['id'] == id);
  }

  // ---- Notifications ----

  static Map<String, dynamic> getNotifications() {
    ensureInitialized();
    final items = _notifications.map((n) => Map<String, dynamic>.from(n)).toList();
    final unread = items.where((n) => n['read'] != true).length;
    return {
      'items': items,
      'unread_count': unread,
      'total': items.length,
    };
  }

  static void markNotificationRead(String id) {
    ensureInitialized();
    final idx = _notifications.indexWhere((n) => n['id'] == id);
    if (idx != -1) {
      _notifications[idx] = {..._notifications[idx], 'read': true};
    }
  }

  static void markAllNotificationsRead() {
    ensureInitialized();
    for (int i = 0; i < _notifications.length; i++) {
      _notifications[i] = {..._notifications[i], 'read': true};
    }
  }

  // ---- Dynamic Dashboard Overview ----

  static Map<String, dynamic> getDashboardOverview({
    String period = 'week',
    String? role,
    String? userId,
  }) {
    ensureInitialized();
    final now = DateTime.now();
    final todayStr = DateFormat('yyyy-MM-dd').format(now);
    final weekCutoff = DateTime(now.year, now.month, now.day).subtract(const Duration(days: 6));
    final monthStart = DateTime(now.year, now.month, 1);

    final scoped = getBookingsSnapshot(
      executiveId: (role == 'executive' && userId != null) ? userId : null,
    );

    int toInt(dynamic v) => v is num ? v.toInt() : (int.tryParse(v?.toString() ?? '') ?? 0);

    final todayList = scoped.where((b) => (b['booking_date']?.toString() ?? '').startsWith(todayStr)).toList();
    final weekList = scoped.where((b) {
      final d = DateTime.tryParse(b['booking_date']?.toString() ?? '');
      return d != null && !d.isBefore(weekCutoff);
    }).toList();
    final monthList = scoped.where((b) {
      final d = DateTime.tryParse(b['booking_date']?.toString() ?? '');
      return d != null && !d.isBefore(monthStart);
    }).toList();

    final periodList = period == 'day' ? todayList : (period == 'month' ? monthList : weekList);

    // Build chart bars
    final List<Map<String, dynamic>> chart = [];
    if (period == 'day') {
      final Map<String, ({int orders, int units})> byBeat = {};
      for (final b in todayList) {
        final beatName = (b['beat_name']?.toString() ?? 'Route').split(' ').first;
        final prev = byBeat[beatName] ?? (orders: 0, units: 0);
        byBeat[beatName] = (orders: prev.orders + 1, units: prev.units + toInt(b['total_qty']));
      }
      if (byBeat.isEmpty) {
        chart.add({'label': 'Today', 'orders': 0, 'units': 0});
      } else {
        byBeat.forEach((k, v) => chart.add({'label': k, 'orders': v.orders, 'units': v.units}));
      }
    } else if (period == 'month') {
      final Map<int, ({int orders, int units})> byWeek = {1: (orders: 0, units: 0), 2: (orders: 0, units: 0), 3: (orders: 0, units: 0), 4: (orders: 0, units: 0)};
      for (final b in monthList) {
        final d = DateTime.tryParse(b['booking_date']?.toString() ?? '');
        if (d == null) continue;
        final w = ((d.day - 1) ~/ 7 + 1).clamp(1, 4);
        final prev = byWeek[w]!;
        byWeek[w] = (orders: prev.orders + 1, units: prev.units + toInt(b['total_qty']));
      }
      byWeek.forEach((w, v) => chart.add({'label': 'W$w', 'orders': v.orders, 'units': v.units}));
    } else {
      for (int i = 5; i >= 0; i--) {
        final day = now.subtract(Duration(days: i));
        final ds = DateFormat('yyyy-MM-dd').format(day);
        final dayLabel = i == 0 ? 'Today' : DateFormat('E').format(day);
        final dayItems = weekList.where((b) => (b['booking_date']?.toString() ?? '').startsWith(ds));
        chart.add({
          'label': dayLabel,
          'orders': dayItems.length,
          'units': dayItems.fold<int>(0, (s, b) => s + toInt(b['total_qty'])),
        });
      }
    }

    // Aggregate top products and retailers
    final Map<String, Map<String, dynamic>> productAgg = {};
    final Map<String, Map<String, dynamic>> retailerAgg = {};
    for (final b in periodList) {
      final pName = b['party_name']?.toString() ?? 'Demo Store';
      final beatName = b['beat_name']?.toString() ?? 'Route';
      retailerAgg.putIfAbsent(pName, () => {'party_name': pName, 'beat_name': beatName, 'booking_count': 0, 'total_qty': 0});
      retailerAgg[pName]!['booking_count'] = toInt(retailerAgg[pName]!['booking_count']) + 1;
      retailerAgg[pName]!['total_qty'] = toInt(retailerAgg[pName]!['total_qty']) + toInt(b['total_qty']);

      final items = b['items'];
      if (items is List) {
        for (final raw in items.whereType<Map>()) {
          final iName = raw['product_name']?.toString() ?? 'Item';
          final iUnit = raw['unit']?.toString() ?? 'Unit';
          productAgg.putIfAbsent(iName, () => {'name': iName, 'unit': iUnit, 'booking_count': 0, 'total_qty': 0});
          productAgg[iName]!['booking_count'] = toInt(productAgg[iName]!['booking_count']) + 1;
          productAgg[iName]!['total_qty'] = toInt(productAgg[iName]!['total_qty']) + toInt(raw['quantity']);
        }
      }
    }

    final topProducts = productAgg.values.toList()
      ..sort((a, b) => toInt(b['total_qty']).compareTo(toInt(a['total_qty'])));
    final topRetailers = retailerAgg.values.toList()
      ..sort((a, b) => toInt(b['total_qty']).compareTo(toInt(a['total_qty'])));

    return {
      'summary': {
        'today_orders': todayList.length,
        'today_units': todayList.fold<int>(0, (s, b) => s + toInt(b['total_qty'])),
        'week_orders': weekList.length,
        'week_units': weekList.fold<int>(0, (s, b) => s + toInt(b['total_qty'])),
        'month_orders': monthList.length,
        'month_units': monthList.fold<int>(0, (s, b) => s + toInt(b['total_qty'])),
      },
      'chart': chart,
      'today_orders': todayList.take(5).toList(),
      'top_products': topProducts.take(5).toList(),
      'top_retailers': topRetailers.take(5).toList(),
    };
  }

  static Map<String, dynamic> exportMyData({
    required String userId,
    required String name,
    required String username,
    required String role,
    String? phone,
  }) {
    return {
      'dpdp_section': 'Section 11 Data Access Copy (Demo Mode)',
      'organization': tenantName,
      'user': {
        'id': userId,
        'name': name,
        'username': username,
        'role': role,
        'phone': phone ?? '+00 00000 00000',
      },
      'exported_at': DateTime.now().toUtc().toIso8601String(),
      'note': 'Offline demo profile snapshot (no real personal data).',
    };
  }
}
