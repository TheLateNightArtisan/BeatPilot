import 'package:dio/dio.dart';
import '../constants/app_constants.dart';
import '../storage/secure_storage_service.dart';

class ApiClient {
  final Dio dio;
  final SecureStorageService storage;

  ApiClient({required this.storage, String? baseUrl})
      : dio = Dio(BaseOptions(
          baseUrl: baseUrl ?? AppConstants.defaultBaseUrl,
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
        final token = await storage.getToken();
        if (token != null) {
          options.headers['Authorization'] = 'Bearer $token';
        }

        final deviceUid = await storage.getDeviceUid();
        if (deviceUid != null) {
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
