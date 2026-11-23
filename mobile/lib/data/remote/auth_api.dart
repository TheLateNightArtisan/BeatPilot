import '../../core/network/api_client.dart';

class AuthApi {
  final ApiClient client;

  AuthApi(this.client);

  Future<Map<String, dynamic>> login({
    required String username,
    required String password,
    required String deviceUid,
  }) async {
    final response = await client.dio.post('/auth/login', data: {
      'username': username,
      'password': password,
      'device_uid': deviceUid,
    });
    return response.data['data'] as Map<String, dynamic>;
  }

  Future<void> logout() async {
    await client.dio.post('/auth/logout');
  }

  Future<Map<String, dynamic>> getMe() async {
    final response = await client.dio.get('/me');
    return response.data['data'] as Map<String, dynamic>;
  }
}
