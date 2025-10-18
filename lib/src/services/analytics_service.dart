import 'package:dio/dio.dart';
import '../config/app_config.dart';
import '../core/api/api_client.dart';

/// Service for fetching analytics data from the backend.
/// 
/// This service handles all analytics-related API calls,
/// providing data for charts and summaries on the dashboard.
class AnalyticsService {
  final ApiClient _apiClient;

  AnalyticsService({ApiClient? apiClient})
      : _apiClient = apiClient ?? ApiClient();

  // ============ Dashboard Methods ============

  /// Fetch dashboard summary data
  /// 
  /// Returns aggregated data like total spending, transaction count, etc.
  Future<Map<String, dynamic>> getDashboardSummary({
    DateTime? startDate,
    DateTime? endDate,
  }) async {
    try {
      final queryParameters = <String, dynamic>{};
      
      if (startDate != null) {
        queryParameters['startDate'] = startDate.toIso8601String();
      }
      if (endDate != null) {
        queryParameters['endDate'] = endDate.toIso8601String();
      }

      final response = await _apiClient.get(
        AppConfig.dashboardSummary,
        queryParameters: queryParameters.isNotEmpty ? queryParameters : null,
      );

      return response.data as Map<String, dynamic>;
    } on DioException catch (e) {
      throw _handleDioError(e, 'Failed to fetch dashboard summary');
    } catch (e) {
      throw Exception('Failed to fetch dashboard summary: ${e.toString()}');
    }
  }

  /// Fetch spending by category
  /// 
  /// Returns a map of categories to their total spending amounts
  Future<Map<String, double>> getSpendingByCategory({
    DateTime? startDate,
    DateTime? endDate,
  }) async {
    try {
      final queryParameters = <String, dynamic>{};
      
      if (startDate != null) {
        queryParameters['startDate'] = startDate.toIso8601String();
      }
      if (endDate != null) {
        queryParameters['endDate'] = endDate.toIso8601String();
      }

      final response = await _apiClient.get(
        AppConfig.spendingByCategory,
        queryParameters: queryParameters.isNotEmpty ? queryParameters : null,
      );

      // Parse response into Map<String, double>
      final data = response.data as Map<String, dynamic>;
      final spendingMap = <String, double>{};
      
      data.forEach((key, value) {
        spendingMap[key] = (value as num).toDouble();
      });

      return spendingMap;
    } on DioException catch (e) {
      throw _handleDioError(e, 'Failed to fetch spending by category');
    } catch (e) {
      throw Exception('Failed to fetch spending by category: ${e.toString()}');
    }
  }

  /// Fetch spending over time
  /// 
  /// Returns a list of spending data points for charting
  Future<List<Map<String, dynamic>>> getSpendingOverTime({
    DateTime? startDate,
    DateTime? endDate,
    String? groupBy, // 'day', 'week', 'month'
  }) async {
    try {
      final queryParameters = <String, dynamic>{};
      
      if (startDate != null) {
        queryParameters['startDate'] = startDate.toIso8601String();
      }
      if (endDate != null) {
        queryParameters['endDate'] = endDate.toIso8601String();
      }
      if (groupBy != null) {
        queryParameters['groupBy'] = groupBy;
      }

      final response = await _apiClient.get(
        AppConfig.spendingOverTime,
        queryParameters: queryParameters.isNotEmpty ? queryParameters : null,
      );

      // Parse response
      if (response.data is List) {
        return (response.data as List)
            .map((item) => item as Map<String, dynamic>)
            .toList();
      } else if (response.data is Map && response.data['data'] != null) {
        return (response.data['data'] as List)
            .map((item) => item as Map<String, dynamic>)
            .toList();
      } else {
        throw Exception('Unexpected response format');
      }
    } on DioException catch (e) {
      throw _handleDioError(e, 'Failed to fetch spending over time');
    } catch (e) {
      throw Exception('Failed to fetch spending over time: ${e.toString()}');
    }
  }

  /// Fetch monthly trends
  /// 
  /// Returns trend data comparing current month to previous months
  Future<Map<String, dynamic>> getMonthlyTrends() async {
    try {
      final response = await _apiClient.get(AppConfig.monthlyTrends);
      return response.data as Map<String, dynamic>;
    } on DioException catch (e) {
      throw _handleDioError(e, 'Failed to fetch monthly trends');
    } catch (e) {
      throw Exception('Failed to fetch monthly trends: ${e.toString()}');
    }
  }

  // ============ Helper Methods ============

  /// Handle Dio errors and convert them to user-friendly messages
  Exception _handleDioError(DioException error, String defaultMessage) {
    String message = defaultMessage;

    if (error.response != null) {
      // Server responded with an error
      final statusCode = error.response!.statusCode;
      final data = error.response!.data;

      if (data is Map<String, dynamic> && data['message'] != null) {
        message = data['message'] as String;
      } else if (data is Map<String, dynamic> && data['error'] != null) {
        message = data['error'] as String;
      } else {
        switch (statusCode) {
          case 400:
            message = 'Invalid request parameters.';
            break;
          case 401:
            message = 'Unauthorized. Please log in again.';
            break;
          case 403:
            message = 'Access denied.';
            break;
          case 404:
            message = 'Analytics data not found.';
            break;
          case 500:
            message = 'Server error. Please try again later.';
            break;
          default:
            message = '$defaultMessage (Error $statusCode)';
        }
      }
    } else if (error.type == DioExceptionType.connectionTimeout ||
        error.type == DioExceptionType.receiveTimeout) {
      message = 'Connection timeout. Please check your internet connection.';
    } else if (error.type == DioExceptionType.unknown) {
      message = 'Network error. Please check your internet connection.';
    }

    return Exception(message);
  }
}
