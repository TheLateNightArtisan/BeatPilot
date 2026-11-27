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
