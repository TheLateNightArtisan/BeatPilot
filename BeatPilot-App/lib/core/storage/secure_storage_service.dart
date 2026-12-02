import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:uuid/uuid.dart';
import '../constants/app_constants.dart';

class SecureStorageService {
  final FlutterSecureStorage _storage;

  SecureStorageService([FlutterSecureStorage? storage])
      : _storage = storage ?? const FlutterSecureStorage();

  Future<void> saveToken(String token) async {
    await _storage.write(key: AppConstants.keyAuthToken, value: token);
  }

  Future<String?> getToken() async {
    return await _storage.read(key: AppConstants.keyAuthToken);
  }

  Future<void> clearToken() async {
    await _storage.delete(key: AppConstants.keyAuthToken);
  }

  Future<void> saveBaseUrl(String url) async {
    await _storage.write(key: AppConstants.keyCustomBaseUrl, value: url);
  }

  Future<String> getBaseUrl() async {
    final stored = await _storage.read(key: AppConstants.keyCustomBaseUrl);
    return (stored != null && stored.trim().isNotEmpty)
        ? stored.trim()
        : AppConstants.defaultBaseUrl;
  }

  Future<String> getOrCreateDeviceUid() async {
    String? uid = await _storage.read(key: AppConstants.keyDeviceUid);
    if (uid == null || uid.isEmpty) {
      uid = 'DEV-${const Uuid().v4().substring(0, 8).toUpperCase()}';
      await _storage.write(key: AppConstants.keyDeviceUid, value: uid);
    }
    return uid;
  }

  Future<String?> getDeviceUid() async {
    return await _storage.read(key: AppConstants.keyDeviceUid);
  }

  Future<void> saveLastUsername(String username) async {
    await _storage.write(key: 'beatpilot_last_username', value: username);
  }

  Future<String?> getLastUsername() async {
    return await _storage.read(key: 'beatpilot_last_username');
  }

  Future<void> saveUserSession({
    required String token,
    required String role,
    required String userId,
    required String tenantId,
    String? tenantName,
    String? name,
    String? username,
    String? phone,
  }) async {
    await _storage.write(key: AppConstants.keyAuthToken, value: token);
    await _storage.write(key: AppConstants.keyUserRole, value: role);
    await _storage.write(key: AppConstants.keyUserId, value: userId);
    await _storage.write(key: AppConstants.keyTenantId, value: tenantId);
    if (tenantName != null) await _storage.write(key: 'beatpilot_tenant_name', value: tenantName);
    if (name != null) await _storage.write(key: 'beatpilot_user_name', value: name);
    if (phone != null) await _storage.write(key: 'beatpilot_user_phone', value: phone);
    if (username != null) {
      await _storage.write(key: 'beatpilot_user_username', value: username);
      await saveLastUsername(username);
    }
  }

  Future<Map<String, String?>> getUserSession() async {
    return {
      'token': await _storage.read(key: AppConstants.keyAuthToken),
      'role': await _storage.read(key: AppConstants.keyUserRole),
      'userId': await _storage.read(key: AppConstants.keyUserId),
      'tenantId': await _storage.read(key: AppConstants.keyTenantId),
      'tenantName': await _storage.read(key: 'beatpilot_tenant_name'),
      'name': await _storage.read(key: 'beatpilot_user_name'),
      'username': await _storage.read(key: 'beatpilot_user_username'),
      'phone': await _storage.read(key: 'beatpilot_user_phone'),
    };
  }

  Future<void> clearAll() async {
    final lastUser = await getLastUsername();
    final deviceId = await getDeviceUid();
    final baseUrl = await _storage.read(key: AppConstants.keyCustomBaseUrl);
    await _storage.deleteAll();
    if (lastUser != null) await saveLastUsername(lastUser);
    if (deviceId != null) await _storage.write(key: AppConstants.keyDeviceUid, value: deviceId);
    if (baseUrl != null) await saveBaseUrl(baseUrl);
  }
}
