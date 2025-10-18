import 'package:dio/dio.dart';
import '../config/app_config.dart';
import '../core/api/api_client.dart';
import '../models/transaction_model.dart';

/// Service for managing transactions through the backend API.
/// 
/// This service handles all CRUD operations for transactions,
/// communicating with the backend API and transforming data
/// between the API format and the Transaction model.
class TransactionService {
  final ApiClient _apiClient;

  TransactionService({ApiClient? apiClient})
      : _apiClient = apiClient ?? ApiClient();

  // ============ CRUD Operations ============

  /// Fetch all transactions - Direct GET call
  /// 
  /// Optional parameters:
  /// - [startDate]: Filter transactions from this date
  /// - [endDate]: Filter transactions until this date
  /// - [category]: Filter by category
  /// - [limit]: Maximum number of transactions to return
  Future<List<Transaction>> fetchTransactions({
    DateTime? startDate,
    DateTime? endDate,
    String? category,
    int? limit,
  }) async {
    try {
      print('\n============ FETCHING TRANSACTIONS ============');
      print('🔗 GET ${AppConfig.transactions}');
      print('===============================================\n');
      
      // Direct GET call without query parameters
      final response = await _apiClient.get(
        AppConfig.transactions,
        queryParameters: null,
      );

      print('\n============ FETCH RESPONSE ============');
      print('📥 Status: ${response.statusCode}');
      print('📥 Data: ${response.data}');
      print('========================================\n');

      // Parse response - Backend returns {success: true, data: [...]}
      if (response.data is Map && response.data['data'] != null) {
        final transactions = (response.data['data'] as List)
            .map((json) => Transaction.fromJson(json as Map<String, dynamic>))
            .toList();
        print('✅ Fetched ${transactions.length} transactions');
        return transactions;
      } else if (response.data is List) {
        final transactions = (response.data as List)
            .map((json) => Transaction.fromJson(json as Map<String, dynamic>))
            .toList();
        print('✅ Fetched ${transactions.length} transactions');
        return transactions;
      } else if (response.data is Map && response.data['transactions'] != null) {
        final transactions = (response.data['transactions'] as List)
            .map((json) => Transaction.fromJson(json as Map<String, dynamic>))
            .toList();
        print('✅ Fetched ${transactions.length} transactions');
        return transactions;
      } else {
        print('❌ Unexpected response format: ${response.data}');
        throw Exception('Unexpected response format');
      }
    } on DioException catch (e) {
      print('❌ Dio Exception in fetchTransactions: ${e.message}');
      throw _handleDioError(e, 'Failed to fetch transactions');
    } catch (e, stackTrace) {
      print('❌ Exception in fetchTransactions: $e');
      print('   Stack: $stackTrace');
      throw Exception('Failed to fetch transactions: ${e.toString()}');
    }
  }

  /// Add a new transaction
  Future<Transaction> addTransaction(Transaction transaction) async {
    try {
      final requestBody = transaction.toJsonCreate();
      
      print('\n============ ADDING TRANSACTION ============');
      print('🔗 POST ${AppConfig.transactions}');
      print('📤 Request Body: $requestBody');
      print('============================================\n');
      
      final response = await _apiClient.post(
        AppConfig.transactions,
        data: requestBody,
      );

      print('\n============ ADD RESPONSE ============');
      print('📥 Status: ${response.statusCode}');
      print('📥 Data: ${response.data}');
      print('======================================\n');

      // Parse response - Backend may return {success: true, data: {...}}
      if (response.data is Map<String, dynamic>) {
        final data = response.data as Map<String, dynamic>;
        
        // Check for {success: true, data: {...}} format
        if (data['data'] != null) {
          print('✅ Transaction added successfully (data wrapper)');
          return Transaction.fromJson(data['data'] as Map<String, dynamic>);
        }
        // Check for nested transaction object
        else if (data['transaction'] != null) {
          print('✅ Transaction added successfully (nested)');
          return Transaction.fromJson(data['transaction'] as Map<String, dynamic>);
        } 
        // Direct transaction object
        else {
          print('✅ Transaction added successfully');
          return Transaction.fromJson(data);
        }
      } else {
        print('❌ Unexpected response format: ${response.data}');
        throw Exception('Unexpected response format');
      }
    } on DioException catch (e) {
      print('❌ Dio Exception in addTransaction: ${e.message}');
      print('   Response: ${e.response?.data}');
      throw _handleDioError(e, 'Failed to add transaction');
    } catch (e, stackTrace) {
      print('❌ Exception in addTransaction: $e');
      print('   Stack: $stackTrace');
      throw Exception('Failed to add transaction: ${e.toString()}');
    }
  }

