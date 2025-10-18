import 'dart:async';
import 'package:flutter/services.dart';
import 'package:flutter_background_service/flutter_background_service.dart';

/// Service to bridge native events from EventChannel to background service
class NativeEventBridge {
  static const String _tag = 'NativeEventBridge';
  static const String _eventChannel = 'com.finsaathi.EVENTS';
  
  static StreamSubscription? _eventSubscription;
  static bool _isListening = false;

  /// Start listening to native events and forward to background service
  static Future<void> startListening() async {
    if (_isListening) {
      print('$_tag: Already listening to native events');
      return;
    }

    try {
      const EventChannel eventChannel = EventChannel(_eventChannel);
      final service = FlutterBackgroundService();

      print('$_tag: Starting to listen for native events...');

      _eventSubscription = eventChannel.receiveBroadcastStream().listen(
        (dynamic event) async {
          print('$_tag: Received event from native: $event');
          
          if (event is Map) {
            try {
              // Convert Map<dynamic, dynamic> to Map<String, dynamic>
              final eventData = Map<String, dynamic>.from(event);
              
              // Forward the event to background service
              service.invoke('transaction_event', eventData);
              print('$_tag: Event forwarded to background service');
            } catch (e) {
              print('$_tag: Error forwarding event: $e');
            }
          }
        },
        onError: (dynamic error) {
          print('$_tag: Error receiving event from native: $error');
        },
        onDone: () {
          print('$_tag: Event stream closed');
          _isListening = false;
        },
        cancelOnError: false,
      );

      _isListening = true;
      print('$_tag: Successfully started listening to native events');
    } catch (e) {
      print('$_tag: Error starting event listener: $e');
      _isListening = false;
    }
  }

  /// Stop listening to native events
  static Future<void> stopListening() async {
    if (_eventSubscription != null) {
      await _eventSubscription?.cancel();
      _eventSubscription = null;
      _isListening = false;
      print('$_tag: Stopped listening to native events');
    }
  }

  /// Check if currently listening
  static bool get isListening => _isListening;
}
