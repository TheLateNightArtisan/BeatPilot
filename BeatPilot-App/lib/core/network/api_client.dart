import 'package:dio/dio.dart';
import '../constants/app_constants.dart';
import '../storage/secure_storage_service.dart';

class ApiClient {
  final Dio dio;
  final SecureStorageService storage;

  static String normalizeBaseUrl(String url) {
    var clean = url.trim();
    if (!clean.endsWith('/')) {
      clean = '$clean/';
    }
    return clean;
  }

  ApiClient({required this.storage, String? baseUrl})
      : dio = Dio(BaseOptions(
          baseUrl: normalizeBaseUrl(baseUrl ?? AppConstants.defaultBaseUrl),
          connectTimeout: const Duration(seconds: 15),
          receiveTimeout: const Duration(seconds: 20),
          headers: {
            'Accept': 'application/json',
            'Content-Type': 'application/json',
            'X-Client-App': 'BeatPilot-App',
            'X-App-Version': AppConstants.appVersion,
            'X-Platform': 'android',
          },
        )) {
    dio.interceptors.add(InterceptorsWrapper(
      onRequest: (options, handler) async {
        // Read custom base URL if configured by user
        final customUrl = await storage.getBaseUrl();
        if (customUrl.isNotEmpty) {
          options.baseUrl = normalizeBaseUrl(customUrl);
        }

        // RFC 3986 fix: strip leading slash so request path appends to baseUrl (/api/v1/)
        // instead of resolving against domain root and stripping /api/v1/
        if (options.path.startsWith('/')) {
          options.path = options.path.substring(1);
        }

        final token = await storage.getToken();
        if (token != null && token.isNotEmpty) {
          options.headers['Authorization'] = 'Bearer $token';
        }

        final deviceUid = await storage.getDeviceUid();
        if (deviceUid != null && deviceUid.isNotEmpty) {
          options.headers['X-Device-Id'] = deviceUid;
        }

        return handler.next(options);
      },
      onError: (DioException error, handler) async {
        // Intercept 401 Unauthorized for session invalidation
        if (error.response?.statusCode == 401) {
          await storage.clearToken();
        }
        return handler.next(error);
      },
    ));
  }
}
