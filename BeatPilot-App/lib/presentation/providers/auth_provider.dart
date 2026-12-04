import 'package:dio/dio.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';
import '../../core/network/api_client.dart';
import '../../core/services/notification_service.dart';
import '../../core/storage/secure_storage_service.dart';
import '../../data/remote/auth_api.dart';
import '../../data/remote/master_api.dart';
import '../../data/remote/sync_api.dart';

final secureStorageProvider = Provider<SecureStorageService>((ref) => SecureStorageService());

final apiClientProvider = Provider<ApiClient>((ref) {
  final storage = ref.watch(secureStorageProvider);
  return ApiClient(storage: storage);
});

final authApiProvider = Provider<AuthApi>((ref) {
  final client = ref.watch(apiClientProvider);
  return AuthApi(client);
});

final masterApiProvider = Provider<MasterApi>((ref) {
  final client = ref.watch(apiClientProvider);
  return MasterApi(client);
});

final syncApiProvider = Provider<SyncApi>((ref) {
  final client = ref.watch(apiClientProvider);
  return SyncApi(client);
});

class AuthState {
  final bool isAuthenticated;
  final bool isSessionChecked;
  final String? role;
  final String? token;
  final String? userId;
  final String? tenantId;
  final String? tenantName;
  final String? username;
  final String? name;
  final String? phone;
  final bool hasMpin;
  final bool isLoading;
  final bool mustChangePassword;
  final String? error;
  final String? errorCode;
  final DateTime? lockoutUntil;

  bool get isDemoMode => (token?.startsWith('demo_') == true) || (userId?.startsWith('demo-') == true);

  AuthState({
    this.isAuthenticated = false,
    this.isSessionChecked = false,
    this.role,
    this.token,
    this.userId,
    this.tenantId,
    this.tenantName,
    this.username,
    this.name,
    this.phone,
    this.hasMpin = false,
    this.isLoading = false,
    this.mustChangePassword = false,
    this.error,
    this.errorCode,
    this.lockoutUntil,
  });

  AuthState copyWith({
    bool? isAuthenticated,
    bool? isSessionChecked,
    String? role,
    String? token,
    String? userId,
    String? tenantId,
    String? tenantName,
    String? username,
    String? name,
    String? phone,
    bool? hasMpin,
    bool? isLoading,
    bool? mustChangePassword,
    String? error,
    String? errorCode,
    DateTime? lockoutUntil,
    bool clearLockout = false,
  }) {
    return AuthState(
      isAuthenticated: isAuthenticated ?? this.isAuthenticated,
      isSessionChecked: isSessionChecked ?? this.isSessionChecked,
      role: role ?? this.role,
      token: token ?? this.token,
      userId: userId ?? this.userId,
      tenantId: tenantId ?? this.tenantId,
      tenantName: tenantName ?? this.tenantName,
      username: username ?? this.username,
      name: name ?? this.name,
      phone: phone ?? this.phone,
      hasMpin: hasMpin ?? this.hasMpin,
      isLoading: isLoading ?? this.isLoading,
      mustChangePassword: mustChangePassword ?? this.mustChangePassword,
      error: error,
      errorCode: errorCode,
      lockoutUntil: clearLockout ? null : (lockoutUntil ?? this.lockoutUntil),
    );
  }
}

class AuthNotifier extends StateNotifier<AuthState> {
  final AuthApi authApi;
  final SecureStorageService storage;

  AuthNotifier({required this.authApi, required this.storage})
      : super(AuthState()) {
    NotificationService().onTokenRefreshed = (newToken) async {
      if (state.isAuthenticated) {
        try {
          final deviceUid = await storage.getOrCreateDeviceUid();
          await authApi.registerDeviceToken(deviceUid: deviceUid, fcmToken: newToken);
        } catch (_) {}
      }
    };
    checkSession();
  }

  Future<void> checkSession() async {
    final session = await storage.getUserSession();
    final token = session['token'];
    final role = session['role'];
    final userId = session['userId'];
    final tenantId = session['tenantId'];
    final tenantName = session['tenantName'];
    final name = session['name'];
    final username = session['username'];
    final phone = session['phone'];

    if (token != null && token.isNotEmpty && role != null) {
      state = state.copyWith(
        isAuthenticated: true,
        isSessionChecked: true,
        token: token,
        role: role,
        userId: userId,
        tenantId: tenantId,
        tenantName: tenantName,
        name: name ?? username ?? 'User',
        username: username,
        phone: phone,
      );
      refreshProfile();
      _syncDevicePushToken();
    } else {
      state = state.copyWith(
        isAuthenticated: false,
        isSessionChecked: true,
      );
    }
  }

  Future<void> _syncDevicePushToken() async {
    try {
      final fcm = await NotificationService().getToken();
      if (fcm != null && fcm.isNotEmpty) {
        final deviceUid = await storage.getOrCreateDeviceUid();
        await authApi.registerDeviceToken(deviceUid: deviceUid, fcmToken: fcm);
      }
    } catch (_) {}
  }

