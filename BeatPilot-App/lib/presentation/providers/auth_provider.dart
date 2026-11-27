import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../core/services/notification_service.dart';
import '../../core/storage/secure_storage_service.dart';
import '../../data/remote/auth_api.dart';

class AuthState {
  final bool isAuthenticated;
  final String? role;
  final String? token;
  final String? userId;
  final String? tenantId;
  final String? username;
  final bool isLoading;
  final String? error;

  AuthState({
    this.isAuthenticated = false,
    this.role,
    this.token,
    this.userId,
    this.tenantId,
    this.username,
    this.isLoading = false,
    this.error,
  });

  AuthState copyWith({
    bool? isAuthenticated,
    String? role,
    String? token,
    String? userId,
    String? tenantId,
    String? username,
    bool? isLoading,
    String? error,
  }) {
    return AuthState(
      isAuthenticated: isAuthenticated ?? this.isAuthenticated,
      role: role ?? this.role,
      token: token ?? this.token,
      userId: userId ?? this.userId,
      tenantId: tenantId ?? this.tenantId,
      username: username ?? this.username,
      isLoading: isLoading ?? this.isLoading,
      error: error,
    );
  }
}

class AuthNotifier extends StateNotifier<AuthState> {
  final AuthApi authApi;
  final SecureStorageService storage;

  AuthNotifier({required this.authApi, required this.storage})
      : super(AuthState());

  Future<void> login(String username, String password) async {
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

      final token = data['token'] as String;
      final user = data['user'] as Map<String, dynamic>;
      final role = user['role'] as String;
      final userId = user['id'] as String;
      final tenantId = user['tenant_id'] as String? ?? '';

      await storage.saveUserSession(
        token: token,
        role: role,
        userId: userId,
        tenantId: tenantId,
      );

      state = state.copyWith(
        isAuthenticated: true,
        role: role,
        token: token,
        userId: userId,
        tenantId: tenantId,
        username: username,
        isLoading: false,
      );
    } catch (e) {
      state = state.copyWith(
        isLoading: false,
        error: 'Login failed. Please verify credentials.',
      );
    }
  }

  Future<void> logout() async {
    try {
      await authApi.logout();
    } catch (_) {}
    await storage.clearAll();
    state = AuthState();
  }
}
