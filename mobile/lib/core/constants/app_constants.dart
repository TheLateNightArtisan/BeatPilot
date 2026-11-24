import 'package:flutter/material.dart';

class AppConstants {
  static const String appName = 'BeatPilot';
  static const String appVersion = '1.0.0';
  static const int schemaVersion = 1;

  // Base API URL (can be customized dynamically via server settings dialog)
  static const String defaultBaseUrl = 'http://127.0.0.1:8000/api/v1';

  // Primary Palette (BeatPilot: Navy & Vibrant Pilot Orange)
  static const Color primaryNavy = Color(0xFF1E3A8A); // Deep Navy (#1E3A8A)
  static const Color primaryNavyDark = Color(0xFF172554);
  static const Color primaryNavyLight = Color(0xFF2563EB);
  static const Color accentOrange = Color(0xFFF97316); // Bold Orange (#F97316)
  static const Color accentOrangeDark = Color(0xFFEA580C);
  static const Color accentOrangeLight = Color(0xFFFB923C);

  // Backward-compatible Theme Aliases
  static const Color primaryTeal = primaryNavy;
  static const Color primaryTealDark = primaryNavyDark;
  static const Color primaryTealLight = primaryNavyLight;
  static const Color accentAmber = accentOrange;

  // Feedback Colors
  static const Color successGreen = Color(0xFF16A34A);
  static const Color errorRed = Color(0xFFDC2626);
  static const Color warningOrange = Color(0xFFD97706);
  static const Color infoBlue = Color(0xFF2563EB);

  // Neutral Colors (Light Theme)
  static const Color backgroundLight = Color(0xFFFFFFFF);
  static const Color surfaceLight = Color(0xFFF8FAFC);
  static const Color borderLight = Color(0xFFE2E8F0);
  static const Color textPrimary = Color(0xFF0F172A);
  static const Color textSecondary = Color(0xFF475569);
  static const Color textTertiary = Color(0xFF94A3B8);

  // Neutral Colors (Dark Theme)
  static const Color backgroundDark = Color(0xFF0A0F1D);
  static const Color surfaceDark = Color(0xFF111827);
  static const Color borderDark = Color(0xFF1E293B);

  // Status Chip Colors
  static const Color statusPending = Color(0xFFF97316);
  static const Color statusSyncing = Color(0xFF1E3A8A);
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
  static const String keyAuthToken = 'beatpilot_auth_token';
  static const String keyUserRole = 'beatpilot_user_role';
  static const String keyUserId = 'beatpilot_user_id';
  static const String keyTenantId = 'beatpilot_tenant_id';
  static const String keyDeviceUid = 'beatpilot_device_uid';
  static const String keyDbEncryptionKey = 'beatpilot_db_encryption_key';
  static const String keyMasterCursor = 'beatpilot_master_sync_cursor';
  static const String keyLastMasterSync = 'beatpilot_last_master_sync';
  static const String keyCustomBaseUrl = 'beatpilot_custom_base_url';
}
