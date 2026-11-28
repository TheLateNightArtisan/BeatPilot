import '../../core/demo/demo_data.dart';
import '../../core/network/api_client.dart';
import '../../core/utils/csv_parser.dart';

class MasterApi {
  final ApiClient client;

  MasterApi(this.client);

  Future<Map<String, dynamic>> getCounts() async {
    try {
      final res = await client.dio.get('master/counts');
      final data = res.data is Map ? res.data['data'] : null;
      if (data is Map && data.isNotEmpty) {
        return Map<String, dynamic>.from(data);
      }
    } catch (_) {}
    return MockDemoData.counts;
  }

  Future<List<Map<String, dynamic>>> getBeats() async {
    try {
      final res = await client.dio.get('master/beats');
      final data = res.data is Map ? res.data['data'] : null;
      if (data is List && data.isNotEmpty) {
        return data.whereType<Map>().map((e) => Map<String, dynamic>.from(e)).toList();
      }
    } catch (_) {}
    return MockDemoData.beats;
  }

  Future<Map<String, dynamic>> createBeat({required String name, String? code}) async {
    final res = await client.dio.post('master/beats', data: {
      'name': name,
      if (code != null && code.isNotEmpty) 'code': code,
    });
    final data = res.data is Map ? res.data['data'] : null;
    return data is Map ? Map<String, dynamic>.from(data) : <String, dynamic>{};
  }

  Future<List<Map<String, dynamic>>> getAreas({String? beatId}) async {
    try {
      final res = await client.dio.get('master/areas', queryParameters: {
        if (beatId != null) 'beat_id': beatId,
      });
      final data = res.data is Map ? res.data['data'] : null;
      if (data is List && data.isNotEmpty) {
        return data.whereType<Map>().map((e) => Map<String, dynamic>.from(e)).toList();
      }
    } catch (_) {}
    if (beatId != null) {
      return MockDemoData.areas.where((a) => a['beat_id'] == beatId).toList();
    }
    return MockDemoData.areas;
  }

  Future<Map<String, dynamic>> createArea({required String beatId, required String name}) async {
    final res = await client.dio.post('master/areas', data: {
      'beat_id': beatId,
      'name': name,
    });
    final data = res.data is Map ? res.data['data'] : null;
    return data is Map ? Map<String, dynamic>.from(data) : <String, dynamic>{};
  }

  Future<List<Map<String, dynamic>>> getProducts() async {
    try {
      final res = await client.dio.get('master/products');
      final data = res.data is Map ? res.data['data'] : null;
      if (data is List && data.isNotEmpty) {
        return data.whereType<Map>().map((e) => Map<String, dynamic>.from(e)).toList();
      }
    } catch (_) {}
    return MockDemoData.products;
  }

  Future<Map<String, dynamic>> createProduct({
    required String name,
    String unit = 'box',
    int sortOrder = 0,
  }) async {
    try {
      final res = await client.dio.post('master/products', data: {
        'name': name,
        'unit': unit,
        'sort_order': sortOrder,
      });
      final data = res.data is Map ? res.data['data'] : null;
      if (data is Map) {
        final prod = Map<String, dynamic>.from(data);
        MockDemoData.products.add(prod);
        return prod;
      }
    } catch (_) {}

    final mockProduct = {
      'id': 'prod-${DateTime.now().millisecondsSinceEpoch}',
      'tenant_id': MockDemoData.tenantId,
      'name': name,
      'unit': unit,
      'pack_size': 1,
      'secondary_unit': 'Nos',
      'sort_order': sortOrder,
      'is_active': true,
    };
    MockDemoData.products.add(mockProduct);
    return mockProduct;
  }

  Future<Map<String, dynamic>> bulkUploadProducts({
    List<Map<String, dynamic>>? products,
    String? csvText,
  }) async {
    try {
      final res = await client.dio.post('master/products/bulk-upload', data: {
        if (products != null) 'products': products,
        if (csvText != null) 'csv_text': csvText,
      });
      final data = res.data is Map ? res.data['data'] : null;
      if (data is Map) {
        return Map<String, dynamic>.from(data);
      }
    } catch (_) {}

    // Fallback / Demo Mode
    final list = products ?? (csvText != null ? CsvParser.parseProductsCsv(csvText) : []);
    int imported = 0;
    int nextSort = MockDemoData.products.length + 1;
    for (final p in list) {
      final name = (p['name'] ?? p['product_name'] ?? '').toString().trim();
      if (name.isEmpty) continue;

      final prod = {
        'id': 'prod-${DateTime.now().millisecondsSinceEpoch}-${MockDemoData.products.length + 1}',
        'tenant_id': MockDemoData.tenantId,
        'name': name,
        'unit': (p['unit'] ?? 'box').toString(),
        'pack_size': p['pack_size'] is int ? p['pack_size'] : int.tryParse(p['pack_size']?.toString() ?? '1') ?? 1,
        'secondary_unit': (p['secondary_unit'] ?? 'Nos').toString(),
        'sort_order': p['sort_order'] is int ? p['sort_order'] : (int.tryParse(p['sort_order']?.toString() ?? '$nextSort') ?? nextSort),
        'is_active': true,
      };
      MockDemoData.products.add(prod);
      nextSort++;
      imported++;
    }

    return {
      'imported': imported,
      'skipped': 0,
      'errors': <String>[],
    };
  }

