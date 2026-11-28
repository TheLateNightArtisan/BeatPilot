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
      expect(parties.first['name'], 'Ganesh Provision Store');
      expect(parties.first['beat_name'], 'North Market Beat');
      expect(parties.first['area_name'], 'Sector 1 Commercial Hub');
      expect(parties.first['owner_name'], 'Ramesh Patel');
      expect(parties.first['phone'], '9825011223');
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
  });
}
