import 'package:flutter_test/flutter_test.dart';
import 'package:beatpilot_mobile/domain/models/booking_draft.dart';
import 'package:beatpilot_mobile/presentation/providers/booking_provider.dart';

void main() {
  group('BookingDraft Unit Tests', () {
    test('draft is invalid when empty', () {
      final draft = BookingDraft();
      expect(draft.isValid, false);
      expect(draft.totalItems, 0);
      expect(draft.totalQuantity, 0);
    });

    test('selecting party and adding positive items makes draft valid', () {
      final draft = BookingDraft();
      draft.setParty(
        bId: 'beat-001',
        bName: 'Station Road Beat',
        aId: 'area-001',
        aName: 'Civil Lines',
        pId: 'party-001',
        pName: 'Sharma General Store',
      );

      expect(draft.isValid, false); // No items yet

      draft.updateQuantity('prod-001', 'Parle-G 100g', 'pkt', 10);
      draft.updateQuantity('prod-002', 'Britannia Marie Gold', 'pkt', 5);

      expect(draft.isValid, true);
      expect(draft.totalItems, 2);
      expect(draft.totalQuantity, 15);
    });

    test('setting quantity to 0 removes product from draft', () {
      final draft = BookingDraft();
      draft.updateQuantity('prod-001', 'Parle-G 100g', 'pkt', 10);
      expect(draft.totalItems, 1);

      draft.updateQuantity('prod-001', 'Parle-G 100g', 'pkt', 0);
      expect(draft.totalItems, 0);
      expect(draft.totalQuantity, 0);
    });

    test('smart quantity parsing handles .24, 1.24, and full integers correctly', () {
      // 1 Bag = 48 Nos
      final p1 = BookingItemDraft.parseSmartInput('.24', 48);
      expect(p1.units, 0);
      expect(p1.loose, 24);

      final p2 = BookingItemDraft.parseSmartInput('1.24', 48);
      expect(p2.units, 1);
      expect(p2.loose, 24);

      final p3 = BookingItemDraft.parseSmartInput('2', 48);
      expect(p3.units, 2);
      expect(p3.loose, 0);

      // Roll over: 1 Bag + 48 Nos -> 2 Bags
      final p4 = BookingItemDraft.parseSmartInput('1.48', 48);
      expect(p4.units, 2);
      expect(p4.loose, 0);

      // Direct loose overflow: .50 with pack size 48 -> 1 unit + 2 loose
      final p5 = BookingItemDraft.parseSmartInput('.50', 48);
      expect(p5.units, 1);
      expect(p5.loose, 2);
    });

    test('direct loose quantity typing and rollover calculations', () {
      final item = BookingItemDraft(
        productId: 'p-loose-1',
        productName: 'Biscuits Box',
        unit: 'Box',
        packSize: 24,
        secondaryUnit: 'Pcs',
        quantity: 0,
        looseQuantity: 12,
      );
      expect(item.looseQuantity, 12);
      expect(item.quantity, 0);
      expect(item.totalPieces, 12);
      expect(item.displayQuantity, '12 Pcs');

      // Add full boxes
      item.quantity = 3;
      expect(item.totalPieces, (3 * 24) + 12); // 84
      expect(item.displayQuantity, '3 Box + 12 Pcs');
    });

    test('item draft displays correct formatting for full and loose units', () {
      final itemFullAndLoose = BookingItemDraft(
        productId: 'p1',
        productName: 'Nirma Pink Soap',
        unit: 'Box',
        packSize: 48,
        secondaryUnit: 'Nos',
        quantity: 1,
        looseQuantity: 24,
      );
      expect(itemFullAndLoose.displayQuantity, '1 Box + 24 Nos');
      expect(itemFullAndLoose.totalPieces, 72);

      final itemLooseOnly = BookingItemDraft(
        productId: 'p2',
        productName: 'Nirma Yellow Powder',
        unit: 'Bag',
        packSize: 56,
        secondaryUnit: 'Nos',
        quantity: 0,
        looseQuantity: 28,
      );
      expect(itemLooseOnly.displayQuantity, '28 Nos');
      expect(itemLooseOnly.totalPieces, 28);
    });
  });

  group('BookingNotifier Unit Tests', () {
    test('notifier manages item increments and decrements', () {
      final notifier = BookingNotifier();

      notifier.incrementQuantity('prod-001', 'Soap 50g', 'pcs');
      notifier.incrementQuantity('prod-001', 'Soap 50g', 'pcs');
      expect(notifier.totalQuantity, 2);

      notifier.decrementQuantity('prod-001', 'Soap 50g', 'pcs');
      expect(notifier.totalQuantity, 1);

      notifier.decrementQuantity('prod-001', 'Soap 50g', 'pcs');
      expect(notifier.totalQuantity, 0);
      expect(notifier.totalItems, 0);
    });

    test('buildCreateOperation produces valid sync push payload', () {
      final notifier = BookingNotifier();
      notifier.selectParty(
        beatId: 'beat-1',
        beatName: 'Central Beat',
        areaId: 'area-1',
        areaName: 'Downtown',
        partyId: 'party-1',
        partyName: 'Apex Grocers',
      );
      notifier.setProductQuantity('prod-1', 'Biscuits', 'pkt', 8);
      notifier.setRemarks('Urgent morning delivery');

      final op = notifier.buildCreateOperation(
        tenantId: 'tenant-123',
        executiveId: 'exec-456',
      );

      expect(op['type'], 'booking.create');
      expect(op['op_id'], isNotEmpty);
      expect(op['booking_id'], isNotEmpty);
      expect(op['payload']['party_id'], 'party-1');
      expect(op['payload']['remarks'], 'Urgent morning delivery');
      expect(op['payload']['items'], hasLength(1));
      expect(op['payload']['items'][0]['quantity'], 8);
    });
  });
}
