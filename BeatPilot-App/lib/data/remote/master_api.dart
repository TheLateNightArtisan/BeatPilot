import '../../core/network/api_client.dart';

class MasterApi {
  final ApiClient client;

  MasterApi(this.client);

  Future<Map<String, dynamic>> getCounts() async {
    final res = await client.dio.get('master/counts');
    final data = res.data is Map ? res.data['data'] : null;
    return data is Map ? Map<String, dynamic>.from(data) : <String, dynamic>{};
  }

  Future<List<Map<String, dynamic>>> getBeats() async {
    final res = await client.dio.get('master/beats');
    final data = res.data is Map ? res.data['data'] : null;
    if (data is List) {
      return data.whereType<Map>().map((e) => Map<String, dynamic>.from(e)).toList();
    }
    return [];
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
    final res = await client.dio.get('master/areas', queryParameters: {
      if (beatId != null) 'beat_id': beatId,
    });
    final data = res.data is Map ? res.data['data'] : null;
    if (data is List) {
      return data.whereType<Map>().map((e) => Map<String, dynamic>.from(e)).toList();
    }
    return [];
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
    final res = await client.dio.get('master/products');
    final data = res.data is Map ? res.data['data'] : null;
    if (data is List) {
      return data.whereType<Map>().map((e) => Map<String, dynamic>.from(e)).toList();
    }
    return [];
  }

  Future<Map<String, dynamic>> createProduct({
    required String name,
    String unit = 'box',
    int sortOrder = 0,
  }) async {
    final res = await client.dio.post('master/products', data: {
      'name': name,
      'unit': unit,
      'sort_order': sortOrder,
    });
    final data = res.data is Map ? res.data['data'] : null;
    return data is Map ? Map<String, dynamic>.from(data) : <String, dynamic>{};
  }

  Future<List<Map<String, dynamic>>> getParties({String? beatId, String? areaId}) async {
    final res = await client.dio.get('master/parties', queryParameters: {
      if (beatId != null) 'beat_id': beatId,
      if (areaId != null) 'area_id': areaId,
    });
    final data = res.data is Map ? res.data['data'] : null;
    if (data is List) {
      return data.whereType<Map>().map((e) => Map<String, dynamic>.from(e)).toList();
    }
    return [];
  }

  Future<Map<String, dynamic>> createParty({
    required String beatId,
    required String areaId,
    required String name,
    String? ownerName,
    String? phone,
    String? address,
  }) async {
    final res = await client.dio.post('master/parties', data: {
      'beat_id': beatId,
      'area_id': areaId,
      'name': name,
      if (ownerName != null) 'owner_name': ownerName,
      if (phone != null) 'phone': phone,
      if (address != null) 'address': address,
    });
    final data = res.data is Map ? res.data['data'] : null;
    return data is Map ? Map<String, dynamic>.from(data) : <String, dynamic>{};
  }

  Future<List<Map<String, dynamic>>> getExecutives() async {
    final res = await client.dio.get('master/executives');
    final data = res.data is Map ? res.data['data'] : null;
    if (data is List) {
      return data.whereType<Map>().map((e) => Map<String, dynamic>.from(e)).toList();
    }
    return [];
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
