class BookingItemDraft {
  final String productId;
  final String productName;
  final String unit;
  int quantity;

  BookingItemDraft({
    required this.productId,
    required this.productName,
    String? unit,
    required this.quantity,
  }) : unit = unit ?? 'unit';

  Map<String, dynamic> toJson() => {
    'product_id': productId,
    'product_name': productName,
    'unit': unit,
    'quantity': quantity,
  };
}

class BookingDraft {
  String? beatId;
  String? beatName;
  String? areaId;
  String? areaName;
  String? partyId;
  String? partyName;
  String? remarks;
  final Map<String, BookingItemDraft> items;

  BookingDraft({
    this.beatId,
    this.beatName,
    this.areaId,
    this.areaName,
    this.partyId,
    this.partyName,
    this.remarks,
    Map<String, BookingItemDraft>? items,
  }) : items = items != null ? Map.from(items) : {};

  bool get isValid =>
      beatId != null &&
      areaId != null &&
      partyId != null &&
      items.isNotEmpty &&
      totalQuantity > 0;

  int get totalItems => items.length;

  int get totalQuantity =>
      items.values.fold(0, (sum, item) => sum + item.quantity);

  void setParty({
    required String bId,
    required String bName,
    required String aId,
    required String aName,
    required String pId,
    required String pName,
  }) {
    beatId = bId;
    beatName = bName;
    areaId = aId;
    areaName = aName;
    partyId = pId;
    partyName = pName;
  }

  void updateQuantity(String productId, String productName, String? unit, int quantity) {
    if (quantity <= 0) {
      items.remove(productId);
    } else {
      if (items.containsKey(productId)) {
        items[productId]!.quantity = quantity;
      } else {
        items[productId] = BookingItemDraft(
          productId: productId,
          productName: productName,
          unit: unit ?? 'unit',
          quantity: quantity,
        );
      }
    }
  }

  void clear() {
    beatId = null;
    beatName = null;
    areaId = null;
    areaName = null;
    partyId = null;
    partyName = null;
    remarks = null;
    items.clear();
  }
}
