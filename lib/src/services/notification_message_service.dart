import 'dart:async';
import 'dart:convert';
import 'package:flutter/services.dart';
import 'categorization_service.dart';

/// Service to handle notification messages from Android NotificationListener
/// Receives transaction notifications and sends them to the categorization API
class NotificationMessageService {
  static const platform = MethodChannel('com.finsaathi.METHODS');
  static const EventChannel eventChannel = EventChannel('com.finsaathi.EVENTS');
  
  final CategorizationService _categorizationService = CategorizationService();
  
  StreamSubscription? _notificationSubscription;
  
  /// Start listening for notification events
  void startListening() {
    print('🔔 Starting notification listener...');
    
    _notificationSubscription = eventChannel
        .receiveBroadcastStream()
        .listen(
          _handleNotification,
          onError: (error) {
            print('❌ Error receiving notification: $error');
          },
          onDone: () {
            print('✅ Notification stream closed');
          },
        );
  }
  
  /// Stop listening for notification events
  void stopListening() {
    print('🔕 Stopping notification listener...');
    _notificationSubscription?.cancel();
    _notificationSubscription = null;
  }
  
  /// Handle incoming notification
  void _handleNotification(dynamic notification) async {
    try {
      print('\n============ NOTIFICATION RECEIVED ============');
      print('📱 Raw notification data: $notification');
      print('📱 Type: ${notification.runtimeType}');
      print('===============================================\n');
      
      if (notification is Map) {
        final topLevelData = Map<String, dynamic>.from(notification);
        
        print('📊 Top-Level Notification Fields:');
        topLevelData.forEach((key, value) {
          print('   $key: $value');
        });
        
        // Extract the nested 'data' field
        final dataField = topLevelData['data'];
        Map<String, dynamic> notificationData;
        
        if (dataField is String) {
          // If 'data' is a JSON string, parse it
          print('📦 Parsing data field as JSON string');
          notificationData = Map<String, dynamic>.from(json.decode(dataField));
        } else if (dataField is Map) {
          // If 'data' is already a Map, use it directly
          print('📦 Using data field as Map');
          notificationData = Map<String, dynamic>.from(dataField);
        } else {
          // Fallback: use top-level data if no nested 'data' field
          print('� No nested data field, using top-level data');
          notificationData = topLevelData;
        }
        
        print('📊 Extracted Notification Data:');
        notificationData.forEach((key, value) {
          print('   $key: $value');
        });
        
        // Extract message and timestamp from the nested data
        final text = notificationData['text'] as String?;
        final title = notificationData['title'] as String?;
        final timestamp = notificationData['timestamp'] as int?;
        final app = notificationData['app'] as String?;
        final source = notificationData['source'] as String?;
        
        print('\n📝 Extracted Fields:');
        print('   Title: $title');
        print('   Text: $text');
        print('   Timestamp: $timestamp');
        print('   App: $app');
        print('   Source: $source');
        
        // Create full message
        String message = '';
        if (title != null && title.isNotEmpty) {
          message += '$title\n';
        }
        if (text != null && text.isNotEmpty) {
          message += text;
        }
        
        if (message.isEmpty) {
          print('⚠️ WARNING: Empty notification message, skipping');
          print('   Title was: $title');
          print('   Text was: $text');
          return;
        }
        
        // Convert timestamp (milliseconds since epoch) to DateTime
        DateTime? messageTimestamp;
        if (timestamp != null) {
          try {
            messageTimestamp = DateTime.fromMillisecondsSinceEpoch(timestamp);
            print('⏰ Parsed timestamp: $messageTimestamp');
          } catch (e) {
            print('⚠️ WARNING: Failed to parse timestamp: $e');
            messageTimestamp = DateTime.now();
            print('   Using current time instead: $messageTimestamp');
          }
        } else {
          messageTimestamp = DateTime.now();
          print('⚠️ No timestamp provided, using current time: $messageTimestamp');
        }
        
        print('\n📤 Preparing to send to categorization API...');
        print('   Message length: ${message.length} characters');
        print('   Message preview: ${message.length > 100 ? message.substring(0, 100) + "..." : message}');
        
        // Send to categorization API
        await _sendToCategorizationApi(
          message: message,
          timestamp: messageTimestamp,
          notificationData: notificationData,
        );
        
      } else {
        print('⚠️ WARNING: Unexpected notification format');
        print('   Expected: Map');
        print('   Got: ${notification.runtimeType}');
        print('   Value: $notification');
      }
    } catch (e, stackTrace) {
      print('\n❌ ERROR: Failed to handle notification');
      print('   Error Type: ${e.runtimeType}');
      print('   Error: $e');
      print('   Stack Trace: $stackTrace');
    }
  }
  
  /// Send notification message to categorization API
  Future<void> _sendToCategorizationApi({
    required String message,
    DateTime? timestamp,
    Map<String, dynamic>? notificationData,
  }) async {
    try {
      print('\n============ SENDING TO CATEGORIZATION API ============');
      print('📝 Message: $message');
      print('⏰ Timestamp: $timestamp');
      print('📊 Notification Data: $notificationData');
      print('=======================================================\n');
      
      final response = await _categorizationService.categorizeNotificationMessage(
        message: message,
        timestamp: timestamp,
      );
      
      print('\n============ CATEGORIZATION SUCCESS ============');
      print('✅ Notification categorized successfully');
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
      print('================================================\n');
      
      // You can emit an event or call a callback here to update UI
      // For example, notify a provider to refresh transactions
      
    } catch (e, stackTrace) {
      print('\n============ CATEGORIZATION FAILED ============');
      print('❌ ERROR: Failed to send notification to categorization API');
      print('   Error Type: ${e.runtimeType}');
      print('   Error: $e');
      print('   Stack Trace: $stackTrace');
      print('   Message that failed: $message');
      print('   Timestamp: $timestamp');
      print('===============================================\n');
      // Don't rethrow - we don't want to break the notification listener
    }
  }
  
  /// Check if notification listener is enabled
  Future<bool> isNotificationListenerEnabled() async {
    try {
      final result = await platform.invokeMethod('isNotificationListenerEnabled');
      return result as bool;
    } on PlatformException catch (e) {
      print('❌ Error checking notification listener status: ${e.message}');
      return false;
    }
  }
  
  /// Open notification listener settings
  Future<void> openNotificationListenerSettings() async {
    try {
      await platform.invokeMethod('openNotificationListenerSettings');
    } on PlatformException catch (e) {
      print('❌ Error opening notification listener settings: ${e.message}');
    }
  }
  
  /// Request notification listener permission
  Future<bool> requestNotificationListenerPermission() async {
    try {
      final isEnabled = await isNotificationListenerEnabled();
      
      if (!isEnabled) {
        await openNotificationListenerSettings();
        // Wait a bit for user to enable
        await Future.delayed(Duration(seconds: 1));
        return await isNotificationListenerEnabled();
      }
      
      return true;
    } catch (e) {
      print('❌ Error requesting notification listener permission: $e');
      return false;
    }
  }
}
