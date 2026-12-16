import 'package:flutter/material.dart';

class AppConstants {
  static const String appName = 'BeatPilot';
  static const String appVersion = '1.2.0';
  static const int schemaVersion = 1;

  // Base API URL (can be configured via --dart-define=API_BASE_URL or in-app settings)
  static const String _placeholderBaseUrl = 'https://api.beatpilot.app/api/v1/';
  static const String defaultBaseUrl = String.fromEnvironment(
    'API_BASE_URL',
    defaultValue: _placeholderBaseUrl,
  );

  // Embedded Offline Demo Showcase Mode:
  // Enabled when --dart-define=DEMO_MODE=true OR when no private API_BASE_URL is configured (public repo default).
  // Strictly disabled whenever a real API_BASE_URL is compiled in without DEMO_MODE=true.
  static const bool demoModeFlag = bool.fromEnvironment('DEMO_MODE', defaultValue: false);
  static bool get isDemoAvailable => demoModeFlag || defaultBaseUrl == _placeholderBaseUrl;

  // Primary Palette (BeatPilot Official Brand System)
  static const Color deepBlue = Color(0xFF0A2D6B);     // Deep Blue (#0A2D6B)
  static const Color royalBlue = Color(0xFF1546B0);    // Royal Blue (#1546B0)
  static const Color primaryOrange = Color(0xFFFF8C00); // Primary Orange (#FF8C00)
  static const Color accentYellow = Color(0xFFFFC107);  // Accent Yellow (#FFC107)
  static const Color lightGray = Color(0xFFF5F7FA);     // Light Gray (#F5F7FA)
  static const Color textDark = Color(0xFF1F2937);      // Text Dark (#1F2937)

  // Primary Theme Aliases
  static const Color primaryNavy = deepBlue;
  static const Color primaryNavyDark = Color(0xFF061A40);
  static const Color primaryNavyLight = royalBlue;
  static const Color accentOrange = primaryOrange;
  static const Color accentOrangeDark = Color(0xFFC2410C); // WCAG AA on white & soft orange
  static const Color accentOrangeLight = accentYellow;

  // Soft Surface & Badge Tints
  static const Color softBlueTint = Color(0xFFEBF2FF);   // Royal Blue 10% tint
  static const Color softOrangeTint = Color(0xFFFFF7ED); // Primary Orange 10% tint
  static const Color softYellowTint = Color(0xFFFEF9C3); // Accent Yellow 10% tint
  static const Color softGreenTint = Color(0xFFDCFCE7);  // Success Green 10% tint
  static const Color softRedTint = Color(0xFFFEE2E2);    // Error Red 10% tint

  // Backward-compatible Theme Aliases
  static const Color primaryTeal = deepBlue;
  static const Color primaryTealDark = deepBlue;
  static const Color primaryTealLight = royalBlue;
  static const Color accentAmber = primaryOrange;

  // Feedback Colors
  static const Color successGreen = Color(0xFF16A34A);
  static const Color errorRed = Color(0xFFDC2626);
  static const Color warningOrange = accentYellow;
  static const Color infoBlue = royalBlue;

  // Neutral Colors (Light Theme)
  static const Color backgroundLight = Color(0xFFFFFFFF);
  static const Color surfaceLight = Color(0xFFF5F7FA); // #F5F7FA Light Gray
  static const Color borderLight = Color(0xFFE2E8F0);
  static const Color textPrimary = Color(0xFF1F2937);   // #1F2937 Text Dark
  static const Color textSecondary = Color(0xFF4B5563);
  static const Color textTertiary = Color(0xFF6B7280); // >= 4.5:1 on white card surfaces

  // Neutral Colors (Dark Theme - High Contrast Slate)
  static const Color backgroundDark = Color(0xFF0F172A); // Slate 900
  static const Color surfaceDark = Color(0xFF1E293B);    // Slate 800
  static const Color borderDark = Color(0xFF334155);     // Slate 700
  static const Color textLight = Color(0xFFF8FAFC);      // Slate 50 (Crisp White)
  static const Color textLightSecondary = Color(0xFF94A3B8); // Slate 400 (Readable Silver)
  static const Color textLightTertiary = Color(0xFF64748B);  // Slate 500

  // Status Chip Colors
  static const Color statusPending = primaryOrange;
  static const Color statusSyncing = royalBlue;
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

extension ThemeContext on BuildContext {
  bool get isDark => Theme.of(this).brightness == Brightness.dark;
  Color get textPrimary => isDark ? AppConstants.textLight : AppConstants.textPrimary;
  Color get textSecondary => isDark ? AppConstants.textLightSecondary : AppConstants.textSecondary;
  Color get textTertiary => isDark ? AppConstants.textLightTertiary : AppConstants.textTertiary;
  Color get cardBg => isDark ? AppConstants.surfaceDark : Colors.white;
  Color get surfaceBg => isDark ? AppConstants.backgroundDark : AppConstants.surfaceLight;
  Color get cardBorder => isDark ? AppConstants.borderDark : AppConstants.borderLight;

  // Adaptive Brand Tokens
  Color get brandPrimary => isDark ? const Color(0xFF60A5FA) : AppConstants.deepBlue;
  Color get brandSecondary => isDark ? const Color(0xFFFDBA74) : AppConstants.accentOrangeDark;

  // Adaptive WCAG AA Compliant Surface Tints
  Color get softBlue => isDark ? const Color(0xFF172554) : AppConstants.softBlueTint;
  Color get softBlueBorder => isDark ? const Color(0xFF1E40AF) : const Color(0xFFBFDBFE);
  Color get softBlueText => isDark ? const Color(0xFF93C5FD) : AppConstants.deepBlue;

  Color get softOrange => isDark ? const Color(0xFF2E1906) : AppConstants.softOrangeTint;
  Color get softOrangeBorder => isDark ? const Color(0xFF7C2D12) : const Color(0xFFFED7AA);
  Color get softOrangeText => isDark ? const Color(0xFFFDBA74) : AppConstants.accentOrangeDark;

  Color get softGreen => isDark ? const Color(0xFF062E1B) : AppConstants.softGreenTint;
  Color get softGreenBorder => isDark ? const Color(0xFF14532D) : const Color(0xFFBBF7D0);
  Color get softGreenText => isDark ? const Color(0xFF86EFAC) : const Color(0xFF15803D);

  Color get softRed => isDark ? const Color(0xFF371212) : AppConstants.softRedTint;
  Color get softRedBorder => isDark ? const Color(0xFF7F1D1D) : const Color(0xFFFECACA);
  Color get softRedText => isDark ? const Color(0xFFFCA5A5) : AppConstants.errorRed;

  Color get inputBg => isDark ? AppConstants.surfaceDark : Colors.white;
}
