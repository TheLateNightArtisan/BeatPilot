import 'package:dio/dio.dart';
import '../../core/network/api_client.dart';

class MasterApi {
  final ApiClient client;

  MasterApi(this.client);

  static String extractErrorMessage(Object error, String fallback) {
    if (error is DioException) {
      final data = error.response?.data;
      if (data is Map && data['message'] != null && data['message'].toString().trim().isNotEmpty) {
        return data['message'].toString().trim();
      }
    }
    return fallback;
  }

  Future<Map<String, dynamic>> getDashboardOverview({String period = 'week'}) async {
    final res = await client.dio.get('dashboard/overview', queryParameters: {
      'period': period,
    });
    final data = res.data is Map ? res.data['data'] : null;
    if (data is Map) {
      return Map<String, dynamic>.from(data);
    }
    return {};
  }

  Future<Map<String, dynamic>> getCounts() async {
    final res = await client.dio.get('master/counts');
    final data = res.data is Map ? res.data['data'] : null;
    if (data is Map) {
      return Map<String, dynamic>.from(data);
    }
    return {
      'beats': 0,
      'areas': 0,
      'parties': 0,
      'products': 0,
      'executives': 0,
    };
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

  Future<Map<String, dynamic>> updateBeat({
    required String id,
    required String name,
    String? code,
    bool? isActive,
  }) async {
    final res = await client.dio.put('master/beats/$id', data: {
      'name': name,
      'code': code ?? '',
      if (isActive != null) 'is_active': isActive,
    });
    final data = res.data is Map ? res.data['data'] : null;
    return data is Map ? Map<String, dynamic>.from(data) : <String, dynamic>{};
  }

  Future<Map<String, dynamic>> bulkUploadBeats({
    List<Map<String, dynamic>>? beats,
    String? csvText,
  }) async {
    final res = await client.dio.post('master/beats/bulk-upload', data: {
      if (beats != null) 'beats': beats,
      if (csvText != null) 'csv_text': csvText,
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

  Future<Map<String, dynamic>> updateArea({
    required String id,
    required String beatId,
    required String name,
    bool? isActive,
  }) async {
    final res = await client.dio.put('master/areas/$id', data: {
      'beat_id': beatId,
      'name': name,
      if (isActive != null) 'is_active': isActive,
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
    int packSize = 1,
    String secondaryUnit = 'Nos',
    int sortOrder = 0,
  }) async {
    final res = await client.dio.post('master/products', data: {
      'name': name,
      'unit': unit,
      'pack_size': packSize,
      'secondary_unit': secondaryUnit,
      'sort_order': sortOrder,
    });
    final data = res.data is Map ? res.data['data'] : null;
    return data is Map ? Map<String, dynamic>.from(data) : <String, dynamic>{};
  }

  Future<Map<String, dynamic>> updateProduct({
    required String id,
    required String name,
    String? unit,
    int? packSize,
    String? secondaryUnit,
    int? sortOrder,
    bool? isActive,
  }) async {
    final res = await client.dio.put('master/products/$id', data: {
      'name': name,
      if (unit != null) 'unit': unit,
      if (packSize != null) 'pack_size': packSize,
      if (secondaryUnit != null) 'secondary_unit': secondaryUnit,
      if (sortOrder != null) 'sort_order': sortOrder,
      if (isActive != null) 'is_active': isActive,
    });
    final data = res.data is Map ? res.data['data'] : null;
    return data is Map ? Map<String, dynamic>.from(data) : <String, dynamic>{};
  }

  Future<Map<String, dynamic>> bulkUploadProducts({
    List<Map<String, dynamic>>? products,
    String? csvText,
  }) async {
    final res = await client.dio.post('master/products/bulk-upload', data: {
      if (products != null) 'products': products,
      if (csvText != null) 'csv_text': csvText,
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
    String? areaId,
    required String name,
    String? ownerName,
    String? phone,
    String? address,
  }) async {
    final cleanArea = areaId?.trim();
    final res = await client.dio.post('master/parties', data: {
      'beat_id': beatId,
      if (cleanArea != null && cleanArea.isNotEmpty) 'area_id': cleanArea,
      'name': name,
      if (ownerName != null) 'owner_name': ownerName,
      if (phone != null) 'phone': phone,
      if (address != null) 'address': address,
    });
    final data = res.data is Map ? res.data['data'] : null;
    return data is Map ? Map<String, dynamic>.from(data) : <String, dynamic>{};
  }

  Future<Map<String, dynamic>> updateParty({
    required String id,
    required String beatId,
    String? areaId,
    required String name,
    String? ownerName,
    String? phone,
    String? address,
    bool? isActive,
  }) async {
    final cleanArea = areaId?.trim();
    final res = await client.dio.put('master/parties/$id', data: {
      'beat_id': beatId,
      'area_id': (cleanArea != null && cleanArea.isNotEmpty) ? cleanArea : null,
      'name': name,
      'owner_name': ownerName ?? '',
      'phone': phone ?? '',
      'address': address ?? '',
      if (isActive != null) 'is_active': isActive,
    });
    final data = res.data is Map ? res.data['data'] : null;
    return data is Map ? Map<String, dynamic>.from(data) : <String, dynamic>{};
  }

  Future<Map<String, dynamic>> bulkUploadParties({
    List<Map<String, dynamic>>? parties,
    String? csvText,
  }) async {
    final res = await client.dio.post('master/parties/bulk-upload', data: {
      if (parties != null) 'parties': parties,
      if (csvText != null) 'csv_text': csvText,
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

  Future<Map<String, dynamic>> updateExecutive({
    required String id,
    required String name,
    required String username,
    String? phone,
    bool? isActive,
  }) async {
    final res = await client.dio.put('master/executives/$id', data: {
      'name': name,
      'username': username,
      'phone': phone ?? '',
      if (isActive != null) 'is_active': isActive,
    });
    final data = res.data is Map ? res.data['data'] : null;
    return data is Map ? Map<String, dynamic>.from(data) : <String, dynamic>{};
  }

  Future<Map<String, dynamic>> bulkUploadExecutives({
    List<Map<String, dynamic>>? executives,
    String? csvText,
  }) async {
    final res = await client.dio.post('master/executives/bulk-upload', data: {
      if (executives != null) 'executives': executives,
      if (csvText != null) 'csv_text': csvText,
    });
    final data = res.data is Map ? res.data['data'] : null;
    return data is Map ? Map<String, dynamic>.from(data) : <String, dynamic>{};
  }

  Future<Map<String, dynamic>> getNotifications({int page = 1}) async {
    final res = await client.dio.get('notifications', queryParameters: {'page': page});
    final raw = res.data is Map ? Map<String, dynamic>.from(res.data) : <String, dynamic>{};
    final list = raw['data'] is List
        ? (raw['data'] as List).whereType<Map>().map((e) => Map<String, dynamic>.from(e)).toList()
        : <Map<String, dynamic>>[];
    final meta = raw['meta'] is Map ? Map<String, dynamic>.from(raw['meta']) : <String, dynamic>{};
    final unreadCount = (meta['unread_count'] as num?)?.toInt() ??
        list.where((n) => n['read'] != true).length;
    return {
      'items': list,
      'unread_count': unreadCount,
      'total': (meta['total'] as num?)?.toInt() ?? list.length,
    };
  }

  Future<void> markNotificationRead(String id) async {
    await client.dio.post('notifications/$id/read');
  }

  Future<void> markAllNotificationsRead() async {
    await client.dio.post('notifications/read-all');
  }

  Future<Map<String, dynamic>> forceLogoutExecutive(String id) async {
    final res = await client.dio.post('master/executives/$id/force-logout');
    return res.data is Map ? Map<String, dynamic>.from(res.data) : <String, dynamic>{};
  }

  Future<Map<String, dynamic>> forceLogoutAllUsers() async {
    final res = await client.dio.post('master/force-logout-all');
    return res.data is Map ? Map<String, dynamic>.from(res.data) : <String, dynamic>{};
  }

  Future<List<Map<String, dynamic>>> getQuarantinedBookings() async {
    final res = await client.dio.get('bookings/quarantined');
    final data = res.data is Map ? res.data['data'] : null;
    final items = data is Map ? data['items'] : null;
    if (items is List) {
      return items.whereType<Map>().map((e) => Map<String, dynamic>.from(e)).toList();
    }
    return [];
  }

  Future<void> approveQuarantinedBooking(String id) async {
    await client.dio.post('bookings/$id/approve-quarantine');
  }

  Future<void> discardQuarantinedBooking(String id) async {
    await client.dio.post('bookings/$id/discard-quarantine');
  }

  /// POST /api/v1/reports/export + download resulting PDF/XLSX bytes cleanly
  Future<List<int>> exportBookingRegisterBytes({
    required String format,
    required String period,
    required String fromDate,
    required String toDate,
    String? beatId,
    String? executiveId,
    bool includeZeroItems = true,
    String pageMode = 'auto_pack',
  }) async {
    final res = await client.dio.post('reports/export', data: {
      'format': format,
      'layout': 'register',
      'period': period,
      'from_date': fromDate,
      'to_date': toDate,
      if (beatId != null && beatId.isNotEmpty) 'beat_id': beatId,
      if (executiveId != null && executiveId.isNotEmpty) 'executive_id': executiveId,
      'include_zero_items': includeZeroItems,
      'page_mode': pageMode,
    });

    final data = res.data is Map && res.data['data'] is Map
        ? Map<String, dynamic>.from(res.data['data'] as Map)
        : <String, dynamic>{};
    final exportId = data['export_id']?.toString() ?? '';
    if (exportId.isEmpty) {
      throw Exception('Missing export ID from server');
    }

    String status = data['status']?.toString() ?? 'pending';
    int polls = 0;
    while (status == 'pending' && polls < 12) {
      await Future.delayed(const Duration(milliseconds: 600));
      final pollRes = await client.dio.get('reports/export/$exportId');
      final pollData = pollRes.data is Map && pollRes.data['data'] is Map
          ? Map<String, dynamic>.from(pollRes.data['data'] as Map)
          : <String, dynamic>{};
      status = pollData['status']?.toString() ?? 'pending';
      if (status == 'failed') {
        throw Exception(pollData['error']?.toString() ?? 'Export generation failed');
      }
      polls++;
    }

    if (status != 'completed') {
      throw Exception('Export timed out. Please try again.');
    }

    final dlRes = await client.dio.get<List<int>>(
      'reports/export/$exportId/download',
      options: Options(responseType: ResponseType.bytes),
    );
    return dlRes.data ?? <int>[];
  }
}
