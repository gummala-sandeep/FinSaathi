import 'dart:io';
import 'package:http/http.dart' as http;
import 'dart:convert';
import 'package:flutter_dotenv/flutter_dotenv.dart';
import 'package:path/path.dart' as path;
import 'package:http_parser/http_parser.dart';
import 'categorization_service.dart';

/// Service to handle OCR (Optical Character Recognition) for bill scanning using backend API
class OcrService {
  // Get base URL and OCR endpoint from .env file
  final String baseUrl = dotenv.env['BASE_URL'] ?? 'http://74.225.144.0:5000/api/';
  final String ocrEndpoint = dotenv.env['OCR_IMAGE_UPLOAD_ENDPOINT'] ?? '/ocr/extract';
  
  // Categorization service instance
  final CategorizationService _categorizationService = CategorizationService();

  /// Scan bill image and extract transaction data using backend OCR API
  Future<Map<String, dynamic>> scanBill(File imageFile) async {
    try {
      // Build full API URL
      final String apiUrl = baseUrl.endsWith('/') 
          ? '$baseUrl${ocrEndpoint.startsWith('/') ? ocrEndpoint.substring(1) : ocrEndpoint}'
          : '$baseUrl$ocrEndpoint';
      
      print('\n============ OCR API DEBUG ============');
      print('🔗 URL: $apiUrl');
      print('📁 Image File: ${imageFile.path}');
      print('📏 File Size: ${await imageFile.length()} bytes');
      print('=======================================\n');
      
      // Create multipart request
      var request = http.MultipartRequest('POST', Uri.parse(apiUrl));
      
      // Get file extension
      String extension = path.extension(imageFile.path).toLowerCase();
      if (extension.isEmpty || extension == '.') {
        extension = '.jpg'; // Default to jpg if no extension
      }
      
      // Determine MIME type based on extension
      String mimeType;
      switch (extension) {
        case '.png':
          mimeType = 'image/png';
          break;
        case '.jpg':
        case '.jpeg':
          mimeType = 'image/jpeg';
          break;
        case '.gif':
          mimeType = 'image/gif';
          break;
        case '.bmp':
          mimeType = 'image/bmp';
          break;
        case '.tiff':
        case '.tif':
          mimeType = 'image/tiff';
          break;
        default:
          mimeType = 'image/jpeg'; // Default to jpeg
          extension = '.jpg';
      }
      
      // Attach image file with proper content type and filename
      request.files.add(
        await http.MultipartFile.fromPath(
          'image',
          imageFile.path,
          filename: 'bill$extension',
          contentType: MediaType.parse(mimeType),
        ),
      );

      print('📤 Uploading image: ${imageFile.path}');
      print('📄 Filename: bill$extension');
      print('🎭 MIME Type: $mimeType');
      
      final startTime = DateTime.now();
      
      // Send request
      final streamedResponse = await request.send().timeout(
        const Duration(seconds: 60),
        onTimeout: () {
          throw Exception('OCR request timeout after 60 seconds');
        },
      );
      final response = await http.Response.fromStream(streamedResponse);

      final duration = DateTime.now().difference(startTime);

      print('\n============ OCR API RESPONSE ============');
      print('⏱️  Duration: ${duration.inMilliseconds}ms');
      print('📥 Status Code: ${response.statusCode}');
      print('📥 Response Headers: ${response.headers}');
      print('📥 Response Body: ${response.body}');
      print('==========================================\n');
      
      if (response.statusCode == 200) {
        try {
          final data = json.decode(response.body);
          print('✅ OCR Response parsed successfully');
          
          final parsedData = _parseOcrResponse(data);
          print('📊 Parsed OCR Data:');
          print('   Merchant: ${parsedData['merchant']}');
          print('   Amount: ${parsedData['amount']}');
          print('   Date: ${parsedData['date']}');
          print('   Category: ${parsedData['category']}');
          
          // Send to categorization API in the background
          _sendToCategorizationApi(parsedData).then((_) {
            print('✅ OCR data sent to categorization API');
          }).catchError((error) {
            print('⚠️ Failed to send to categorization API: $error');
            // Don't throw error, just log it - OCR still succeeded
          });
          
          return parsedData;
        } catch (e, stackTrace) {
          print('❌ ERROR: Failed to parse OCR response JSON');
          print('   Error: $e');
          print('   Stack Trace: $stackTrace');
          print('   Raw body: ${response.body}');
          throw Exception('Failed to parse OCR response: $e');
        }
      } else {
        print('❌ ERROR: OCR API returned error status');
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
        
        throw Exception('OCR API error (${response.statusCode}): $errorMessage');
      }
    } on http.ClientException catch (e) {
      print('\n❌ NETWORK ERROR: Client exception in OCR');
      print('   Error: $e');
      print('   Details: Cannot connect to OCR server');
      throw Exception('Network error: Cannot connect to OCR server - $e');
    } on FormatException catch (e) {
      print('\n❌ FORMAT ERROR: Invalid OCR response format');
      print('   Error: $e');
      throw Exception('Invalid OCR response format: $e');
    } catch (e, stackTrace) {
      print('\n❌ UNEXPECTED ERROR in OCR scan');
      print('   Error Type: ${e.runtimeType}');
      print('   Error: $e');
      print('   Stack Trace: $stackTrace');
      throw Exception('Failed to scan bill: $e');
    }
  }
  