  /// Update an existing transaction
  Future<Transaction> updateTransaction(Transaction transaction) async {
    try {
      print('\n============ UPDATING TRANSACTION ============');
      print('🔗 PUT ${AppConfig.transactionById}/${transaction.id}');
      print('📤 Request Body: ${transaction.toJson()}');
      print('==============================================\n');
      
      final response = await _apiClient.put(
        '${AppConfig.transactionById}/${transaction.id}',
        data: transaction.toJson(),
      );

      print('\n============ UPDATE RESPONSE ============');
      print('📥 Status: ${response.statusCode}');
      print('📥 Data: ${response.data}');
      print('=========================================\n');

      // Parse response - Backend may return {success: true, data: {...}}
      if (response.data is Map<String, dynamic>) {
        final data = response.data as Map<String, dynamic>;
        
        // Check for {success: true, data: {...}} format
        if (data['data'] != null) {
          print('✅ Transaction updated successfully (data wrapper)');
          return Transaction.fromJson(data['data'] as Map<String, dynamic>);
        }
        // Check for nested transaction object
        else if (data['transaction'] != null) {
          print('✅ Transaction updated successfully (nested)');
          return Transaction.fromJson(data['transaction'] as Map<String, dynamic>);
        } 
        // Direct transaction object
        else {
          print('✅ Transaction updated successfully');
          return Transaction.fromJson(data);
        }
      } else {
        print('❌ Unexpected response format: ${response.data}');
        throw Exception('Unexpected response format');
      }
    } on DioException catch (e) {
      print('❌ Dio Exception in updateTransaction: ${e.message}');
      print('   Response: ${e.response?.data}');
      throw _handleDioError(e, 'Failed to update transaction');
    } catch (e, stackTrace) {
      print('❌ Exception in updateTransaction: $e');
      print('   Stack: $stackTrace');
      throw Exception('Failed to update transaction: ${e.toString()}');
    }
  }

  /// Delete a transaction by ID
  Future<void> deleteTransaction(String transactionId) async {
    try {
      await _apiClient.delete(
        '${AppConfig.transactionById}/$transactionId',
      );
    } on DioException catch (e) {
      throw _handleDioError(e, 'Failed to delete transaction');
    } catch (e) {
      throw Exception('Failed to delete transaction: ${e.toString()}');
    }
  }

  /// Get a single transaction by ID
  Future<Transaction> getTransactionById(String transactionId) async {
    try {
      final response = await _apiClient.get(
        '${AppConfig.transactionById}/$transactionId',
      );

      // Parse response
      if (response.data is Map<String, dynamic>) {
        final data = response.data as Map<String, dynamic>;
        
        // Check for nested transaction object
        if (data['transaction'] != null) {
          return Transaction.fromJson(data['transaction'] as Map<String, dynamic>);
        } else {
          return Transaction.fromJson(data);
        }
      } else {
        throw Exception('Unexpected response format');
      }
    } on DioException catch (e) {
      throw _handleDioError(e, 'Failed to fetch transaction');
    } catch (e) {
      throw Exception('Failed to fetch transaction: ${e.toString()}');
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
            message = 'Invalid request. Please check your data.';
            break;
          case 401:
            message = 'Unauthorized. Please log in again.';
            break;
          case 403:
            message = 'Access denied.';
            break;
          case 404:
            message = 'Transaction not found.';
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
