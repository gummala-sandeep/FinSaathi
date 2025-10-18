import 'dart:convert';
import 'package:http/http.dart' as http;
import 'package:flutter_dotenv/flutter_dotenv.dart';

/// Service to send messages to the categorization API
/// Handles both OCR scanned data and notification listener messages
/// 
/// API Format: { timestamp: ISO8601, message: String }
class CategorizationService {
  // Get categorization endpoint from .env file
  final String categorizeEndpoint = dotenv.env['CATEGORIZE_ENDPOINT'] ?? 'http://74.225.144.0:8000/api/categorize/sms';

  /// Send OCR scanned message to categorization API
  /// 
  /// Parameters:
  /// - [message]: The raw OCR extracted text from the bill
  /// - [timestamp]: Optional timestamp, defaults to current time
  /// 
  /// Returns: Response from the categorization API with success status
  Future<Map<String, dynamic>> categorizeOcrMessage({
    required String message,
    DateTime? timestamp,
  }) async {
    try {
      // Use provided timestamp or current time
      final messageTimestamp = timestamp ?? DateTime.now();

      // Build request body in the required format: { timestamp, sms_text }
      final requestBody = {
        'timestamp': messageTimestamp.toIso8601String(),
        'sms_text': message,
      };

      return await _sendToCategorizationApi(requestBody, source: 'OCR');
    } catch (e) {
      print('❌ Error categorizing OCR message: $e');
      throw Exception('Failed to categorize OCR message: $e');
    }
  }

  /// Send notification listener message to categorization API
  /// 
  /// Parameters:
  /// - [message]: The notification text/message
  /// - [timestamp]: Optional timestamp, defaults to current time
  /// 
  /// Returns: Response from the categorization API with success status
  Future<Map<String, dynamic>> categorizeNotificationMessage({
    required String message,
    DateTime? timestamp,
  }) async {
    try {
      // Use provided timestamp or current time
      final messageTimestamp = timestamp ?? DateTime.now();

      // Build request body in the required format: { timestamp, sms_text }
      final requestBody = {
        'timestamp': messageTimestamp.toIso8601String(),
        'sms_text': message,
      };

      return await _sendToCategorizationApi(requestBody, source: 'Notification');
    } catch (e) {
      print('❌ Error categorizing notification message: $e');
      throw Exception('Failed to categorize notification message: $e');
    }
  }

  /// Generic method to send message to categorization API
  /// 
  /// Parameters:
  /// - [requestBody]: The request body containing timestamp and message
  /// - [source]: Source identifier for logging (OCR or Notification)
  /// 
  /// Returns: Parsed response from the API
  Future<Map<String, dynamic>> _sendToCategorizationApi(
    Map<String, dynamic> requestBody, {
    String source = 'Unknown',
  }) async {
    try {
      // Use the full endpoint URL from .env
      final String apiUrl = categorizeEndpoint;

      print('\n============ CATEGORIZATION API DEBUG ============');
      print('📍 Source: $source');
      print('🔗 URL: $apiUrl');
      print('📤 Request Headers: {"Content-Type": "application/json"}');
      print('📤 Request Body:');
      print('   timestamp: ${requestBody['timestamp']}');
      print('   sms_text: ${requestBody['sms_text']}');
      print('📤 Full JSON: ${json.encode(requestBody)}');
      print('==================================================\n');

      final startTime = DateTime.now();

      // Send POST request
      final response = await http.post(
        Uri.parse(apiUrl),
        headers: {
          'Content-Type': 'application/json',
        },
        body: json.encode(requestBody),
      ).timeout(
        const Duration(seconds: 30),
        onTimeout: () {
          throw Exception('Request timeout after 30 seconds');
        },
      );

      final duration = DateTime.now().difference(startTime);

      print('\n============ CATEGORIZATION API RESPONSE ============');
      print('⏱️  Duration: ${duration.inMilliseconds}ms');
      print('📥 Status Code: ${response.statusCode}');
      print('📥 Response Headers: ${response.headers}');
      print('📥 Response Body: ${response.body}');
      print('=====================================================\n');

      if (response.statusCode == 200 || response.statusCode == 201) {
        try {
          final data = json.decode(response.body);
          
          print('\n✅ ============ SUCCESS ============');
          print('✅ $source message categorized successfully');
          print('📊 Full Response: $data');
          
          // Check for success field in response
          if (data.containsKey('success')) {
            print('✅ Success Status: ${data['success']}');
          }
          
          // Log extracted transaction data
          if (data.containsKey('transaction')) {
            print('💰 Transaction Data: ${data['transaction']}');
          }
          if (data.containsKey('amount')) {
            print('💵 Amount: ${data['amount']}');
          }
          if (data.containsKey('category')) {
            print('📂 Category: ${data['category']}');
          }
          if (data.containsKey('merchant')) {
            print('🏪 Merchant: ${data['merchant']}');
          }
          if (data.containsKey('message')) {
            print('💬 Message: ${data['message']}');
          }
          
          print('==================================\n');
          
          return data as Map<String, dynamic>;
        } catch (e) {
          print('❌ ERROR: Failed to parse response JSON');
          print('   Error: $e');
          print('   Raw body: ${response.body}');
          throw Exception('Failed to parse categorization response: $e');
        }
      } else {
        print('❌ ERROR: Categorization API returned error status');
        print('   Status: ${response.statusCode}');
        print('   Body: ${response.body}');
        
        // Try to parse error message from response
        String errorMessage;
        try {
          final errorData = json.decode(response.body);
          errorMessage = errorData['message'] ?? errorData['error'] ?? response.body;
        } catch (e) {
          errorMessage = response.body;
        }
        
        throw Exception('Categorization API error (${response.statusCode}): $errorMessage');
      }
    } on http.ClientException catch (e) {
      print('\n❌ NETWORK ERROR: Client exception');
      print('   Error: $e');
      print('   Details: Cannot connect to server');
      rethrow;
    } on FormatException catch (e) {
      print('\n❌ FORMAT ERROR: Invalid response format');
      print('   Error: $e');
      rethrow;
    } catch (e, stackTrace) {
      print('\n❌ UNEXPECTED ERROR in categorization API');
      print('   Error Type: ${e.runtimeType}');
      print('   Error: $e');
      print('   Stack Trace: $stackTrace');
      rethrow;
    }
  }

