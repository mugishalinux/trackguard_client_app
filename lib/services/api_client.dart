import 'package:dio/dio.dart';
import '../config.dart';
import 'auth_storage.dart';

class ApiClient {
  ApiClient._();
  static final ApiClient I = ApiClient._();

  final Dio _dio = Dio(BaseOptions(
    baseUrl: apiBaseUrl, // <— use computed base
    connectTimeout: const Duration(seconds: 15),
    receiveTimeout: const Duration(seconds: 20),
    headers: {'accept': '*/*', 'content-type': 'application/json'},
  ))..interceptors.add(
      InterceptorsWrapper(onRequest: (options, handler) async {
        final token = await AuthStorage.getToken();
        if (token != null && token.isNotEmpty) {
          options.headers['Authorization'] = 'Bearer $token';
        }
        handler.next(options);
      }),
    );

  Dio get dio => _dio;
}
