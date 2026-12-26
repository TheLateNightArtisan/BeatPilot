/// Helper utility to parse and format CSV data for bulk uploading parties and products
class CsvParser {
  /// Splits raw CSV text into a 2D list of cells, respecting double quotes
  static List<List<String>> parseCsv(String text) {
    final List<List<String>> result = [];
    final lines = text.replaceAll('\r\n', '\n').replaceAll('\r', '\n').split('\n');

    for (final rawLine in lines) {
      if (rawLine.trim().isEmpty) continue;

      final List<String> row = [];
      final StringBuffer current = StringBuffer();
      bool insideQuotes = false;

      for (int i = 0; i < rawLine.length; i++) {
        final char = rawLine[i];

        if (char == '"') {
          if (insideQuotes && i + 1 < rawLine.length && rawLine[i + 1] == '"') {
            current.write('"');
            i++; // Skip escaped quote
          } else {
            insideQuotes = !insideQuotes;
          }
        } else if (char == ',' && !insideQuotes) {
          row.add(current.toString().trim());
          current.clear();
        } else {
          current.write(char);
        }
      }
      row.add(current.toString().trim());
      if (row.isNotEmpty && row.any((c) => c.isNotEmpty)) {
        result.add(row);
      }
    }

    return result;
  }

  /// Normalizes header string to snake_case identifier
  static String _cleanHeader(String header) {
    return header.toLowerCase().replaceAll(RegExp(r'[^a-z0-9_]'), '_').replaceAll(RegExp(r'_+'), '_');
  }

  /// Parses CSV text into a structured list of Party maps
  static List<Map<String, dynamic>> parsePartiesCsv(String csvText) {
    final table = parseCsv(csvText);
    if (table.isEmpty) return [];

    final headers = table.first.map(_cleanHeader).toList();

    int nameCol = -1;
    int beatCol = -1;
    int areaCol = -1;
    int ownerCol = -1;
    int phoneCol = -1;
    int addrCol = -1;

    for (int i = 0; i < headers.length; i++) {
      final h = headers[i];
      if (['shop_name', 'party_name', 'name', 'retailer_name', 'store_name'].contains(h)) {
        nameCol = i;
      } else if (['beat_name', 'beat', 'route_beat', 'route'].contains(h)) {
        beatCol = i;
      } else if (['area_name', 'area', 'sub_area'].contains(h)) {
        areaCol = i;
      } else if (['owner_name', 'owner', 'contact_person', 'proprietor'].contains(h)) {
        ownerCol = i;
      } else if (['phone', 'mobile', 'contact', 'phone_number'].contains(h)) {
        phoneCol = i;
      } else if (['address', 'shop_address', 'location'].contains(h)) {
        addrCol = i;
      }
    }

    if (nameCol == -1) nameCol = 0;
    if (beatCol == -1 && headers.length > 1) beatCol = 1;
    if (areaCol == -1 && headers.length > 2) areaCol = 2;
    if (ownerCol == -1 && headers.length > 3) ownerCol = 3;
    if (phoneCol == -1 && headers.length > 4) phoneCol = 4;
    if (addrCol == -1 && headers.length > 5) addrCol = 5;

    final List<Map<String, dynamic>> result = [];

    for (int i = 1; i < table.length; i++) {
      final row = table[i];
      if (row.length <= nameCol) continue;

      final name = row[nameCol].trim();
      if (name.isEmpty || name.toLowerCase() == 'shop name' || name.toLowerCase() == 'name') {
        continue;
      }

      final beatName = (beatCol >= 0 && row.length > beatCol && row[beatCol].isNotEmpty)
          ? row[beatCol].trim()
          : 'General Beat';
      final areaName = (areaCol >= 0 && row.length > areaCol && row[areaCol].isNotEmpty)
          ? row[areaCol].trim()
          : '';
      final ownerName = (ownerCol >= 0 && row.length > ownerCol) ? row[ownerCol].trim() : '';
      final phone = (phoneCol >= 0 && row.length > phoneCol) ? row[phoneCol].trim() : '';
      final address = (addrCol >= 0 && row.length > addrCol) ? row[addrCol].trim() : '';

      result.add({
        'name': name,
        'beat_name': beatName,
        'area_name': areaName,
        'owner_name': ownerName,
        'phone': phone,
        'address': address,
      });
    }

    return result;
  }

