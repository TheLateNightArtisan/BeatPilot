import '../../core/constants/app_constants.dart';
import '../../core/network/api_client.dart';

class SyncApi {
  final ApiClient client;

  SyncApi(this.client);

  /// GET /api/v1/sync/master
  Future<Map<String, dynamic>> pullMaster({String? cursor, int limit = 500}) async {
    final response = await client.dio.get('sync/master', queryParameters: {
      if (cursor != null) 'cursor': cursor,
      'limit': limit,
    });
    return response.data['data'] as Map<String, dynamic>;
  }

  /// POST /api/v1/sync/push
  Future<List<Map<String, dynamic>>> pushBatch({
    required String deviceUid,
    required List<Map<String, dynamic>> ops,
  }) async {
    final response = await client.dio.post('sync/push', data: {
      'device_uid': deviceUid,
      'app_version': AppConstants.appVersion,
      'schema_version': AppConstants.schemaVersion,
      'ops': ops,
    });

    final results = response.data['data']['results'] as List;
    return results.map((r) => r as Map<String, dynamic>).toList();
  }

  /// POST /api/v1/sync/quarantine-rescue (for deactivated offline executives)
  Future<List<Map<String, dynamic>>> quarantineRescue({
    required String userId,
    required String deviceUid,
    required List<Map<String, dynamic>> ops,
  }) async {
    final response = await client.dio.post('sync/quarantine-rescue', data: {
      'user_id': userId,
      'device_uid': deviceUid,
      'ops': ops,
    });
    final results = response.data['data']['results'] as List;
    return results.whereType<Map>().map((r) => Map<String, dynamic>.from(r)).toList();
  }

  /// GET /api/v1/sync/bookings
  Future<Map<String, dynamic>> pullBookings({
    String? fy,
    String? fromDate,
    String? toDate,
    int limit = 100,
  }) async {
    final response = await client.dio.get('sync/bookings', queryParameters: {
      if (fy != null) 'fy': fy,
      if (fromDate != null) 'from_date': fromDate,
      if (toDate != null) 'to_date': toDate,
      'limit': limit,
    });
    return response.data['data'] as Map<String, dynamic>;
  }
}