  /// Send batch of messages to categorization API
  /// Useful for processing multiple notification messages at once
  /// 
  /// Parameters:
  /// - [messages]: List of messages with their timestamps
  /// 
  /// Returns: List of categorization responses
  Future<List<Map<String, dynamic>>> categorizeBatchMessages({
    required List<Map<String, dynamic>> messages,
  }) async {
    final results = <Map<String, dynamic>>[];

    for (final messageData in messages) {
      try {
        final message = messageData['message'] as String?;
        final timestampStr = messageData['timestamp'] as String?;

        if (message == null || message.isEmpty) {
          print('⚠️ Skipping empty message');
          continue;
        }

        DateTime? timestamp;
        if (timestampStr != null) {
          try {
            timestamp = DateTime.parse(timestampStr);
          } catch (e) {
            print('⚠️ Invalid timestamp format: $timestampStr');
          }
        }

        final result = await categorizeNotificationMessage(
          message: message,
          timestamp: timestamp,
        );

        results.add(result);
      } catch (e) {
        print('⚠️ Error processing message: $e');
        // Continue with next message
      }
    }

    return results;
  }

  /// Extract and categorize message from OCR response data
  /// Convenience method that extracts the raw text from OCR data
  /// 
  /// Parameters:
  /// - [ocrData]: The OCR response data containing extracted information
  /// 
  /// Returns: Categorization response
  Future<Map<String, dynamic>> categorizeFromOcrData({
    required Map<String, dynamic> ocrData,
  }) async {
    try {
      // Extract raw text or create a formatted message
      String message;

      if (ocrData['raw_text'] != null) {
        // If raw text is available, use it
        message = ocrData['raw_text'] as String;
      } else {
        // Otherwise, create a formatted message from extracted fields
        final parts = <String>[];

        if (ocrData['merchant'] != null && ocrData['merchant'].toString().isNotEmpty) {
          parts.add('Merchant: ${ocrData['merchant']}');
        }
        if (ocrData['amount'] != null) {
          parts.add('Amount: ₹${ocrData['amount']}');
        }
        if (ocrData['date'] != null) {
          parts.add('Date: ${ocrData['date']}');
        }
        if (ocrData['description'] != null && ocrData['description'].toString().isNotEmpty) {
          parts.add('Description: ${ocrData['description']}');
        }

        message = parts.join(', ');
      }

      if (message.isEmpty) {
        throw Exception('No message content to categorize');
      }

      // Extract timestamp if available
      DateTime? timestamp;
      if (ocrData['date'] != null) {
        try {
          if (ocrData['date'] is DateTime) {
            timestamp = ocrData['date'] as DateTime;
          } else if (ocrData['date'] is String) {
            timestamp = DateTime.parse(ocrData['date'] as String);
          }
        } catch (e) {
          print('⚠️ Could not parse date from OCR data: ${ocrData['date']}');
        }
      }

      return await categorizeOcrMessage(
        message: message,
        timestamp: timestamp,
      );
    } catch (e) {
      print('❌ Error categorizing from OCR data: $e');
      rethrow;
    }
  }
}