  /// Parses CSV text into a structured list of Product maps
  static List<Map<String, dynamic>> parseProductsCsv(String csvText) {
    final table = parseCsv(csvText);
    if (table.isEmpty) return [];

    final headers = table.first.map(_cleanHeader).toList();

    int nameCol = -1;
    int skuCol = -1;
    int categoryCol = -1;
    int reportGroupCol = -1;
    int variantCol = -1;
    int aliasCol = -1;
    int unitCol = -1;
    int packCol = -1;
    int secUnitCol = -1;
    int sortCol = -1;

    for (int i = 0; i < headers.length; i++) {
      final h = headers[i];
      if (['product_name', 'name', 'item_name', 'product', 'item', 'title', 'full_product_name'].contains(h)) {
        nameCol = i;
      } else if (['sku', 'product_sku', 'item_sku', 'sku_code'].contains(h)) {
        skuCol = i;
      } else if (['category', 'category_name', 'category_code'].contains(h)) {
        categoryCol = i;
      } else if (['report_group', 'report_group_label', 'sub_group', 'group'].contains(h)) {
        reportGroupCol = i;
      } else if (['variant_label', 'variant', 'pack_label', 'weight', 'pack_size_label'].contains(h)) {
        variantCol = i;
      } else if (['alias_code', 'alias', 'original_sheet_code', 'sheet_code', 'vendor_code'].contains(h)) {
        aliasCol = i;
      } else if (['unit', 'order_unit', 'packaging_unit', 'uom', 'pack_type'].contains(h)) {
        unitCol = i;
      } else if (['pack_size', 'pack', 'size', 'packing'].contains(h)) {
        packCol = i;
      } else if (['secondary_unit', 'inner_unit', 'sec_unit'].contains(h)) {
        secUnitCol = i;
      } else if (['sort_order', 'display_order', 'order', 'sequence'].contains(h)) {
        sortCol = i;
      }
    }

    final isExtendedCatalog = skuCol != -1 || categoryCol != -1;
    if (nameCol == -1) nameCol = 0;
    if (!isExtendedCatalog) {
      if (unitCol == -1 && headers.length > 1) unitCol = 1;
      if (packCol == -1 && headers.length > 2) packCol = 2;
      if (secUnitCol == -1 && headers.length > 3) secUnitCol = 3;
      if (sortCol == -1 && headers.length > 4) sortCol = 4;
    }

    final List<Map<String, dynamic>> result = [];

    for (int i = 1; i < table.length; i++) {
      final row = table[i];
      if (row.length <= nameCol) continue;

      final name = row[nameCol].trim();
      final lowerName = name.toLowerCase();
      if (name.isEmpty ||
          lowerName == 'product name' ||
          lowerName == 'name' ||
          lowerName == 'item name' ||
          lowerName == 'full product name') {
        continue;
      }

      final unit = (unitCol >= 0 && row.length > unitCol && row[unitCol].isNotEmpty)
          ? row[unitCol].trim()
          : 'box';
      final packStr = (packCol >= 0 && row.length > packCol) ? row[packCol].trim() : '1';
      final packSize = int.tryParse(packStr) ?? 1;
      final secondaryUnit = (secUnitCol >= 0 && row.length > secUnitCol && row[secUnitCol].isNotEmpty)
          ? row[secUnitCol].trim()
          : 'Nos';
      final sortStr = (sortCol >= 0 && row.length > sortCol) ? row[sortCol].trim() : '$i';
      final sortOrder = int.tryParse(sortStr) ?? i;
      final sku = (skuCol >= 0 && row.length > skuCol) ? row[skuCol].trim() : '';
      final category = (categoryCol >= 0 && row.length > categoryCol) ? row[categoryCol].trim() : '';
      final reportGroup = (reportGroupCol >= 0 && row.length > reportGroupCol) ? row[reportGroupCol].trim() : '';
      final variantLabel = (variantCol >= 0 && row.length > variantCol) ? row[variantCol].trim() : '';
      final aliasCode = (aliasCol >= 0 && row.length > aliasCol) ? row[aliasCol].trim() : '';

      result.add({
        'name': name,
        'unit': unit,
        'pack_size': packSize,
        'secondary_unit': secondaryUnit,
        'sort_order': sortOrder,
        if (sku.isNotEmpty) 'sku': sku,
        if (category.isNotEmpty) 'category': category,
        if (reportGroup.isNotEmpty) 'report_group': reportGroup,
        if (variantLabel.isNotEmpty) 'variant_label': variantLabel,
        if (aliasCode.isNotEmpty) 'alias_code': aliasCode,
      });
    }

    return result;
  }