  Future<void> refreshProfile() async {
    if (!state.isAuthenticated) return;
    try {
      final data = await authApi.getMe();
      final user = data['user'] is Map ? Map<String, dynamic>.from(data['user']) : <String, dynamic>{};
      final tenant = data['tenant'] is Map ? Map<String, dynamic>.from(data['tenant']) : <String, dynamic>{};

      final resolvedTenantId = tenant['id']?.toString() ?? state.tenantId ?? '';
      final resolvedTenantName = tenant['name']?.toString() ?? state.tenantName;
      final resolvedName = user['name']?.toString() ?? state.name;
      final resolvedUsername = user['username']?.toString() ?? state.username;
      final resolvedPhone = user['phone']?.toString() ?? state.phone;
      final resolvedHasMpin = user['has_mpin'] == true;

      if (state.token != null && state.role != null && state.userId != null) {
        await storage.saveUserSession(
          token: state.token!,
          role: state.role!,
          userId: state.userId!,
          tenantId: resolvedTenantId,
          tenantName: resolvedTenantName,
          name: resolvedName,
          username: resolvedUsername,
          phone: resolvedPhone,
        );
      }

      state = state.copyWith(
        tenantId: resolvedTenantId,
        tenantName: resolvedTenantName,
        name: resolvedName,
        username: resolvedUsername,
        phone: resolvedPhone,
        hasMpin: resolvedHasMpin,
      );
    } catch (_) {}
  }

  Future<bool> _handleAuthSuccess(Map<String, dynamic> data, String username) async {
    final token = data['token'] as String;
    final user = Map<String, dynamic>.from(data['user'] as Map);
    final tenant = data['tenant'] is Map ? Map<String, dynamic>.from(data['tenant'] as Map) : null;
    final role = user['role'] as String;
    final userId = user['id'] as String;
    final tenantId = tenant?['id']?.toString() ?? user['tenant_id']?.toString() ?? '';
    final tenantName = tenant?['name']?.toString();
    final name = user['name']?.toString() ?? username;
    final phone = user['phone']?.toString();
    final hasMpin = user['has_mpin'] == true;
    final mustChange = user['must_change_password'] == true;

    await storage.saveUserSession(
      token: token,
      role: role,
      userId: userId,
      tenantId: tenantId,
      tenantName: tenantName,
      name: name,
      username: username,
      phone: phone,
    );

    state = state.copyWith(
      isAuthenticated: true,
      isSessionChecked: true,
      role: role,
      token: token,
      userId: userId,
      tenantId: tenantId,
      tenantName: tenantName,
      username: username,
      name: name,
      phone: phone,
      hasMpin: hasMpin,
      mustChangePassword: mustChange,
      isLoading: false,
      error: null,
      errorCode: null,
      clearLockout: true,
    );
    return true;
  }

  Future<bool> loginDemo(String role) async {
    return false;
  }

  Future<bool> forceChangePassword(String newPassword) async {
    try {
      await authApi.changePassword(newPassword: newPassword);
      state = state.copyWith(mustChangePassword: false, error: null, errorCode: null);
      return true;
    } catch (e) {
      final parsed = _parseApiError(e, 'Failed to update password.');
      state = state.copyWith(error: parsed.message, errorCode: parsed.code, lockoutUntil: parsed.lockoutUntil);
      return false;
    }
  }

  Future<({bool success, String message})> changePassword({
    required String newPassword,
    String? currentPassword,
  }) async {
    try {
      await authApi.changePassword(
        newPassword: newPassword,
        currentPassword: currentPassword,
      );
      state = state.copyWith(mustChangePassword: false, error: null, errorCode: null, clearLockout: true);
      return (success: true, message: 'Password updated successfully.');
    } catch (e) {
      final parsed = _parseApiError(e, 'Failed to update password.');
      state = state.copyWith(error: parsed.message, errorCode: parsed.code, lockoutUntil: parsed.lockoutUntil);
      return (success: false, message: parsed.message);
    }
  }

  ({String message, String? code, DateTime? lockoutUntil}) _parseApiError(dynamic e, String defaultMsg) {
    if (e is DioException) {
      final res = e.response?.data;
      if (res is Map) {
        final errMap = res['error'];
        String? code;
        String? rawMessage;
        DateTime? lockedUntil;

        if (errMap is Map) {
          code = errMap['code']?.toString();
          rawMessage = errMap['message']?.toString();
          final details = errMap['details'];
          if (details is Map) {
            final iso = details['locked_until']?.toString();
            if (iso != null && iso.isNotEmpty) {
              lockedUntil = DateTime.tryParse(iso)?.toLocal();
            }
            if (lockedUntil == null && details['retry_after_seconds'] != null) {
              final secs = (details['retry_after_seconds'] as num?)?.toInt() ??
                  int.tryParse(details['retry_after_seconds'].toString());
              if (secs != null && secs > 0) {
                lockedUntil = DateTime.now().add(Duration(seconds: secs));
              }
            }
          }
        } else if (res['message'] != null) {
          rawMessage = res['message'].toString();
        }

        if (rawMessage != null && rawMessage.isNotEmpty) {
          return (
            message: _simplifyErrorText(rawMessage, code: code),
            code: code,
            lockoutUntil: lockedUntil,
          );
        }
      }
      if (e.type == DioExceptionType.connectionTimeout || e.type == DioExceptionType.receiveTimeout) {
        return (message: 'Network timeout. Check connection.', code: 'TIMEOUT', lockoutUntil: null);
      }
      if (e.type == DioExceptionType.connectionError) {
        return (message: 'Cannot connect to server.', code: 'CONNECTION_ERROR', lockoutUntil: null);
      }
    }
    return (message: defaultMsg, code: null, lockoutUntil: null);
  }

