import 'package:dio/dio.dart';
import '../../core/constants/app_constants.dart';
import '../../core/demo/demo_data.dart';
import '../../core/network/api_client.dart';

class AuthApi {
  final ApiClient client;

  AuthApi(this.client);

  Future<bool> _isDemoSession() async {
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

  Future<Map<String, dynamic>> checkUser(String username) async {
    if (AppConstants.isDemoAvailable &&
        (AppConstants.demoModeFlag || MockDemoData.findAccountByUsername(username) != null)) {
      final acc = MockDemoData.findAccountByUsername(username);
      if (acc != null) {
        return {
          'exists': true,
          'has_mpin': acc['has_mpin'] == true,
          'name': acc['name'],
          'role': acc['role'],
        };
      }
    }
    final response = await client.dio.post('auth/check-user', data: {
      'username': username,
    });
    return response.data['data'] as Map<String, dynamic>;
  }

  Future<Map<String, dynamic>> login({
    required String username,
    String? password,
    String? mpin,
    required String deviceUid,
    String? fcmToken,
  }) async {
    final response = await client.dio.post('auth/login', data: {
      'username': username,
      if (password != null && password.isNotEmpty) 'password': password,
      if (mpin != null && mpin.isNotEmpty) 'mpin': mpin,
      'device_uid': deviceUid,
      if (fcmToken != null) 'fcm_token': fcmToken,
    });
    return response.data['data'] as Map<String, dynamic>;
  }

  Future<Map<String, dynamic>> setMpin({
    required String username,
    required String mpin,
    required String deviceUid,
    String? password,
    String? fcmToken,
  }) async {
    final response = await client.dio.post('auth/set-mpin', data: {
      'username': username,
      'mpin': mpin,
      'device_uid': deviceUid,
      if (password != null && password.isNotEmpty) 'password': password,
      if (fcmToken != null) 'fcm_token': fcmToken,
    });
    return response.data['data'] as Map<String, dynamic>;
  }

  Future<Map<String, dynamic>> changeMpin({
    required String mpin,
    String? currentMpin,
    String? currentPassword,
  }) async {
    final response = await client.dio.post('me/mpin', data: {
      'mpin': mpin,
      if (currentMpin != null && currentMpin.isNotEmpty) 'current_mpin': currentMpin,
      if (currentPassword != null && currentPassword.isNotEmpty) 'current_password': currentPassword,
    });
    return response.data['data'] as Map<String, dynamic>;
  }

  Future<Map<String, dynamic>> changePassword({
    required String newPassword,
    String? currentPassword,
  }) async {
    final response = await client.dio.post('me/password', data: {
      'new_password': newPassword,
      if (currentPassword != null && currentPassword.isNotEmpty) 'current_password': currentPassword,
    });
    return response.data['data'] as Map<String, dynamic>;
  }

  Future<void> registerDeviceToken({
    required String deviceUid,
    required String fcmToken,
  }) async {
    await client.dio.post('devices', data: {
      'device_uid': deviceUid,
      'fcm_token': fcmToken,
      'platform': 'android',
    });
  }

  Future<void> logout({String? token}) async {
    await client.dio.post(
      'auth/logout',
      options: token != null && token.isNotEmpty
          ? Options(headers: {'Authorization': 'Bearer $token'})
          : null,
    );
  }

  Future<Map<String, dynamic>> getMe() async {
    final response = await client.dio.get('me');
    return response.data['data'] as Map<String, dynamic>;
  }

  Future<Map<String, dynamic>> exportMyData() async {
    if (await _isDemoSession()) {
      final session = await client.storage.getUserSession();
      return MockDemoData.exportMyData(
        userId: session['userId'] ?? 'demo-user',
        name: session['name'] ?? 'Demo User',
        username: session['username'] ?? 'demo_user',
        role: session['role'] ?? 'executive',
        phone: session['phone'],
      );
    }
    final response = await client.dio.get('me/export-data');
    return response.data['data'] as Map<String, dynamic>;
  }

  Future<Map<String, dynamic>> deleteAccount(String password) async {
    if (await _isDemoSession()) {
      if (password != MockDemoData.demoPasswordDefault) {
        throw Exception('Demo account erasure requires password "password".');
      }
      return {'success': true, 'message': 'Demo account reset completed cleanly.'};
    }
    final response = await client.dio.delete('me/account', data: {
      'password': password,
      'confirmation': 'CONFIRM',
    });
    return response.data as Map<String, dynamic>;
  }

  Future<Map<String, dynamic>> getPrivacyPolicy() async {
    if (await _isDemoSession() || AppConstants.demoModeFlag) {
      return {
        'act': 'India DPDP Act, 2023 (Demo Offline Notice)',
        'retention_months': 72,
        'encryption': 'AES-256 / SQLCipher',
      };
    }
    final response = await client.dio.get('privacy-policy');
    return response.data['data'] as Map<String, dynamic>;
  }
}
