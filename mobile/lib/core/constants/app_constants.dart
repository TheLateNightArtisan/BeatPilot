import 'package:flutter/material.dart';

class AppConstants {
  static const String appName = 'BeatBook';
  static const String appVersion = '1.0.0';
  static const int schemaVersion = 1;

  // Base API URL (can be customized dynamically via server settings dialog)
  static const String defaultBaseUrl = 'http://127.0.0.1:8000/api/v1';

  // Primary Palette (06_DESIGN_SPEC.md)
  static const Color primaryTeal = Color(0xFF0F766E); // Deep Teal
  static const Color primaryTealDark = Color(0xFF115E59); // Primary Dark
  static const Color primaryTealLight = Color(0xFF14B8A6);
  static const Color accentAmber = Color(0xFFF59E0B); // Coral Amber

  // Feedback Colors
  static const Color successGreen = Color(0xFF16A34A);
  static const Color errorRed = Color(0xFFDC2626);
  static const Color warningOrange = Color(0xFFD97706);
  static const Color infoBlue = Color(0xFF2563EB);

  // Neutral Colors (Light Theme)
  static const Color backgroundLight = Color(0xFFFFFFFF);
  static const Color surfaceLight = Color(0xFFF3F4F6);
  static const Color borderLight = Color(0xFFE5E7EB);
  static const Color textPrimary = Color(0xFF111827);
  static const Color textSecondary = Color(0xFF6B7280);
  static const Color textTertiary = Color(0xFF9CA3AF);

  // Neutral Colors (Dark Theme)
  static const Color backgroundDark = Color(0xFF0B1220);
  static const Color surfaceDark = Color(0xFF111827);
  static const Color borderDark = Color(0xFF1F2937);

  // Status Chip Colors
  static const Color statusPending = Color(0xFFF59E0B);
  static const Color statusSyncing = Color(0xFF0F766E);
  static const Color statusSynced = Color(0xFF16A34A);
  static const Color statusFailed = Color(0xFFDC2626);
  static const Color statusConflict = Color(0xFFDC2626);
  static const Color statusCancelled = Color(0xFF94A3B8);
  static const Color statusProcessed = Color(0xFF2563EB);
  static const Color statusFlagged = Color(0xFFD97706);

  // Layout Dimensions (4dp Grid)
  static const double minTouchTarget = 48.0;
  static const double cardRadius = 12.0;
  static const double buttonRadius = 12.0;
  static const double chipRadius = 999.0;
  static const double inputRadius = 10.0;

  // Storage Keys
  static const String keyAuthToken = 'beatbook_auth_token';
  static const String keyUserRole = 'beatbook_user_role';
  static const String keyUserId = 'beatbook_user_id';
  static const String keyTenantId = 'beatbook_tenant_id';
  static const String keyDeviceUid = 'beatbook_device_uid';
  static const String keyDbEncryptionKey = 'beatbook_db_encryption_key';
  static const String keyMasterCursor = 'beatbook_master_sync_cursor';
  static const String keyLastMasterSync = 'beatbook_last_master_sync';
  static const String keyCustomBaseUrl = 'beatbook_custom_base_url';
}