  String _simplifyErrorText(String raw, {String? code}) {
    if (code == 'ACCOUNT_LOCKED' || code == 'RATE_LIMITED' || code == 'MPIN_ALREADY_SET' || code == 'PASSWORD_REQUIRED') {
      return raw;
    }
    final lower = raw.toLowerCase();
    if (lower.contains('user inactive') || lower.contains('deactivated')) {
      return 'Account is inactive. Contact admin.';
    }
    if (lower.contains('must change password') || lower.contains('temporary password')) {
      return 'Password update required.';
    }
    return raw;
  }

  Future<bool> loginWithMpin({
    required String username,
    required String mpin,
  }) async {
    state = state.copyWith(isLoading: true, error: null, errorCode: null);
    try {
      final deviceUid = await storage.getOrCreateDeviceUid();
      final fcmToken = await NotificationService().getToken();
      final data = await authApi.login(
        username: username,
        mpin: mpin,
        deviceUid: deviceUid,
        fcmToken: fcmToken,
      );
      return await _handleAuthSuccess(data, username);
    } catch (e) {
      final parsed = _parseApiError(e, 'Login failed. Please verify your 6-digit MPIN.');
      state = state.copyWith(
        isLoading: false,
        error: parsed.message,
        errorCode: parsed.code,
        lockoutUntil: parsed.lockoutUntil,
      );
      return false;
    }
  }

  Future<bool> setMpinAndLogin({
    required String username,
    required String mpin,
    String? password,
  }) async {
    state = state.copyWith(isLoading: true, error: null, errorCode: null);
    try {
      final deviceUid = await storage.getOrCreateDeviceUid();
      final fcmToken = await NotificationService().getToken();
      final data = await authApi.setMpin(
        username: username,
        mpin: mpin,
        deviceUid: deviceUid,
        password: password,
        fcmToken: fcmToken,
      );
      return await _handleAuthSuccess(data, username);
    } catch (e) {
      final parsed = _parseApiError(e, 'Failed to set MPIN. Please try again.');
      state = state.copyWith(
        isLoading: false,
        error: parsed.message,
        errorCode: parsed.code,
        lockoutUntil: parsed.lockoutUntil,
      );
      return false;
    }
  }

  Future<({bool success, String message})> changeMpin(
    String newMpin, {
    String? currentMpin,
    String? currentPassword,
  }) async {
    try {
      await authApi.changeMpin(
        mpin: newMpin,
        currentMpin: currentMpin,
        currentPassword: currentPassword,
      );
      state = state.copyWith(hasMpin: true, error: null, errorCode: null, clearLockout: true);
      return (success: true, message: '6-Digit MPIN updated successfully.');
    } catch (e) {
      final parsed = _parseApiError(e, 'Failed to update MPIN.');
      state = state.copyWith(
        error: parsed.message,
        errorCode: parsed.code,
        lockoutUntil: parsed.lockoutUntil,
      );
      return (success: false, message: parsed.message);
    }
  }

  Future<bool> login(String username, String password) async {
    state = state.copyWith(isLoading: true, error: null, errorCode: null);
    try {
      final deviceUid = await storage.getOrCreateDeviceUid();
      final fcmToken = await NotificationService().getToken();
      final data = await authApi.login(
        username: username,
        password: password,
        deviceUid: deviceUid,
        fcmToken: fcmToken,
      );
      return await _handleAuthSuccess(data, username);
    } catch (e) {
      final parsed = _parseApiError(e, 'Login failed. Please check username and password.');
      state = state.copyWith(
        isLoading: false,
        error: parsed.message,
        errorCode: parsed.code,
        lockoutUntil: parsed.lockoutUntil,
      );
      return false;
    }
  }

  Future<void> logout() async {
    final currentToken = state.token ?? await storage.getToken();
    state = AuthState(isSessionChecked: true);
    if (currentToken != null && currentToken.isNotEmpty) {
      authApi.logout(token: currentToken).catchError((_) {});
    }
    await storage.clearAll();
    try {
      final prefs = await SharedPreferences.getInstance();
      final keys = prefs.getKeys().where((k) => k.startsWith('beatpilot_cached_bookings_')).toList();
      for (final k in keys) {
        await prefs.remove(k);
      }
    } catch (_) {}
  }
}

final authNotifierProvider = StateNotifierProvider<AuthNotifier, AuthState>((ref) {
  return AuthNotifier(
    authApi: ref.watch(authApiProvider),
    storage: ref.watch(secureStorageProvider),
  );
});
