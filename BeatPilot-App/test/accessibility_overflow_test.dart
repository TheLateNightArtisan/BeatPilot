import 'package:beatpilot_mobile/core/theme/app_theme.dart';
import 'package:beatpilot_mobile/presentation/widgets/app_bottom_nav_bar.dart';
import 'package:beatpilot_mobile/presentation/widgets/status_badge.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  testWidgets('AppBottomNavBar renders with zero overflow at 1.25x and 1.5x text scale on 360px phone', (tester) async {
    tester.view.physicalSize = const Size(360, 740);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(() => tester.view.resetPhysicalSize());
    addTearDown(() => tester.view.resetDevicePixelRatio());

    for (final scale in [1.25, 1.5]) {
      await tester.pumpWidget(
        ProviderScope(
          child: MaterialApp(
            theme: AppTheme.lightTheme,
            home: MediaQuery(
              data: MediaQueryData(
                size: const Size(360, 740),
                textScaler: TextScaler.linear(scale),
              ),
              child: const Scaffold(
                body: Center(child: Text('Body')),
                bottomNavigationBar: AppBottomNavBar(currentIndex: 0),
              ),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull, reason: 'Unexpected overflow at textScaler=$scale');
    }
  });

  testWidgets('StatusBadge renders cleanly at 1.5x text scale', (tester) async {
    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.lightTheme,
        home: const MediaQuery(
          data: MediaQueryData(textScaler: TextScaler.linear(1.5)),
          child: Scaffold(
            body: Wrap(
              spacing: 8,
              children: [
                StatusBadge(status: 'synced'),
                StatusBadge(status: 'pending'),
                StatusBadge(status: 'conflict'),
              ],
            ),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
  });
}
