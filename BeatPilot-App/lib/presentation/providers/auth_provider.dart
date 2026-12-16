import 'package:dio/dio.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../core/constants/app_constants.dart';
import '../../core/demo/demo_data.dart';
import '../../core/network/api_client.dart';
import '../../core/services/notification_service.dart';
import '../../core/storage/secure_storage_service.dart';
import '../../data/local/master_cache_service.dart';
import '../../data/remote/auth_api.dart';
import '../../data/remote/master_api.dart';
import '../../data/remote/sync_api.dart';
import '../../data/repositories/booking_repository.dart' hide syncApiProvider;
import '../router/app_router.dart';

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

  bool get isDemoMode =>
      AppConstants.isDemoAvailable &&
      ((token?.startsWith('demo_') == true) || (userId?.startsWith('demo-') == true));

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
  final SyncApi syncApi;
  bool _isHandlingUnauthorized = false;

  AuthNotifier({
    required this.authApi,
    required this.storage,
    SyncApi? syncApi,
  })  : syncApi = syncApi ?? SyncApi(authApi.client),
        super(AuthState()) {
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
    if (state.isDemoMode) return;
    try {
      final fcm = await NotificationService().getToken();
      if (fcm != null && fcm.isNotEmpty) {
        final deviceUid = await storage.getOrCreateDeviceUid();
        await authApi.registerDeviceToken(deviceUid: deviceUid, fcmToken: fcm);
      }
    } catch (_) {}
  }

  Future<void> refreshProfile() async {
    if (!state.isAuthenticated || state.isDemoMode) return;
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
      await _applyDataEpochIfPresent(tenant['data_epoch']);
    } catch (_) {}
  }

  Future<void> _applyDataEpochIfPresent(dynamic rawEpoch) async {
    final epoch = rawEpoch is int ? rawEpoch : int.tryParse(rawEpoch?.toString() ?? '');
    if (epoch == null) return;
    try {
      final cache = MasterCacheService(storage: storage);
      final purged = await cache.checkAndApplyServerEpoch(epoch);
      if (purged) {
        final repo = BookingRepository(syncApi: syncApi, storage: storage);
        await repo.clearSyncedBookingsKeepPending();
      }
    } catch (_) {}
  }

  /// Invoked globally by ApiClient whenever any authenticated endpoint returns HTTP 401.
  /// Handles Force Logout, User Deactivation (Option B Quarantine Rescue), and Vendor Removal.
  Future<void> handleUnauthorizedSession(Map<String, dynamic>? errorPayload) async {
    if (_isHandlingUnauthorized || !state.isAuthenticated || state.isDemoMode) return;
    _isHandlingUnauthorized = true;

    final errorCode = errorPayload?['code']?.toString();
    String noticeMessage = 'Your session was logged out. Please sign in again.';
    bool preservePendingOps = false;

    try {
      final session = await storage.getUserSession();
      final userId = state.userId ?? session['userId'];
      final repo = BookingRepository(syncApi: syncApi, storage: storage);
      final pendingOps = await repo.getPendingCreateOps();

      if (errorCode == 'TENANT_INACTIVE') {
        noticeMessage = 'Your organization account has been deactivated. Local session data was cleared.';
      } else if (pendingOps.isNotEmpty && userId != null && userId.isNotEmpty) {
        try {
          final deviceUid = await storage.getOrCreateDeviceUid();
          await syncApi.quarantineRescue(
            userId: userId,
            deviceUid: deviceUid,
            ops: pendingOps,
          );
          noticeMessage =
              'Your account is no longer active. Pre-removal offline orders were sent to your Admin for review.';
        } on DioException catch (e) {
          final status = e.response?.statusCode;
          if (status == 409) {
            // User is still active (normal Force Logout): keep local offline outbox for next sign-in.
            preservePendingOps = true;
            noticeMessage =
                'Your session was logged out by an administrator. Log in again to sync pending offline orders.';
          } else if (status == 403) {
            noticeMessage =
                'Your organization account was deactivated. All local data was cleared.';
          } else {
            preservePendingOps = true;
            noticeMessage = 'Session expired. Log in again to sync pending offline orders.';
          }
        } catch (_) {
          preservePendingOps = true;
          noticeMessage = 'Session expired. Log in again to sync pending offline orders.';
        }
      } else if (errorCode == 'USER_INACTIVE') {
        noticeMessage = 'Your account has been deactivated by your administrator.';
      } else if (errorCode == 'SESSION_REVOKED') {
        noticeMessage = 'Your session was logged out by an administrator.';
      }

      if (!preservePendingOps) {
        await BookingRepository.clearAllLocalCaches();
      } else {
        await repo.clearSyncedBookingsKeepPending();
        await MasterCacheService.clearAllCaches();
      }
      await storage.clearAll();
    } catch (_) {
      try {
        await storage.clearAll();
      } catch (_) {}
    } finally {
      state = AuthState(
        isSessionChecked: true,
        error: noticeMessage,
        errorCode: errorCode,
      );
      _isHandlingUnauthorized = false;
      try {
        appRouter.go('/login');
      } catch (_) {}
    }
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
    await _applyDataEpochIfPresent(tenant?['data_epoch']);
    return true;
  }

  Future<bool> loginDemo(String role) async {
    if (!AppConstants.isDemoAvailable) return false;
    final profile = MockDemoData.profileForRole(role);
    return _activateDemoSession(profile);
  }

  Future<bool> _activateDemoSession(Map<String, dynamic> profile) async {
    final resolvedRole = profile['role']?.toString() ?? 'executive';
    final token = 'demo_token_$resolvedRole';
    final userId = profile['id']?.toString() ?? 'demo-user-$resolvedRole';
    final name = profile['name']?.toString() ?? 'Demo User';
    final username = profile['username']?.toString() ?? 'demo_$resolvedRole';
    final phone = profile['phone']?.toString();

    await storage.saveUserSession(
      token: token,
      role: resolvedRole,
      userId: userId,
      tenantId: MockDemoData.tenantId,
      tenantName: MockDemoData.tenantName,
      name: name,
      username: username,
      phone: phone,
    );

    try {
      final cache = MasterCacheService(storage: storage);
      await cache.saveAll(
        beats: MockDemoData.beats,
        areas: MockDemoData.getAreas(),
        parties: MockDemoData.getParties(),
        products: MockDemoData.products,
      );
    } catch (_) {}

    state = state.copyWith(
      isAuthenticated: true,
      isSessionChecked: true,
      role: resolvedRole,
      token: token,
      userId: userId,
      tenantId: MockDemoData.tenantId,
      tenantName: MockDemoData.tenantName,
      username: username,
      name: name,
      phone: phone,
      hasMpin: profile['has_mpin'] != false,
      mustChangePassword: false,
      isLoading: false,
      error: null,
      errorCode: null,
      clearLockout: true,
    );
    return true;
  }

  Future<bool> forceChangePassword(String newPassword) async {
    if (state.isDemoMode) {
      MockDemoData.updatePassword(userId: state.userId ?? '', newPassword: newPassword);
      state = state.copyWith(mustChangePassword: false, error: null, errorCode: null);
      return true;
    }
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
    if (state.isDemoMode) {
      MockDemoData.updatePassword(userId: state.userId ?? '', newPassword: newPassword);
      state = state.copyWith(mustChangePassword: false, error: null, errorCode: null, clearLockout: true);
      return (success: true, message: 'Demo password updated locally.');
    }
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

    if (AppConstants.isDemoAvailable &&
        (AppConstants.demoModeFlag || MockDemoData.findAccountByUsername(username) != null)) {
      final res = MockDemoData.authenticate(username: username, mpin: mpin);
      if (res.success && res.user != null) {
        return await _activateDemoSession(res.user!);
      }
      state = state.copyWith(
        isLoading: false,
        error: res.error ?? 'Invalid demo MPIN.',
        errorCode: res.code,
      );
      return false;
    }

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
    if (AppConstants.isDemoAvailable &&
        (AppConstants.demoModeFlag || MockDemoData.findAccountByUsername(username) != null)) {
      final check = MockDemoData.authenticate(username: username, password: password ?? MockDemoData.demoPasswordDefault);
      if (check.success && check.user != null) {
        MockDemoData.updateMpin(userId: check.user!['id'].toString(), newMpin: mpin);
        return await _activateDemoSession(MockDemoData.findAccountByUsername(username)!);
      }
      state = state.copyWith(isLoading: false, error: check.error, errorCode: check.code);
      return false;
    }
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
    if (state.isDemoMode) {
      MockDemoData.updateMpin(userId: state.userId ?? '', newMpin: newMpin);
      state = state.copyWith(hasMpin: true, error: null, errorCode: null, clearLockout: true);
      return (success: true, message: 'Demo 6-Digit MPIN updated locally.');
    }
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

    if (AppConstants.isDemoAvailable &&
        (AppConstants.demoModeFlag || MockDemoData.findAccountByUsername(username) != null)) {
      final res = MockDemoData.authenticate(username: username, password: password);
      if (res.success && res.user != null) {
        return await _activateDemoSession(res.user!);
      }
      state = state.copyWith(
        isLoading: false,
        error: res.error ?? 'Invalid demo password.',
        errorCode: res.code,
      );
      return false;
    }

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
    final wasDemo = state.isDemoMode;
    final currentToken = state.token ?? await storage.getToken();
    state = AuthState(isSessionChecked: true);
    if (!wasDemo && currentToken != null && currentToken.isNotEmpty) {
      authApi.logout(token: currentToken).catchError((_) {});
    }
    await storage.clearAll();
    try {
      await BookingRepository.clearAllLocalCaches();
    } catch (_) {}
  }
}

final authNotifierProvider = StateNotifierProvider<AuthNotifier, AuthState>((ref) {
  final storage = ref.watch(secureStorageProvider);
  final client = ref.watch(apiClientProvider);
  final notifier = AuthNotifier(
    authApi: ref.watch(authApiProvider),
    storage: storage,
    syncApi: ref.watch(syncApiProvider),
  );
  client.onUnauthorized = notifier.handleUnauthorizedSession;
  return notifier;
});