  /// Send OCR data to categorization API
  Future<void> _sendToCategorizationApi(Map<String, dynamic> ocrData) async {
    try {
      print('\n============ SENDING OCR TO CATEGORIZATION API ============');
      print('📊 OCR Data: $ocrData');
      print('===========================================================\n');
      
      final response = await _categorizationService.categorizeFromOcrData(ocrData: ocrData);
      
      print('\n============ OCR CATEGORIZATION SUCCESS ============');
      print('✅ OCR data categorized successfully');
      print('📥 Response: $response');
      
      // Check for specific fields in response
      if (response.containsKey('category')) {
        print('📂 Category: ${response['category']}');
      }
      if (response.containsKey('confidence')) {
        print('🎯 Confidence: ${response['confidence']}');
      }
      if (response.containsKey('extracted_data')) {
        print('📊 Extracted Data: ${response['extracted_data']}');
      }
      print('====================================================\n');
    } catch (e, stackTrace) {
      print('\n============ OCR CATEGORIZATION FAILED ============');
      print('⚠️ ERROR: Failed to send OCR data to categorization');
      print('   Error Type: ${e.runtimeType}');
      print('   Error: $e');
      print('   Stack Trace: $stackTrace');
      print('   OCR Data that failed: $ocrData');
      print('===================================================\n');
      rethrow;
    }
  }

  /// Parse OCR API response
  Map<String, dynamic> _parseOcrResponse(Map<String, dynamic> data) {
    return {
      'merchant': data['merchant'] ?? data['vendor'] ?? '',
      'amount': _parseAmount(data['total'] ?? data['amount']),
      'date': _parseDate(data['date']),
      'category': data['category'] ?? 'Other',
      'description': data['description'] ?? '',
      'raw_data': data,
    };
  }

  double? _parseAmount(dynamic value) {
    if (value == null) return null;
    if (value is double) return value;
    if (value is int) return value.toDouble();
    
    if (value is String) {
      final cleaned = value.replaceAll(RegExp(r'[₹$€£,\s]'), '').replaceAll(RegExp(r'[^\d.]'), '');
      return double.tryParse(cleaned);
    }
    return null;
  }

  DateTime? _parseDate(dynamic value) {
    if (value == null) return DateTime.now();
    if (value is String) {
      try {
        return DateTime.parse(value);
      } catch (e) {
        return DateTime.now();
      }
    }
    return DateTime.now();
  }
}
