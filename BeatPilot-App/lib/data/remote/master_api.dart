import '../../core/network/api_client.dart';

class MasterApi {
  final ApiClient client;

  MasterApi(this.client);

  Future<Map<String, dynamic>> getCounts() async {
    final res = await client.dio.get('master/counts');
    return res.data['data'] as Map<String, dynamic>;
  }

  Future<List<Map<String, dynamic>>> getBeats() async {
    final res = await client.dio.get('master/beats');
    final list = res.data['data'] as List;
    return list.map((e) => e as Map<String, dynamic>).toList();
  }

  Future<Map<String, dynamic>> createBeat({required String name, String? code}) async {
    final res = await client.dio.post('master/beats', data: {
      'name': name,
      if (code != null && code.isNotEmpty) 'code': code,
    });
    return res.data['data'] as Map<String, dynamic>;
  }

  Future<List<Map<String, dynamic>>> getAreas({String? beatId}) async {
    final res = await client.dio.get('master/areas', queryParameters: {
      if (beatId != null) 'beat_id': beatId,
    });
    final list = res.data['data'] as List;
    return list.map((e) => e as Map<String, dynamic>).toList();
  }

  Future<Map<String, dynamic>> createArea({required String beatId, required String name}) async {
    final res = await client.dio.post('master/areas', data: {
      'beat_id': beatId,
      'name': name,
    });
    return res.data['data'] as Map<String, dynamic>;
  }

  Future<List<Map<String, dynamic>>> getProducts() async {
    final res = await client.dio.get('master/products');
    final list = res.data['data'] as List;
    return list.map((e) => e as Map<String, dynamic>).toList();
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
    return res.data['data'] as Map<String, dynamic>;
  }

  Future<List<Map<String, dynamic>>> getParties({String? beatId, String? areaId}) async {
    final res = await client.dio.get('master/parties', queryParameters: {
      if (beatId != null) 'beat_id': beatId,
      if (areaId != null) 'area_id': areaId,
    });
    final list = res.data['data'] as List;
    return list.map((e) => e as Map<String, dynamic>).toList();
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
    return res.data['data'] as Map<String, dynamic>;
  }

  Future<List<Map<String, dynamic>>> getExecutives() async {
    final res = await client.dio.get('master/executives');
    final list = res.data['data'] as List;
    return list.map((e) => e as Map<String, dynamic>).toList();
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
    return res.data['data'] as Map<String, dynamic>;
  }
}
