import 'package:dio/dio.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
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
  final String? username;
  final String? name;
  final bool isLoading;
  final bool mustChangePassword;
  final String? error;

  bool get isDemoMode => (token?.startsWith('demo_') == true) || (userId?.startsWith('demo-') == true);

  AuthState({
    this.isAuthenticated = false,
    this.isSessionChecked = false,
    this.role,
    this.token,
    this.userId,
    this.tenantId,
    this.username,
    this.name,
    this.isLoading = false,
    this.mustChangePassword = false,
    this.error,
  });

  AuthState copyWith({
    bool? isAuthenticated,
    bool? isSessionChecked,
    String? role,
    String? token,
    String? userId,
    String? tenantId,
    String? username,
    String? name,
    bool? isLoading,
    bool? mustChangePassword,
    String? error,
  }) {
    return AuthState(
      isAuthenticated: isAuthenticated ?? this.isAuthenticated,
      isSessionChecked: isSessionChecked ?? this.isSessionChecked,
      role: role ?? this.role,
      token: token ?? this.token,
      userId: userId ?? this.userId,
      tenantId: tenantId ?? this.tenantId,
      username: username ?? this.username,
      name: name ?? this.name,
      isLoading: isLoading ?? this.isLoading,
      mustChangePassword: mustChangePassword ?? this.mustChangePassword,
      error: error,
    );
  }
}

class AuthNotifier extends StateNotifier<AuthState> {
  final AuthApi authApi;
  final SecureStorageService storage;

  AuthNotifier({required this.authApi, required this.storage})
      : super(AuthState()) {
    checkSession();
  }

  Future<void> checkSession() async {
    final session = await storage.getUserSession();
    final token = session['token'];
    final role = session['role'];
    final userId = session['userId'];
    final tenantId = session['tenantId'];
    final name = session['name'];
    final username = session['username'];

    if (token != null && token.isNotEmpty && role != null) {
      state = state.copyWith(
        isAuthenticated: true,
        isSessionChecked: true,
        token: token,
        role: role,
        userId: userId,
        tenantId: tenantId,
        name: name ?? username ?? 'User',
        username: username,
      );
    } else {
      state = state.copyWith(
        isAuthenticated: false,
        isSessionChecked: true,
      );
    }
  }

  Future<bool> _handleAuthSuccess(Map<String, dynamic> data, String username) async {
    final token = data['token'] as String;
    final user = data['user'] as Map<String, dynamic>;
    final role = user['role'] as String;
    final userId = user['id'] as String;
    final tenantId = user['tenant_id'] as String? ?? '';
    final name = user['name'] as String? ?? username;
    final mustChange = user['must_change_password'] == true;

    await storage.saveUserSession(
      token: token,
      role: role,
      userId: userId,
      tenantId: tenantId,
      name: name,
      username: username,
    );

    state = state.copyWith(
      isAuthenticated: true,
      isSessionChecked: true,
      role: role,
      token: token,
      userId: userId,
      tenantId: tenantId,
      username: username,
      name: name,
      mustChangePassword: mustChange,
      isLoading: false,
      error: null,
    );
    return true;
  }

  Future<bool> loginDemo(String role) async {
    final name = role == 'admin'
        ? 'Rajesh Sharma (Admin Demo)'
        : role == 'manager'
            ? 'Amit Patel (Manager Demo)'
            : 'Suresh Kumar (Executive Demo)';
    final username = 'demo_$role';
    final userId = 'demo-user-$role';
    const tenantId = 'demo-tenant-fmcg-01';
    const token = 'demo_mock_token_beatpilot';

    await storage.saveUserSession(
      token: token,
      role: role,
      userId: userId,
      tenantId: tenantId,
      name: name,
      username: username,
    );

    state = state.copyWith(
      isAuthenticated: true,
      isSessionChecked: true,
      role: role,
      token: token,
      userId: userId,
      tenantId: tenantId,
      username: username,
      name: name,
      mustChangePassword: false,
      isLoading: false,
      error: null,
    );

    return true;
  }

  Future<bool> forceChangePassword(String newPassword) async {
    try {
      await authApi.changePassword(newPassword: newPassword);
      state = state.copyWith(mustChangePassword: false);
      return true;
    } catch (e) {
      final msg = _extractErrorMessage(e, 'Failed to update password.');
      state = state.copyWith(error: msg);
      return false;
    }
  }

  String _extractErrorMessage(dynamic e, String defaultMsg) {
    if (e is DioException) {
      final res = e.response?.data;
      if (res is Map) {
        if (res['error'] is Map && res['error']['message'] != null) {
          return _simplifyErrorText(res['error']['message'].toString());
        }
        if (res['message'] != null) {
          return _simplifyErrorText(res['message'].toString());
        }
      }
      if (e.type == DioExceptionType.connectionTimeout || e.type == DioExceptionType.receiveTimeout) {
        return 'Network timeout. Check connection.';
      }
      if (e.type == DioExceptionType.connectionError) {
        return 'Cannot connect to server.';
      }
    }
    return defaultMsg;
  }

  String _simplifyErrorText(String raw) {
    final lower = raw.toLowerCase();
    if (lower.contains('invalid credentials') || lower.contains('unauthenticated') || lower.contains('invalid mpin')) {
      return 'Invalid credentials. Please verify.';
    }
    if (lower.contains('user inactive') || lower.contains('deactivated')) {
      return 'Account is inactive. Contact admin.';
    }
    if (lower.contains('must change password') || lower.contains('temporary password')) {
      return 'Password update required.';
    }
    if (raw.length > 55) {
      return '${raw.substring(0, 52)}...';
    }
    return raw;
  }

  Future<bool> loginWithMpin({
    required String username,
    required String mpin,
  }) async {
    state = state.copyWith(isLoading: true, error: null);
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
      final msg = _extractErrorMessage(e, 'Login failed. Please verify your 6-digit MPIN.');
      state = state.copyWith(isLoading: false, error: msg);
      return false;
    }
  }

  Future<bool> setMpinAndLogin({
    required String username,
    required String mpin,
  }) async {
    state = state.copyWith(isLoading: true, error: null);
    try {
      final deviceUid = await storage.getOrCreateDeviceUid();
      final fcmToken = await NotificationService().getToken();
      final data = await authApi.setMpin(
        username: username,
        mpin: mpin,
        deviceUid: deviceUid,
        fcmToken: fcmToken,
      );
      return await _handleAuthSuccess(data, username);
    } catch (e) {
      final msg = _extractErrorMessage(e, 'Failed to set MPIN. Please try again.');
      state = state.copyWith(isLoading: false, error: msg);
      return false;
    }
  }

  Future<bool> changeMpin(String newMpin) async {
    try {
      await authApi.changeMpin(mpin: newMpin);
      return true;
    } catch (e) {
      return false;
    }
  }

  Future<bool> login(String username, String password) async {
    state = state.copyWith(isLoading: true, error: null);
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
      final msg = _extractErrorMessage(e, 'Login failed. Please check username and password.');
      state = state.copyWith(
        isLoading: false,
        error: msg,
      );
      return false;
    }
  }

  Future<void> logout() async {
    state = AuthState(isSessionChecked: true);
    await storage.clearAll();
    try {
      authApi.logout().catchError((_) {});
    } catch (_) {}
  }
}

final authNotifierProvider = StateNotifierProvider<AuthNotifier, AuthState>((ref) {
  return AuthNotifier(
    authApi: ref.watch(authApiProvider),
    storage: ref.watch(secureStorageProvider),
  );
});
