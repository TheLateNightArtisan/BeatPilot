import 'package:flutter_test/flutter_test.dart';
import 'package:beatpilot_mobile/core/utils/csv_parser.dart';

void main() {
  group('CsvParser Unit Tests', () {
    test('parses basic CSV rows correctly', () {
      const csv = 'Name,Age,City\nAlice,30,"New York, NY"\nBob,25,"London"';
      final table = CsvParser.parseCsv(csv);
      expect(table.length, 3);
      expect(table[0], ['Name', 'Age', 'City']);
      expect(table[1], ['Alice', '30', 'New York, NY']);
      expect(table[2], ['Bob', '25', 'London']);
    });

    test('parses parties CSV correctly with header synonyms', () {
      final parties = CsvParser.parsePartiesCsv(CsvParser.samplePartiesCsv);
      expect(parties.isNotEmpty, true);
      expect(parties.first['name'], 'Sample Store 1');
      expect(parties.first['beat_name'], 'North Market Beat');
      expect(parties.first['area_name'], 'Sector 1 Commercial Hub');
      expect(parties.first['owner_name'], 'Owner Name');
      expect(parties.first['phone'], '0000000001');
    });

    test('preserves empty area_name when optional area column is blank', () {
      const csv = 'Shop Name,Beat Name,Area Name,Owner Name,Phone,Address\n'
          'Store A,North Market Beat,,Owner A,0000000010,"Shop 4, Main Road"';
      final parties = CsvParser.parsePartiesCsv(csv);
      expect(parties.length, 1);
      expect(parties.first['beat_name'], 'North Market Beat');
      expect(parties.first['area_name'], '');
      expect(parties.first['address'], 'Shop 4, Main Road');
    });

    test('parses products CSV correctly with units and pack size', () {
      final products = CsvParser.parseProductsCsv(CsvParser.sampleProductsCsv);
      expect(products.isNotEmpty, true);
      expect(products.first['name'], 'Basmati Rice 5kg Box');
      expect(products.first['unit'], 'box');
      expect(products.first['pack_size'], 1);
      expect(products.first['secondary_unit'], 'Nos');
      expect(products.first['sort_order'], 1);
    });

    test('parses 10-column template products CSV correctly', () {
      const csv = 'Product Name,SKU,Category,Report Group,Variant Label,Alias Code,Unit,Pack Size,Secondary Unit,Display Order\n'
          'Yellow Powder 2kg,YP-2K,Detergent Powder,Yellow Powder,2 kg,YP-2K-A,Bag,10,Pkt,1';
      final products = CsvParser.parseProductsCsv(csv);
      expect(products.length, 1);
      expect(products.first['name'], 'Yellow Powder 2kg');
      expect(products.first['sku'], 'YP-2K');
      expect(products.first['category'], 'Detergent Powder');
      expect(products.first['report_group'], 'Yellow Powder');
      expect(products.first['variant_label'], '2 kg');
      expect(products.first['alias_code'], 'YP-2K-A');
      expect(products.first['unit'], 'Bag');
      expect(products.first['pack_size'], 10);
      expect(products.first['secondary_unit'], 'Pkt');
      expect(products.first['sort_order'], 1);
    });

    test('parses external SKU CSV without mapping Product_Name into secondary_unit', () {
      const csv = 'SKU_Code,Category,Brand,Product_Name,Variant,Pack_Size,Pack_Type,Sample_Retail_Price_INR,Reference_Channel\n'
          'NRM-DP-ACT-500G,Detergent Powder,Nirma,Nirma Active Detergent Powder 500g,Active,500g,Pouch,45,Retail';
      final products = CsvParser.parseProductsCsv(csv);
      expect(products.length, 1);
      expect(products.first['name'], 'Nirma Active Detergent Powder 500g');
      expect(products.first['sku'], 'NRM-DP-ACT-500G');
      expect(products.first['category'], 'Detergent Powder');
      expect(products.first['unit'], 'Pouch');
      expect(products.first['secondary_unit'], 'Nos');
      expect(products.first['pack_size'], 1);
    });

    test('parses beats and areas CSV correctly', () {
      final rows = CsvParser.parseBeatsAndAreasCsv(CsvParser.sampleBeatsCsv);
      expect(rows.length, 3);
      expect(rows.first['beat_name'], 'North Market Beat');
      expect(rows.first['code'], 'BT-N01');
      expect(rows.first['area_name'], 'Sector 1 Commercial Hub');
    });

    test('parses executives CSV correctly', () {
      final rows = CsvParser.parseExecutivesCsv(CsvParser.sampleExecutivesCsv);
      expect(rows.length, 2);
      expect(rows.first['name'], 'Executive One');
      expect(rows.first['username'], 'exec_user_1');
      expect(rows.first['phone'], '0000000001');
    });
  });
}
