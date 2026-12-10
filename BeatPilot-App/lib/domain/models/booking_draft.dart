class BookingItemDraft {
  final String productId;
  final String productName;
  final String unit; // Primary UoM (e.g. Bag, Box, Case, Carton)
  final int packSize; // Number of single pieces in 1 primary unit (e.g. 48, 56, 90)
  final String secondaryUnit; // Single piece unit (e.g. Nos, Pcs)
  int quantity; // Full units (e.g. 1 Bag)
  int looseQuantity; // Loose single pieces (e.g. 24 Nos)

  BookingItemDraft({
    required this.productId,
    required this.productName,
    String? unit,
    int? packSize,
    String? secondaryUnit,
    this.quantity = 0,
    this.looseQuantity = 0,
  })  : unit = unit ?? 'Bag',
        packSize = (packSize != null && packSize > 0) ? packSize : 1,
        secondaryUnit = secondaryUnit ?? 'Nos';

  int get totalPieces => (quantity * packSize) + looseQuantity;

  bool get hasSelection => quantity > 0 || looseQuantity > 0;

  String get displayQuantity {
    if (quantity > 0 && looseQuantity > 0) {
      return '$quantity $unit + $looseQuantity $secondaryUnit';
    }
    if (quantity > 0) {
      return '$quantity $unit';
    }
    if (looseQuantity > 0) {
      return '$looseQuantity $secondaryUnit';
    }
    return '0 $unit';
  }

  /// Parses inputs like "1", ".24", "0.24", "1.24", "2"
  /// If input is ".24" -> 0 full units, 24 loose items
  /// If input is "1.24" -> 1 full unit, 24 loose items
  static ({int units, int loose}) parseSmartInput(String input, int packSize) {
    final clean = input.trim();
    if (clean.isEmpty) return (units: 0, loose: 0);

    int u = 0;
    int l = 0;

    if (clean.startsWith('.')) {
      l = int.tryParse(clean.substring(1)) ?? 0;
    } else if (clean.contains('.')) {
      final parts = clean.split('.');
      u = int.tryParse(parts[0]) ?? 0;
      if (parts.length > 1 && parts[1].isNotEmpty) {
        l = int.tryParse(parts[1]) ?? 0;
      }
    } else {
      u = int.tryParse(clean) ?? 0;
    }

    // Roll over if loose pieces exceed pack size
    if (packSize > 1 && l >= packSize) {
      u += l ~/ packSize;
      l = l % packSize;
    }

    return (units: u, loose: l);
  }

  Map<String, dynamic> toJson() => {
    'product_id': productId,
    'product_name': productName,
    'unit': unit,
    'pack_size': packSize,
    'secondary_unit': secondaryUnit,
    'quantity': quantity,
    'loose_quantity': looseQuantity,
    'total_pieces': totalPieces,
    'display_qty': displayQuantity,
  };

  factory BookingItemDraft.fromJson(Map<String, dynamic> json) {
    return BookingItemDraft(
      productId: json['product_id'] as String? ?? '',
      productName: json['product_name'] as String? ?? 'Product',
      unit: json['unit'] as String? ?? 'Bag',
      packSize: (json['pack_size'] as num?)?.toInt() ?? 1,
      secondaryUnit: json['secondary_unit'] as String? ?? 'Nos',
      quantity: (json['quantity'] as num?)?.toInt() ?? 0,
      looseQuantity: (json['loose_quantity'] as num?)?.toInt() ?? 0,
    );
  }
}

class BookingDraft {
  String? beatId;
  String? beatName;
  String? areaId;
  String? areaName;
  String? partyId;
  String? partyName;
  String? remarks;
  double collectionAmount;
  final Map<String, BookingItemDraft> items;

  BookingDraft({
    this.beatId,
    this.beatName,
    this.areaId,
    this.areaName,
    this.partyId,
    this.partyName,
    this.remarks,
    this.collectionAmount = 0,
    Map<String, BookingItemDraft>? items,
  }) : items = items != null ? Map.from(items) : {};

  bool get isValid =>
      beatId != null &&
      beatId!.isNotEmpty &&
      partyId != null &&
      partyId!.isNotEmpty &&
      items.isNotEmpty &&
      totalItems > 0 &&
      (totalQuantity > 0 || totalLooseQuantity > 0);

  int get totalItems =>
      items.values.where((item) => item.hasSelection).length;

  int get totalQuantity =>
      items.values.fold(0, (sum, item) => sum + item.quantity);

  int get totalLooseQuantity =>
      items.values.fold(0, (sum, item) => sum + item.looseQuantity);

  int get totalPieces =>
      items.values.fold(0, (sum, item) => sum + item.totalPieces);

  void setParty({
    required String bId,
    required String bName,
    String? aId,
    String? aName,
    required String pId,
    required String pName,
  }) {
    beatId = bId;
    beatName = bName;
    areaId = (aId != null && aId.isNotEmpty) ? aId : null;
    areaName = (aName != null && aName.isNotEmpty) ? aName : null;
    partyId = pId;
    partyName = pName;
  }

  void updateQuantity(
    String productId,
    String productName,
    String? unit,
    int quantity, {
    int looseQuantity = 0,
    int packSize = 1,
    String? secondaryUnit,
  }) {
    if (quantity <= 0 && looseQuantity <= 0) {
      items.remove(productId);
    } else {
      if (items.containsKey(productId)) {
        items[productId]!.quantity = quantity;
        items[productId]!.looseQuantity = looseQuantity;
      } else {
        items[productId] = BookingItemDraft(
          productId: productId,
          productName: productName,
          unit: unit ?? 'Bag',
          packSize: packSize,
          secondaryUnit: secondaryUnit ?? 'Nos',
          quantity: quantity,
          looseQuantity: looseQuantity,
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
    collectionAmount = 0;
    items.clear();
  }

  Map<String, dynamic> toJson() => {
    'beat_id': beatId,
    'beat_name': beatName,
    'area_id': areaId,
    'area_name': areaName,
    'party_id': partyId,
    'party_name': partyName,
    'remarks': remarks,
    'collection_amount': collectionAmount,
    'items': items.map((k, v) => MapEntry(k, v.toJson())),
  };
}
