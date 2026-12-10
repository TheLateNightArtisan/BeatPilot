import 'dart:convert';
import 'package:archive/archive.dart';
import 'package:beatpilot_mobile/core/services/booking_register_export_service.dart';
import 'package:beatpilot_mobile/domain/models/booking_draft.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  group('Offline Daily & Weekly Register Export Tests', () {
    test('BookingDraft is valid without areaId and stores rupee collectionAmount', () {
      final draft = BookingDraft(
        collectionAmount: 1450.50,
      )
        ..setParty(
          bId: 'beat-1',
          bName: 'Station Beat',
          aId: null,
          aName: null,
          pId: 'party-1',
          pName: 'Ganesh Provision',
        )
        ..updateQuantity('p1', 'Nirma Yellow Powder 2kg', 'Bag', 0, looseQuantity: 3, packSize: 12);

      expect(draft.isValid, true);
      expect(draft.areaId, isNull);
      expect(draft.collectionAmount, 1450.50);
    });

    test('RegisterQtyPair formats 3 / 0.12 / 1.12 cleanly and rolls over loose >= packSize', () {
      expect(const RegisterQtyPair(main: 3, loose: 0).format(), '3');
      expect(const RegisterQtyPair(main: 0, loose: 12).format(), '0.12');
      expect(const RegisterQtyPair(main: 0, loose: 24).format(), '0.24');
      expect(const RegisterQtyPair(main: 1, loose: 12).format(), '1.12');
      expect(const RegisterQtyPair().format(), '');
      expect(const RegisterQtyPair().format(showZero: true), '0');

      final rolled = const RegisterQtyPair(main: 1, loose: 13).normalized(12);
      expect(rolled.main, 2);
      expect(rolled.loose, 1);
      expect(rolled.format(), '2.1');
    });

    test('buildOfflineRegister generates valid A4 Landscape PDF and XLSX with multi-day & totals', () async {
      final products = [
        {'id': 'p1', 'name': 'Nirma Yellow Powder 2kg', 'unit': 'Bag', 'pack_size': 12, 'sort_order': 1},
        {'id': 'p2', 'name': 'Nirma Salt 1kg', 'unit': 'Bag', 'pack_size': 25, 'sort_order': 2},
      ];

      final bookings = [
        {
          'id': 'b1',
          'booking_date': '2026-12-09',
          'party_name': 'Ganesh Provision',
          'beat_id': 'beat-1',
          'beat_name': 'Station Beat',
          'area_name': '',
          'collection_amount': 1450.0,
          'status': 'pending',
          'items': [
            {'product_id': 'p1', 'product_name': 'Nirma Yellow Powder 2kg', 'quantity': 0, 'loose_quantity': 3, 'pack_size': 12},
            {'product_id': 'p2', 'product_name': 'Nirma Salt 1kg', 'quantity': 1, 'loose_quantity': 0, 'pack_size': 25},
          ],
        },
        {
          'id': 'b2',
          'booking_date': '2026-12-10',
          'party_name': 'Patel Mart',
          'beat_id': 'beat-1',
          'beat_name': 'Station Beat',
          'area_name': '',
          'collection_amount': 980.0,
          'status': 'synced',
          'items': [
            {'product_id': 'p1', 'product_name': 'Nirma Yellow Powder 2kg', 'quantity': 1, 'loose_quantity': 0, 'pack_size': 12},
            {'product_id': 'p2', 'product_name': 'Nirma Salt 1kg', 'quantity': 0, 'loose_quantity': 12, 'pack_size': 25},
          ],
        },
      ];

      final pdfBytes = await BookingRegisterExportService.buildOfflineRegister(
        format: 'pdf',
        period: 'weekly',
        fromDate: '2026-12-09',
        toDate: '2026-12-10',
        tenantName: 'Nirma Distributors',
        executiveName: 'Ramesh Patel',
        beatLabel: 'Station Beat',
        beatId: 'beat-1',
        products: products,
        bookings: bookings,
      );
      expect(utf8.decode(pdfBytes.take(5).toList(), allowMalformed: true), '%PDF-');

      final xlsxBytes = await BookingRegisterExportService.buildOfflineRegister(
        format: 'xlsx',
        period: 'weekly',
        fromDate: '2026-12-09',
        toDate: '2026-12-10',
        tenantName: 'Nirma Distributors',
        executiveName: 'Ramesh Patel',
        beatLabel: 'Station Beat',
        beatId: 'beat-1',
        products: products,
        bookings: bookings,
      );

      final decodedZip = ZipDecoder().decodeBytes(xlsxBytes);
      final sheetFile = decodedZip.files.firstWhere((f) => f.name == 'xl/worksheets/sheet1.xml');
      final sheetXml = utf8.decode(sheetFile.content as List<int>);
      expect(sheetXml, contains('Ganesh Provision'));
      expect(sheetXml, contains('Patel Mart'));
      expect(sheetXml, contains('0.12'));
      expect(sheetXml, contains('1.12'));
      expect(sheetXml, contains('orientation="landscape"'));
    });
  });
}
