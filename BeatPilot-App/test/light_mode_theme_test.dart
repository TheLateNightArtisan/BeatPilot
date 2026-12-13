import 'dart:math' as math;
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:beatpilot_mobile/core/constants/app_constants.dart';
import 'package:beatpilot_mobile/core/theme/app_theme.dart';
import 'package:beatpilot_mobile/presentation/widgets/connectivity_banner.dart';
import 'package:beatpilot_mobile/presentation/widgets/status_badge.dart';

double _contrastRatio(Color fg, Color bg) {
  double linearize(double c) => c <= 0.03928 ? c / 12.92 : math.pow((c + 0.055) / 1.055, 2.4).toDouble();
  double luminance(Color color) {
    final r = linearize(color.red / 255.0);
    final g = linearize(color.green / 255.0);
    final b = linearize(color.blue / 255.0);
    return 0.2126 * r + 0.7152 * g + 0.0722 * b;
  }

  final l1 = luminance(fg);
  final l2 = luminance(bg);
  final brighter = math.max(l1, l2);
  final darker = math.min(l1, l2);
  return (brighter + 0.05) / (darker + 0.05);
}

void main() {
  group('Light Mode Theme & Contrast Audits', () {
    test('WCAG AA contrast holds for light-mode text and surface tokens', () {
      expect(_contrastRatio(AppConstants.textPrimary, Colors.white), greaterThanOrEqualTo(4.5));
      expect(_contrastRatio(AppConstants.textSecondary, Colors.white), greaterThanOrEqualTo(4.5));
      expect(_contrastRatio(AppConstants.textTertiary, Colors.white), greaterThanOrEqualTo(4.5));
      expect(_contrastRatio(AppConstants.accentOrangeDark, Colors.white), greaterThanOrEqualTo(4.5));
      expect(_contrastRatio(AppConstants.accentOrangeDark, AppConstants.softOrangeTint), greaterThanOrEqualTo(4.5));
      expect(_contrastRatio(AppConstants.deepBlue, AppConstants.softBlueTint), greaterThanOrEqualTo(4.5));
    });

    test('LightTheme configures readable inputs, chips, dialogs, and snackbars', () {
      final theme = AppTheme.lightTheme;
      expect(theme.colorScheme.onSurface, AppConstants.textPrimary);
      expect(theme.colorScheme.onSurfaceVariant, AppConstants.textSecondary);
      expect(theme.inputDecorationTheme.hintStyle?.color, AppConstants.textTertiary);
      expect(theme.inputDecorationTheme.labelStyle?.color, AppConstants.textSecondary);
      expect(theme.chipTheme.backgroundColor, AppConstants.surfaceLight);
      expect(theme.chipTheme.labelStyle?.color, AppConstants.textPrimary);
      expect(theme.chipTheme.checkmarkColor, AppConstants.deepBlue);
      expect(theme.dialogTheme.titleTextStyle?.color, AppConstants.textPrimary);
      expect(theme.snackBarTheme.backgroundColor, AppConstants.deepBlue);
      expect(theme.snackBarTheme.contentTextStyle?.color, Colors.white);
    });

    testWidgets('ThemeContext adaptive tokens and core widgets render cleanly in Light Mode', (tester) async {
      late Color orangeText;
      late Color greenText;
      late Color brandSec;

      await tester.pumpWidget(
        MaterialApp(
          theme: AppTheme.lightTheme,
          home: Scaffold(
            body: Builder(
              builder: (context) {
                orangeText = context.softOrangeText;
                greenText = context.softGreenText;
                brandSec = context.brandSecondary;
                return const Column(
                  children: [
                    ConnectivityBanner(state: ConnectivityState.online, pendingCount: 2),
                    StatusBadge(status: 'pending'),
                    StatusBadge(status: 'conflict'),
                  ],
                );
              },
            ),
          ),
        ),
      );

      expect(_contrastRatio(orangeText, AppConstants.softOrangeTint), greaterThanOrEqualTo(4.5));
      expect(_contrastRatio(greenText, AppConstants.softGreenTint), greaterThanOrEqualTo(4.5));
      expect(_contrastRatio(brandSec, Colors.white), greaterThanOrEqualTo(4.5));
      expect(find.text('2 bookings waiting to sync'), findsOneWidget);
      expect(find.text('Review needed'), findsOneWidget);
    });
  });
}