  Future<List<Map<String, dynamic>>> getParties({String? beatId, String? areaId}) async {
    try {
      final res = await client.dio.get('master/parties', queryParameters: {
        if (beatId != null) 'beat_id': beatId,
        if (areaId != null) 'area_id': areaId,
      });
      final data = res.data is Map ? res.data['data'] : null;
      if (data is List && data.isNotEmpty) {
        return data.whereType<Map>().map((e) => Map<String, dynamic>.from(e)).toList();
      }
    } catch (_) {}
    return MockDemoData.parties.where((p) {
      if (beatId != null && p['beat_id'] != beatId) return false;
      if (areaId != null && p['area_id'] != areaId) return false;
      return true;
    }).toList();
  }

  Future<Map<String, dynamic>> createParty({
    required String beatId,
    required String areaId,
    required String name,
    String? ownerName,
    String? phone,
    String? address,
  }) async {
    try {
      final res = await client.dio.post('master/parties', data: {
        'beat_id': beatId,
        'area_id': areaId,
        'name': name,
        if (ownerName != null) 'owner_name': ownerName,
        if (phone != null) 'phone': phone,
        if (address != null) 'address': address,
      });
      final data = res.data is Map ? res.data['data'] : null;
      if (data is Map) {
        final party = Map<String, dynamic>.from(data);
        MockDemoData.parties.insert(0, party);
        return party;
      }
    } catch (_) {}

    // Fallback / Demo Mode
    final newParty = {
      'id': 'party-${DateTime.now().millisecondsSinceEpoch}',
      'tenant_id': MockDemoData.tenantId,
      'beat_id': beatId,
      'area_id': areaId,
      'name': name,
      'owner_name': ownerName ?? '',
      'phone': phone ?? '',
      'address': address ?? '',
      'is_active': true,
    };
    MockDemoData.parties.insert(0, newParty);
    return newParty;
  }

  Future<Map<String, dynamic>> bulkUploadParties({
    List<Map<String, dynamic>>? parties,
    String? csvText,
  }) async {
    try {
      final res = await client.dio.post('master/parties/bulk-upload', data: {
        if (parties != null) 'parties': parties,
        if (csvText != null) 'csv_text': csvText,
      });
      final data = res.data is Map ? res.data['data'] : null;
      if (data is Map) {
        return Map<String, dynamic>.from(data);
      }
    } catch (_) {}

    // Fallback / Demo Mode
    final list = parties ?? (csvText != null ? CsvParser.parsePartiesCsv(csvText) : []);
    int imported = 0;
    for (final p in list) {
      final name = (p['name'] ?? p['party_name'] ?? '').toString().trim();
      if (name.isEmpty) continue;

      final beatName = (p['beat_name'] ?? 'General Beat').toString().trim();
      final areaName = (p['area_name'] ?? 'Main Area').toString().trim();

      // Find or create beat
      var beat = MockDemoData.beats.firstWhere(
        (b) => (b['name']?.toString().toLowerCase()) == beatName.toLowerCase(),
        orElse: () => {},
      );
      if (beat.isEmpty) {
        beat = {
          'id': 'beat-${DateTime.now().millisecondsSinceEpoch}-${MockDemoData.beats.length + 1}',
          'tenant_id': MockDemoData.tenantId,
          'name': beatName,
          'code': 'BT-${MockDemoData.beats.length + 1}',
          'is_active': true,
        };
        MockDemoData.beats.add(beat);
      }

      // Find or create area
      var area = MockDemoData.areas.firstWhere(
        (a) => (a['name']?.toString().toLowerCase()) == areaName.toLowerCase() && a['beat_id'] == beat['id'],
        orElse: () => {},
      );
      if (area.isEmpty) {
        area = {
          'id': 'area-${DateTime.now().millisecondsSinceEpoch}-${MockDemoData.areas.length + 1}',
          'tenant_id': MockDemoData.tenantId,
          'beat_id': beat['id'],
          'name': areaName,
          'code': 'AR-${MockDemoData.areas.length + 1}',
          'is_active': true,
        };
        MockDemoData.areas.add(area);
      }

      final party = {
        'id': 'party-${DateTime.now().millisecondsSinceEpoch}-${MockDemoData.parties.length + 1}',
        'tenant_id': MockDemoData.tenantId,
        'beat_id': beat['id'],
        'area_id': area['id'],
        'name': name,
        'owner_name': p['owner_name'] ?? '',
        'phone': p['phone'] ?? '',
        'address': p['address'] ?? '',
        'is_active': true,
        'beat': {'id': beat['id'], 'name': beat['name']},
        'area': {'id': area['id'], 'name': area['name']},
      };
      MockDemoData.parties.insert(0, party);
      imported++;
    }

    return {
      'imported': imported,
      'skipped': 0,
      'errors': <String>[],
    };
  }

  Future<List<Map<String, dynamic>>> getExecutives() async {
    try {
      final res = await client.dio.get('master/executives');
      final data = res.data is Map ? res.data['data'] : null;
      if (data is List && data.isNotEmpty) {
        return data.whereType<Map>().map((e) => Map<String, dynamic>.from(e)).toList();
      }
    } catch (_) {}
    return MockDemoData.executives;
  }

  Future<Map<String, dynamic>> createExecutive({
    required String name,
    required String username,
    String? phone,
    String? password,
  }) async {
    final res = await client.dio.post('master/executives', data: {
      'name': name,
      'username': username,
      if (phone != null && phone.isNotEmpty) 'phone': phone,
      if (password != null && password.isNotEmpty) 'password': password,
    });
    final data = res.data is Map ? res.data['data'] : null;
    return data is Map ? Map<String, dynamic>.from(data) : <String, dynamic>{};
  }
}
