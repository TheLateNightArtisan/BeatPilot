import '../../core/network/api_client.dart';

class AuthApi {
  final ApiClient client;

  AuthApi(this.client);

  Future<Map<String, dynamic>> login({
    required String username,
    required String password,
    required String deviceUid,
    String? fcmToken,
  }) async {
    final response = await client.dio.post('/auth/login', data: {
      'username': username,
      'password': password,
      'device_uid': deviceUid,
      if (fcmToken != null) 'fcm_token': fcmToken,
    });
    return response.data['data'] as Map<String, dynamic>;
  }

  Future<void> registerDeviceToken({
    required String deviceUid,
    required String fcmToken,
  }) async {
    await client.dio.post('/devices', data: {
      'device_uid': deviceUid,
      'fcm_token': fcmToken,
      'platform': 'android',
    });
  }

  Future<void> logout() async {
    await client.dio.post('/auth/logout');
  }

  Future<Map<String, dynamic>> getMe() async {
    final response = await client.dio.get('/me');
    return response.data['data'] as Map<String, dynamic>;
  }

  Future<Map<String, dynamic>> deleteAccount(String password) async {
    final response = await client.dio.delete('/me/account', data: {
      'password': password,
      'confirmation': 'CONFIRM',
    });
    return response.data as Map<String, dynamic>;
  }

  Future<Map<String, dynamic>> getPrivacyPolicy() async {
    final response = await client.dio.get('/privacy-policy');
    return response.data['data'] as Map<String, dynamic>;
  }
}
