import 'package:dio/dio.dart';
import '../../core/constants/app_constants.dart';
import '../../core/demo/demo_data.dart';
import '../../core/network/api_client.dart';
import '../../core/services/booking_register_export_service.dart';

class MasterApi {
  final ApiClient client;

  MasterApi(this.client);

  Future<bool> _isDemo() async {
    if (!AppConstants.isDemoAvailable) return false;
    try {
      final session = await client.storage.getUserSession();
      final token = session['token'];
      final userId = session['userId'];
      return (token?.startsWith('demo_') == true) || (userId?.startsWith('demo-') == true);
    } catch (_) {
      return false;
    }
  }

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
    if (await _isDemo()) {
      final session = await client.storage.getUserSession();
      return MockDemoData.getDashboardOverview(
        period: period,
        role: session['role'],
        userId: session['userId'],
      );
    }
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
    if (await _isDemo()) {
      return MockDemoData.counts;
    }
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
    if (await _isDemo()) {
      return MockDemoData.beats;
    }
    final res = await client.dio.get('master/beats');
    final data = res.data is Map ? res.data['data'] : null;
    if (data is List) {
      return data.whereType<Map>().map((e) => Map<String, dynamic>.from(e)).toList();
    }
    return [];
  }

  Future<Map<String, dynamic>> createBeat({required String name, String? code}) async {
    if (await _isDemo()) {
      return MockDemoData.createBeat(name: name, code: code);
    }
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
    if (await _isDemo()) {
      return MockDemoData.updateBeat(id: id, name: name, code: code, isActive: isActive);
    }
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
    if (await _isDemo()) {
      return MockDemoData.bulkUploadBeats(beats ?? const []);
    }
    final res = await client.dio.post(
      'master/beats/bulk-upload',
      data: {
        if (beats != null) 'beats': beats,
        if (csvText != null) 'csv_text': csvText,
      },
      options: Options(receiveTimeout: const Duration(seconds: 60)),
    );
    final data = res.data is Map ? res.data['data'] : null;
    return data is Map ? Map<String, dynamic>.from(data) : <String, dynamic>{};
  }

  Future<List<Map<String, dynamic>>> getAreas({String? beatId}) async {
    if (await _isDemo()) {
      return MockDemoData.getAreas(beatId: beatId);
    }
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
    if (await _isDemo()) {
      return MockDemoData.createArea(beatId: beatId, name: name);
    }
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
    if (await _isDemo()) {
      return MockDemoData.updateArea(id: id, beatId: beatId, name: name, isActive: isActive);
    }
    final res = await client.dio.put('master/areas/$id', data: {
      'beat_id': beatId,
      'name': name,
      if (isActive != null) 'is_active': isActive,
    });
    final data = res.data is Map ? res.data['data'] : null;
    return data is Map ? Map<String, dynamic>.from(data) : <String, dynamic>{};
  }

  Future<List<Map<String, dynamic>>> getCategories() async {
    if (await _isDemo()) {
      return MockDemoData.categories;
    }
    final res = await client.dio.get('master/categories');
    final data = res.data is Map ? res.data['data'] : null;
    if (data is List) {
      return data.whereType<Map>().map((e) => Map<String, dynamic>.from(e)).toList();
    }
    return [];
  }

  Future<Map<String, dynamic>> createCategory({
    required String name,
    String? code,
    String colorHex = '#2B4C7E',
    int sortOrder = 0,
    bool isActive = true,
  }) async {
    if (await _isDemo()) {
      return MockDemoData.createCategory(
        name: name,
        code: code,
        colorHex: colorHex,
        sortOrder: sortOrder,
        isActive: isActive,
      );
    }
    final cleanCode = code?.trim();
    final res = await client.dio.post('master/categories', data: {
      'name': name,
      if (cleanCode != null && cleanCode.isNotEmpty) 'code': cleanCode,
      'color_hex': colorHex,
      'sort_order': sortOrder,
      'is_active': isActive,
    });
    final data = res.data is Map ? res.data['data'] : null;
    return data is Map ? Map<String, dynamic>.from(data) : <String, dynamic>{};
  }

  Future<Map<String, dynamic>> updateCategory({
    required String id,
    required String name,
    String? code,
    String? colorHex,
    int? sortOrder,
    bool? isActive,
  }) async {
    if (await _isDemo()) {
      return MockDemoData.updateCategory(
        id: id,
        name: name,
        code: code,
        colorHex: colorHex,
        sortOrder: sortOrder,
        isActive: isActive,
      );
    }
    final res = await client.dio.put('master/categories/$id', data: {
      'name': name,
      if (code != null) 'code': code.trim().isEmpty ? null : code.trim(),
      if (colorHex != null) 'color_hex': colorHex,
      if (sortOrder != null) 'sort_order': sortOrder,
      if (isActive != null) 'is_active': isActive,
    });
    final data = res.data is Map ? res.data['data'] : null;
    return data is Map ? Map<String, dynamic>.from(data) : <String, dynamic>{};
  }

  Future<Map<String, dynamic>> deactivateCategory(String id) async {
    if (await _isDemo()) {
      return MockDemoData.deactivateCategory(id);
    }
    final res = await client.dio.post('master/categories/$id/deactivate');
    final data = res.data is Map ? res.data['data'] : null;
    return data is Map ? Map<String, dynamic>.from(data) : <String, dynamic>{};
  }

  Future<List<Map<String, dynamic>>> getProducts() async {
    if (await _isDemo()) {
      return MockDemoData.products;
    }
    final res = await client.dio.get('master/products');
    final data = res.data is Map ? res.data['data'] : null;
    if (data is List) {
      return data.whereType<Map>().map((e) => Map<String, dynamic>.from(e)).toList();
    }
    return [];
  }

  Future<Map<String, dynamic>> createProduct({
    required String name,
    String? categoryId,
    String? sku,
    String? shortName,
    String unit = 'box',
    int packSize = 1,
    String secondaryUnit = 'Nos',
    int sortOrder = 0,
  }) async {
    if (await _isDemo()) {
      return MockDemoData.createProduct(
        name: name,
        categoryId: categoryId,
        sku: sku,
        shortName: shortName,
        unit: unit,
        packSize: packSize,
        secondaryUnit: secondaryUnit,
        sortOrder: sortOrder,
      );
    }
    final cleanCat = categoryId?.trim();
    final cleanSku = sku?.trim();
    final cleanShort = shortName?.trim();
    final res = await client.dio.post('master/products', data: {
      'name': name,
      if (cleanCat != null && cleanCat.isNotEmpty) 'category_id': cleanCat,
      if (cleanSku != null && cleanSku.isNotEmpty) 'sku': cleanSku,
      if (cleanShort != null && cleanShort.isNotEmpty) 'short_name': cleanShort,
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
    String? categoryId,
    bool updateCategory = false,
    String? sku,
    String? shortName,
    String? unit,
    int? packSize,
    String? secondaryUnit,
    int? sortOrder,
    bool? isActive,
  }) async {
    if (await _isDemo()) {
      return MockDemoData.updateProduct(
        id: id,
        name: name,
        categoryId: categoryId,
        updateCategory: updateCategory,
        sku: sku,
        shortName: shortName,
        unit: unit,
        packSize: packSize,
        secondaryUnit: secondaryUnit,
        sortOrder: sortOrder,
        isActive: isActive,
      );
    }
    final cleanCat = categoryId?.trim();
    final cleanSku = sku?.trim();
    final cleanShort = shortName?.trim();
    final res = await client.dio.put('master/products/$id', data: {
      'name': name,
      if (updateCategory) 'category_id': (cleanCat != null && cleanCat.isNotEmpty) ? cleanCat : null,
      if (sku != null) 'sku': (cleanSku != null && cleanSku.isNotEmpty) ? cleanSku : null,
      if (shortName != null) 'short_name': (cleanShort != null && cleanShort.isNotEmpty) ? cleanShort : null,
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
    if (await _isDemo()) {
      return MockDemoData.bulkUploadProducts(products ?? const []);
    }
    final res = await client.dio.post(
      'master/products/bulk-upload',
      data: {
        if (products != null) 'products': products,
        if (csvText != null) 'csv_text': csvText,
      },
      options: Options(receiveTimeout: const Duration(seconds: 60)),
    );
    final data = res.data is Map ? res.data['data'] : null;
    return data is Map ? Map<String, dynamic>.from(data) : <String, dynamic>{};
  }

  Future<List<Map<String, dynamic>>> getParties({String? beatId, String? areaId}) async {
    if (await _isDemo()) {
      return MockDemoData.getParties(beatId: beatId, areaId: areaId);
    }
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
    if (await _isDemo()) {
      return MockDemoData.createParty(
        beatId: beatId,
        areaId: areaId,
        name: name,
        ownerName: ownerName,
        phone: phone,
        address: address,
      );
    }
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
    if (await _isDemo()) {
      return MockDemoData.updateParty(
        id: id,
        beatId: beatId,
        areaId: areaId,
        name: name,
        ownerName: ownerName,
        phone: phone,
        address: address,
        isActive: isActive,
      );
    }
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
    if (await _isDemo()) {
      return MockDemoData.bulkUploadParties(parties ?? const []);
    }
    final res = await client.dio.post(
      'master/parties/bulk-upload',
      data: {
        if (parties != null) 'parties': parties,
        if (csvText != null) 'csv_text': csvText,
      },
      options: Options(receiveTimeout: const Duration(seconds: 90)),
    );
    final data = res.data is Map ? res.data['data'] : null;
    return data is Map ? Map<String, dynamic>.from(data) : <String, dynamic>{};
  }

  Future<List<Map<String, dynamic>>> getExecutives() async {
    if (await _isDemo()) {
      return MockDemoData.executives;
    }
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
    if (await _isDemo()) {
      return MockDemoData.createExecutive(name: name, username: username, phone: phone);
    }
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
    if (await _isDemo()) {
      return MockDemoData.updateExecutive(
        id: id,
        name: name,
        username: username,
        phone: phone,
        isActive: isActive,
      );
    }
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
    if (await _isDemo()) {
      return MockDemoData.bulkUploadExecutives(executives ?? const []);
    }
    final res = await client.dio.post(
      'master/executives/bulk-upload',
      data: {
        if (executives != null) 'executives': executives,
        if (csvText != null) 'csv_text': csvText,
      },
      options: Options(receiveTimeout: const Duration(seconds: 60)),
    );
    final data = res.data is Map ? res.data['data'] : null;
    return data is Map ? Map<String, dynamic>.from(data) : <String, dynamic>{};
  }

  Future<Map<String, dynamic>> getNotifications({int page = 1}) async {
    if (await _isDemo()) {
      return MockDemoData.getNotifications();
    }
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
    if (await _isDemo()) {
      MockDemoData.markNotificationRead(id);
      return;
    }
    await client.dio.post('notifications/$id/read');
  }

  Future<void> markAllNotificationsRead() async {
    if (await _isDemo()) {
      MockDemoData.markAllNotificationsRead();
      return;
    }
    await client.dio.post('notifications/read-all');
  }

  Future<Map<String, dynamic>> forceLogoutExecutive(String id) async {
    if (await _isDemo()) {
      return {'success': true, 'message': 'Demo session revocation simulated.'};
    }
    final res = await client.dio.post('master/executives/$id/force-logout');
    return res.data is Map ? Map<String, dynamic>.from(res.data) : <String, dynamic>{};
  }

  Future<Map<String, dynamic>> forceLogoutAllUsers() async {
    if (await _isDemo()) {
      return {'success': true, 'message': 'Demo all-session force logout simulated.'};
    }
    final res = await client.dio.post('master/force-logout-all');
    return res.data is Map ? Map<String, dynamic>.from(res.data) : <String, dynamic>{};
  }

  Future<List<Map<String, dynamic>>> getQuarantinedBookings() async {
    if (await _isDemo()) {
      return MockDemoData.getQuarantinedBookings();
    }
    final res = await client.dio.get('bookings/quarantined');
    final data = res.data is Map ? res.data['data'] : null;
    final items = data is Map ? data['items'] : null;
    if (items is List) {
      return items.whereType<Map>().map((e) => Map<String, dynamic>.from(e)).toList();
    }
    return [];
  }

  Future<void> approveQuarantinedBooking(String id) async {
    if (await _isDemo()) {
      MockDemoData.approveQuarantinedBooking(id);
      return;
    }
    await client.dio.post('bookings/$id/approve-quarantine');
  }

  Future<void> discardQuarantinedBooking(String id) async {
    if (await _isDemo()) {
      MockDemoData.discardQuarantinedBooking(id);
      return;
    }
    await client.dio.post('bookings/$id/discard-quarantine');
  }

  /// POST /api/v1/reports/export + download resulting PDF/XLSX bytes cleanly
  Future<List<int>> exportBookingRegisterBytes({
    required String format,
    required String period,
    required String fromDate,
    required String toDate,
    String? beatId,
    String? partyId,
    String? executiveId,
    bool includeZeroItems = true,
    String pageMode = 'auto_pack',
  }) async {
    if (await _isDemo()) {
      final beatLabel = beatId == null
          ? 'All Beats'
          : (MockDemoData.beats
                  .where((b) => b['id']?.toString() == beatId)
                  .firstOrNull?['name']
                  ?.toString() ??
              'Beat');
      final execName = executiveId == null
          ? 'All Executives'
          : (MockDemoData.executives
                  .where((e) => e['id']?.toString() == executiveId)
                  .firstOrNull?['name']
                  ?.toString() ??
              'Executive');
      final bytes = await BookingRegisterExportService.buildOfflineRegister(
        format: format,
        period: period,
        fromDate: fromDate,
        toDate: toDate,
        tenantName: MockDemoData.tenantName,
        executiveName: execName,
        beatLabel: beatLabel,
        beatId: beatId,
        partyId: partyId,
        products: MockDemoData.products,
        bookings: MockDemoData.getBookingsSnapshot(executiveId: executiveId),
        includeZeroItems: includeZeroItems,
        pageMode: pageMode,
      );
      return bytes.toList();
    }
    final res = await client.dio.post('reports/export', data: {
      'format': format,
      'layout': 'register',
      'period': period,
      'from_date': fromDate,
      'to_date': toDate,
      if (beatId != null && beatId.isNotEmpty) 'beat_id': beatId,
      if (partyId != null && partyId.isNotEmpty) 'party_id': partyId,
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
