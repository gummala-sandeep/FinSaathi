import 'package:dio/dio.dart';
import 'package:finsaathi/src/config/app_config.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';

/// API Client that handles all HTTP requests to the backend.
/// 
/// This client uses Dio for HTTP requests and includes an interceptor
/// that automatically attaches the session token to every request.
/// It also handles token refresh and error responses globally.
class ApiClient {
  late final Dio _dio;
  final FlutterSecureStorage _secureStorage;

  /// Singleton instance
  static final ApiClient _instance = ApiClient._internal();
  
  factory ApiClient() => _instance;

  ApiClient._internal() : _secureStorage = const FlutterSecureStorage() {
    _dio = Dio(
      BaseOptions(
        baseUrl: AppConfig.baseUrl,
        connectTimeout: AppConfig.requestTimeout,
        receiveTimeout: AppConfig.requestTimeout,
        headers: {
          'Content-Type': 'application/json',
          'Accept': 'application/json',
        },
      ),
    );

    // Add interceptor for authentication
    _dio.interceptors.add(
      InterceptorsWrapper(
        onRequest: _onRequest,
        onResponse: _onResponse,
        onError: _onError,
      ),
    );
  }

  /// Interceptor that runs before each request
  /// Attaches the session token from secure storage
  Future<void> _onRequest(
    RequestOptions options,
    RequestInterceptorHandler handler,
  ) async {
    try {
      // Read session token from secure storage
      final token = await _secureStorage.read(key: AppConfig.sessionTokenKey);
      
      if (token != null && token.isNotEmpty) {
        // Attach bearer token to request headers
        options.headers['Authorization'] = 'Bearer $token';
      }
    } catch (e) {
      // If reading token fails, continue without it
      print('Error reading token: $e');
    }
    
    // Continue with the request
    handler.next(options);
  }

  /// Interceptor that runs after receiving a response
  Future<void> _onResponse(
    Response response,
    ResponseInterceptorHandler handler,
  ) async {
    // You can add global response handling here
    handler.next(response);
  }

  /// Interceptor that runs when an error occurs
  Future<void> _onError(
    DioException error,
    ErrorInterceptorHandler handler,
  ) async {
    // Handle different types of errors with more context
    String errorMessage = 'Network error';

    switch (error.type) {
      case DioExceptionType.connectionTimeout:
        errorMessage = 'Connection timeout - Server not responding';
        print('⚠️ Connection timeout: ${error.requestOptions.path}');
        break;
      case DioExceptionType.sendTimeout:
        errorMessage = 'Send timeout - Request took too long';
        print('⚠️ Send timeout: ${error.requestOptions.path}');
        break;
      case DioExceptionType.receiveTimeout:
        errorMessage = 'Receive timeout - Server response took too long';
        print('⚠️ Receive timeout: ${error.requestOptions.path}');
        break;
      case DioExceptionType.badResponse:
        // Handle HTTP error responses
        final statusCode = error.response?.statusCode;
        if (statusCode == 401) {
          errorMessage = 'Authentication failed - Please login again';
          print('🔒 401 Unauthorized: ${error.requestOptions.path}');
        } else if (statusCode == 403) {
          errorMessage = 'Access forbidden';
          print('🚫 403 Forbidden: ${error.requestOptions.path}');
        } else if (statusCode == 404) {
          errorMessage = 'Resource not found';
          print('❓ 404 Not Found: ${error.requestOptions.path}');
        } else if (statusCode == 500) {
          errorMessage = 'Server error - Please try again later';
          print('💥 500 Server Error: ${error.requestOptions.path}');
        } else {
          errorMessage = 'Request failed: ${error.response?.statusMessage}';
          print('❌ HTTP ${statusCode}: ${error.requestOptions.path}');
        }
        break;
      case DioExceptionType.cancel:
        errorMessage = 'Request cancelled';
        print('🚫 Request cancelled: ${error.requestOptions.path}');
        break;
      case DioExceptionType.unknown:
        errorMessage = 'Connection failed - Check your internet';
        print('🌐 Network error: ${error.message}');
        break;
      default:
        errorMessage = 'An error occurred: ${error.message}';
        print('⚠️ Unknown error: ${error.type}');
    }

    // Attach user-friendly error message
    error = error.copyWith(
      message: errorMessage,
    );

    // Continue with error
    handler.next(error);
  }

  // ============ HTTP Methods ============

  /// GET request
  Future<Response> get(
    String path, {
    Map<String, dynamic>? queryParameters,
    Options? options,
  }) async {
    try {
      final response = await _dio.get(
        path,
        queryParameters: queryParameters,
        options: options,
      );
      return response;
    } catch (e) {
      rethrow;
    }
  }

  /// POST request
  Future<Response> post(
    String path, {
    dynamic data,
    Map<String, dynamic>? queryParameters,
    Options? options,
  }) async {
    try {
      final response = await _dio.post(
        path,
        data: data,
        queryParameters: queryParameters,
        options: options,
      );
      return response;
    } catch (e) {
      rethrow;
    }
  }

  /// PUT request
  Future<Response> put(
    String path, {
    dynamic data,
    Map<String, dynamic>? queryParameters,
    Options? options,
  }) async {
    try {
      final response = await _dio.put(
        path,
        data: data,
        queryParameters: queryParameters,
        options: options,
      );
      return response;
    } catch (e) {
      rethrow;
    }
  }

  /// DELETE request
  Future<Response> delete(
    String path, {
    dynamic data,
    Map<String, dynamic>? queryParameters,
    Options? options,
  }) async {
    try {
      final response = await _dio.delete(
        path,
        data: data,
        queryParameters: queryParameters,
        options: options,
      );
      return response;
    } catch (e) {
      rethrow;
    }
  }

  /// PATCH request
  Future<Response> patch(
    String path, {
    dynamic data,
    Map<String, dynamic>? queryParameters,
    Options? options,
  }) async {
    try {
      final response = await _dio.patch(
        path,
        data: data,
        queryParameters: queryParameters,
        options: options,
      );
      return response;
    } catch (e) {
      rethrow;
    }
  }

  /// Get the Dio instance for advanced usage
  Dio get dio => _dio;

  /// Get the secure storage instance
  FlutterSecureStorage get secureStorage => _secureStorage;
}