  /// Parses CSV text into a structured list of Beat + Area maps
  static List<Map<String, dynamic>> parseBeatsAndAreasCsv(String csvText) {
    final table = parseCsv(csvText);
    if (table.isEmpty) return [];

    final headers = table.first.map(_cleanHeader).toList();

    int beatCol = -1;
    int codeCol = -1;
    int areaCol = -1;

    for (int i = 0; i < headers.length; i++) {
      final h = headers[i];
      if (['beat_name', 'beat', 'route_beat', 'route', 'name'].contains(h)) {
        beatCol = i;
      } else if (['beat_code', 'code'].contains(h)) {
        codeCol = i;
      } else if (['area_name', 'area', 'sub_area', 'subarea'].contains(h)) {
        areaCol = i;
      }
    }

    if (beatCol == -1) beatCol = 0;
    if (codeCol == -1 && headers.length > 1) codeCol = 1;
    if (areaCol == -1 && headers.length > 2) areaCol = 2;

    final List<Map<String, dynamic>> result = [];
    for (int i = 1; i < table.length; i++) {
      final row = table[i];
      if (row.length <= beatCol) continue;

      final beatName = row[beatCol].trim();
      if (beatName.isEmpty || beatName.toLowerCase() == 'beat name' || beatName.toLowerCase() == 'name') {
        continue;
      }

      result.add({
        'beat_name': beatName,
        'code': (codeCol >= 0 && row.length > codeCol) ? row[codeCol].trim() : '',
        'area_name': (areaCol >= 0 && row.length > areaCol) ? row[areaCol].trim() : '',
      });
    }

    return result;
  }

  /// Parses CSV text into a structured list of Executive user maps
  static List<Map<String, dynamic>> parseExecutivesCsv(String csvText) {
    final table = parseCsv(csvText);
    if (table.isEmpty) return [];

    final headers = table.first.map(_cleanHeader).toList();

    int nameCol = -1;
    int userCol = -1;
    int phoneCol = -1;

    for (int i = 0; i < headers.length; i++) {
      final h = headers[i];
      if (['full_name', 'name', 'executive_name'].contains(h)) {
        nameCol = i;
      } else if (['username', 'user_name', 'login', 'user_id'].contains(h)) {
        userCol = i;
      } else if (['phone', 'mobile', 'phone_number', 'contact'].contains(h)) {
        phoneCol = i;
      }
    }

    if (nameCol == -1) nameCol = 0;
    if (userCol == -1 && headers.length > 1) userCol = 1;
    if (phoneCol == -1 && headers.length > 2) phoneCol = 2;

    final List<Map<String, dynamic>> result = [];
    for (int i = 1; i < table.length; i++) {
      final row = table[i];
      if (row.length <= nameCol) continue;

      final name = row[nameCol].trim();
      final username = (userCol >= 0 && row.length > userCol) ? row[userCol].trim() : '';
      if (name.isEmpty ||
          username.isEmpty ||
          name.toLowerCase() == 'full name' ||
          name.toLowerCase() == 'name') {
        continue;
      }

      result.add({
        'name': name,
        'username': username,
        'phone': (phoneCol >= 0 && row.length > phoneCol) ? row[phoneCol].trim() : '',
      });
    }

    return result;
  }

  /// Sample template for beats & areas CSV upload
  static const String sampleBeatsCsv =
      'Beat Name,Beat Code,Area Name\n'
      'North Market Beat,BT-N01,Sector 1 Commercial Hub\n'
      'North Market Beat,BT-N01,Station Road Market\n'
      'Central Bazaar Beat,BT-C02,Old City Wholesale Lane\n';

  /// Sample template for executives CSV upload
  static const String sampleExecutivesCsv =
      'Full Name,Username,Phone\n'
      'Executive One,exec_user_1,0000000001\n'
      'Executive Two,exec_user_2,0000000002\n';

  /// Sample template for parties CSV upload
  static const String samplePartiesCsv =
      'Shop Name,Beat Name,Area Name,Owner Name,Phone,Address\n'
      'Sample Store 1,North Market Beat,Sector 1 Commercial Hub,Owner Name,0000000001,Shop 4 Commercial Complex\n'
      'Sample Store 2,North Market Beat,Station Road,Owner Name,0000000002,12 Cross Road Market\n'
      'Sample Store 3,Central Bazaar Beat,Old City Wholesale Lane,Owner Name,0000000003,Station Road Main Gate\n'
      'Sample Store 4,Highway Commercial Beat,Industrial Zone Sector B,Owner Name,0000000004,Plot 45 Highway Arcade\n';

  /// Sample template for products CSV upload
  static const String sampleProductsCsv =
      'Product Name,Unit,Pack Size,Secondary Unit,Display Order\n'
      'Basmati Rice 5kg Box,box,1,Nos,1\n'
      'Refined Sunflower Oil 1L Pouch,box,12,Pouch,2\n'
      'Toor Dal Super 1kg Pack,box,20,Pack,3\n'
      'Premium Tea Leaves 500g,case,24,Pouch,4\n'
      'Sugar Crystal Pure 1kg,bag,50,Pack,5\n'
      'Wheat Flour Premium 10kg,bag,1,Nos,6\n';
}
