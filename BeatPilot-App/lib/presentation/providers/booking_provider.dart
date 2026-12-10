import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:uuid/uuid.dart';
import '../../domain/models/booking_draft.dart';

final bookingRevisionProvider = StateProvider<int>((ref) => 0);

class BookingNotifier extends ChangeNotifier {
  final BookingDraft _draft = BookingDraft();

  BookingDraft get draft => _draft;

  int get totalItems => _draft.totalItems;
  int get totalQuantity => _draft.totalQuantity;
  bool get isValid => _draft.isValid;

  void selectParty({
    required String beatId,
    required String beatName,
    String? areaId,
    String? areaName,
    required String partyId,
    required String partyName,
  }) {
    _draft.setParty(
      bId: beatId,
      bName: beatName,
      aId: areaId,
      aName: areaName,
      pId: partyId,
      pName: partyName,
    );
    notifyListeners();
  }

  void setProductQuantity(String productId, String productName, String? unit, int quantity) {
    _draft.updateQuantity(productId, productName, unit, quantity);
    notifyListeners();
  }

  void incrementQuantity(String productId, String productName, String? unit) {
    final current = _draft.items[productId]?.quantity ?? 0;
    _draft.updateQuantity(productId, productName, unit, current + 1);
    notifyListeners();
  }

  void decrementQuantity(String productId, String productName, String? unit) {
    final current = _draft.items[productId]?.quantity ?? 0;
    if (current > 0) {
      _draft.updateQuantity(productId, productName, unit, current - 1);
      notifyListeners();
    }
  }

  void setRemarks(String remarks) {
    _draft.remarks = remarks;
    notifyListeners();
  }

  void setCollectionAmount(double amount) {
    _draft.collectionAmount = amount < 0 ? 0 : amount;
    notifyListeners();
  }

  Map<String, dynamic> buildCreateOperation({
    required String tenantId,
    required String executiveId,
  }) {
    final bookingId = const Uuid().v4();
    final opId = const Uuid().v4();
    final now = DateTime.now().toUtc().toIso8601String();

    return {
      'op_id': opId,
      'type': 'booking.create',
      'booking_id': bookingId,
      'device_created_at': now,
      'payload': {
        'party_id': _draft.partyId,
        'remarks': _draft.remarks,
        'collection_amount': _draft.collectionAmount,
        'executive_id': executiveId,
        'items': _draft.items.values.map((i) => {
          'item_id': const Uuid().v4(),
          'product_id': i.productId,
          'product_name': i.productName,
          'unit': i.unit,
          'quantity': i.quantity,
        }).toList(),
      },
    };
  }

  void reset() {
    _draft.clear();
    notifyListeners();
  }
}
