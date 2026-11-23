import 'package:flutter/material.dart';

class AppConstants {
  static const String appName = 'BeatBook';
  static const String appVersion = '1.0.0';
  static const int schemaVersion = 1;

  // Base API URL (pointing to local dev server or staging)
  static const String defaultBaseUrl = 'http://127.0.0.1:8000/api/v1';

  // Branding Colors (from 06_DESIGN_SPEC.md)
  static const Color primaryTeal = Color(0xFF0F766E); // Deep Teal
  static const Color primaryTealLight = Color(0xFF14B8A6);
  static const Color primaryTealDark = Color(0xFF115E59);
  static const Color accentAmber = Color(0xFFF59E0B); // Coral Amber
  static const Color backgroundLight = Color(0xFFF8FAFC);
  static const Color surfaceLight = Colors.white;
  static const Color textPrimary = Color(0xFF0F172A);
  static const Color textSecondary = Color(0xFF64748B);
  static const Color errorRed = Color(0xFFEF4444);
  static const Color successGreen = Color(0xFF10B981);
  static const Color warningOrange = Color(0xFFF97316);

  // Status Chip Colors
  static const Color statusPending = Color(0xFFF59E0B);
  static const Color statusSending = Color(0xFF3B82F6);
  static const Color statusSynced = Color(0xFF10B981);
  static const Color statusConflict = Color(0xFFEF4444);
  static const Color statusFailed = Color(0xFFDC2626);
  static const Color statusCancelled = Color(0xFF94A3B8);

  // Storage Keys
  static const String keyAuthToken = 'beatbook_auth_token';
  static const String keyUserRole = 'beatbook_user_role';
  static const String keyUserId = 'beatbook_user_id';
  static const String keyTenantId = 'beatbook_tenant_id';
  static const String keyDeviceUid = 'beatbook_device_uid';
  static const String keyDbEncryptionKey = 'beatbook_db_encryption_key';
  static const String keyMasterCursor = 'beatbook_master_sync_cursor';
  static const String keyLastMasterSync = 'beatbook_last_master_sync';
}
