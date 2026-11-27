import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'core/services/notification_service.dart';
import 'core/theme/app_theme.dart';
import 'presentation/router/app_router.dart';

void main() async {
  WidgetsFlutterBinding.ensureInitialized();

  // Low-end device memory optimization: cap image cache RAM footprint
  PaintingBinding.instance.imageCache.maximumSizeBytes = 25 * 1024 * 1024; // 25 MB max RAM
  PaintingBinding.instance.imageCache.maximumSize = 50; // max 50 cached images in RAM

  // Initialize Firebase & FCM Push Notifications
  await NotificationService().initialize();

  runApp(const ProviderScope(child: BeatPilotApp()));
}

class BeatPilotApp extends StatelessWidget {
  const BeatPilotApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp.router(
      title: 'BeatPilot',
      debugShowCheckedModeBanner: false,
      theme: AppTheme.lightTheme,
      darkTheme: AppTheme.darkTheme,
      themeMode: ThemeMode.system,
      routerConfig: appRouter,
    );
  }
}
