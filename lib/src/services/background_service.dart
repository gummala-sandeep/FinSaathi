import 'dart:async';
import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:flutter_background_service/flutter_background_service.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// Background service that runs 24/7 to monitor SMS and notifications
/// for automatic transaction detection.
class BackgroundTransactionService {
  static const String _tag = 'BackgroundService';
  static const int _notificationId = 888;
  static const String _notificationChannelId = 'finsaathi_background_service';
  static const String _notificationChannelName = 'Transaction Monitor';

  static final FlutterLocalNotificationsPlugin _notificationsPlugin =
      FlutterLocalNotificationsPlugin();

  /// Initialize and start the background service
  static Future<void> initialize() async {
    try {
      final service = FlutterBackgroundService();

      // Create notification channel for foreground service
      const AndroidNotificationChannel channel = AndroidNotificationChannel(
        _notificationChannelId,
        _notificationChannelName,
        description: 'Monitors transactions from SMS and notifications',
        importance: Importance.low,
        enableVibration: false,
        playSound: false,
        showBadge: false,
      );

      await _notificationsPlugin
          .resolvePlatformSpecificImplementation<
              AndroidFlutterLocalNotificationsPlugin>()
          ?.createNotificationChannel(channel);

      // Configure background service
      await service.configure(
        androidConfiguration: AndroidConfiguration(
          onStart: onStart,
          autoStart: true,
          isForegroundMode: true,
          notificationChannelId: _notificationChannelId,
          initialNotificationTitle: 'FinSaathi',
          initialNotificationContent: 'Monitoring transactions...',
          foregroundServiceNotificationId: _notificationId,
          foregroundServiceTypes: [AndroidForegroundType.dataSync],
        ),
        iosConfiguration: IosConfiguration(
          autoStart: true,
          onForeground: onStart,
          onBackground: onIosBackground,
        ),
      );

      // Start the service
      await service.startService();
      print('$_tag: Background service initialized and started');
    } catch (e) {
      print('$_tag: Error initializing background service: $e');
    }
  }

  /// Entry point for the background isolate
  @pragma('vm:entry-point')
  static void onStart(ServiceInstance service) async {
    print('$_tag: Background service started');

    // Only execute on Android
    if (service is AndroidServiceInstance) {
      service.on('stopService').listen((event) {
        service.stopSelf();
      });

      // Set foreground notification content
      service.setForegroundNotificationInfo(
        title: 'FinSaathi',
        content: 'Monitoring transactions in background',
      );
    }

    // Listen for transaction events sent from main isolate
    // The main app will listen to EventChannel and forward events here
    service.on('transaction_event').listen((event) async {
      print('$_tag: Received transaction event: $event');
      
      if (event is Map) {
        await _handleTransactionEvent(service, event as Map<dynamic, dynamic>);
      }
    });

    // Periodic health check
    Timer.periodic(const Duration(minutes: 5), (timer) async {
      if (service is AndroidServiceInstance) {
        if (await service.isForegroundService()) {
          print('$_tag: Service health check - running');
          
          // Update notification to show service is active
          service.setForegroundNotificationInfo(
            title: 'FinSaathi',
            content: 'Monitoring transactions (Active)',
          );
        }
      }
    });

    print('$_tag: Event listener configured');
  }

  /// Handle transaction events from SMS or notifications
  static Future<void> _handleTransactionEvent(
    ServiceInstance service,
    Map<dynamic, dynamic> event,
  ) async {
    try {
      final String type = event['type'] as String? ?? 'unknown';
      final String dataJson = event['data'] as String? ?? '{}';
      
      print('$_tag: Processing $type event');
      
      final Map<String, dynamic> data = jsonDecode(dataJson);
      
      // Extract transaction details
      final double? amount = _parseDouble(data['amount']);
      final String transactionType = data['type'] as String? ?? 'unknown';
      final String source = data['source'] as String? ?? type;
      
      if (amount == null || amount <= 0) {
        print('$_tag: Invalid amount, skipping event');
        return;
      }

      // Create transaction object
      final Map<String, dynamic> transaction = {
        'amount': amount,
        'type': transactionType,
        'source': source,
        'timestamp': data['timestamp'] ?? DateTime.now().millisecondsSinceEpoch,
        'raw_data': dataJson,
        'processed_at': DateTime.now().toIso8601String(),
      };

      // Add additional fields based on source
      if (source == 'sms') {
        transaction['sender'] = data['sender'];
        transaction['message'] = data['message'];
        transaction['account_number'] = data['accountNumber'];
        transaction['balance'] = data['balance'];
        transaction['reference'] = data['reference'];
        transaction['merchant'] = data['merchant'];
      } else if (source == 'notification') {
        transaction['app'] = data['app'];
        transaction['title'] = data['title'];
        transaction['text'] = data['text'];
        transaction['upi_reference'] = data['upiReference'];
      }

      print('$_tag: Transaction extracted: $transaction');

      // Save transaction to pending queue
      await _saveTransactionToQueue(transaction);

      // Notify main UI about new transaction
      service.invoke(
        'update',
        {
          'action': 'new_transaction',
          'transaction': transaction,
        },
      );

      // Show notification to user
      await _showTransactionNotification(transaction);

      // Update foreground notification
      if (service is AndroidServiceInstance) {
        service.setForegroundNotificationInfo(
          title: 'FinSaathi',
          content: 'New transaction detected: ₹${amount.toStringAsFixed(2)}',
        );
      }

      print('$_tag: Transaction event processed successfully');
    } catch (e, stackTrace) {
      print('$_tag: Error handling transaction event: $e');
      print('$_tag: Stack trace: $stackTrace');
    }
  }

  /// Save transaction to local queue for later processing
  static Future<void> _saveTransactionToQueue(
    Map<String, dynamic> transaction,
  ) async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final List<String> queue =
          prefs.getStringList('pending_transactions') ?? [];

      queue.add(jsonEncode(transaction));

      // Keep only last 100 transactions in queue
      if (queue.length > 100) {
        queue.removeRange(0, queue.length - 100);
      }

      await prefs.setStringList('pending_transactions', queue);
      print('$_tag: Transaction saved to queue (${queue.length} pending)');
    } catch (e) {
      print('$_tag: Error saving transaction to queue: $e');
    }
  }

  /// Show notification to user about detected transaction
  static Future<void> _showTransactionNotification(
    Map<String, dynamic> transaction,
  ) async {
    try {
      final double amount = transaction['amount'] as double? ?? 0.0;
      final String type = transaction['type'] as String? ?? 'unknown';
      final String source = transaction['source'] as String? ?? 'unknown';

      final bool isCredit = type.toLowerCase() == 'credit';
      final String emoji = isCredit ? '💰' : '💸';
      final String action = isCredit ? 'Received' : 'Spent';

      const AndroidNotificationDetails androidDetails =
          AndroidNotificationDetails(
        'finsaathi_transactions',
        'Transaction Alerts',
        channelDescription: 'Notifications for detected transactions',
        importance: Importance.high,
        priority: Priority.high,
        showWhen: true,
        enableVibration: true,
        playSound: true,
        icon: '@mipmap/ic_launcher', // Add missing icon
      );

      const NotificationDetails notificationDetails =
          NotificationDetails(android: androidDetails);

      await _notificationsPlugin.show(
        DateTime.now().millisecondsSinceEpoch % 100000,
        '$emoji Transaction Detected',
        '$action ₹${amount.toStringAsFixed(2)} via $source',
        notificationDetails,
      );

      print('$_tag: Transaction notification shown');
    } catch (e) {
      print('$_tag: Error showing notification: $e');
    }
  }

  /// Parse double from dynamic value
  static double? _parseDouble(dynamic value) {
    if (value == null) return null;
    if (value is double) return value;
    if (value is int) return value.toDouble();
    if (value is String) return double.tryParse(value);
    return null;
  }

  /// iOS background handler
  @pragma('vm:entry-point')
  static bool onIosBackground(ServiceInstance service) {
    WidgetsFlutterBinding.ensureInitialized();
    print('$_tag: iOS background handler called');
    return true;
  }

  /// Stop the background service
  static Future<void> stopService() async {
    try {
      final service = FlutterBackgroundService();
      service.invoke('stopService');
      print('$_tag: Background service stop requested');
    } catch (e) {
      print('$_tag: Error stopping service: $e');
    }
  }

  /// Check if service is running
  static Future<bool> isServiceRunning() async {
    try {
      final service = FlutterBackgroundService();
      return await service.isRunning();
    } catch (e) {
      print('$_tag: Error checking service status: $e');
      return false;
    }
  }

  /// Get pending transactions from queue
  static Future<List<Map<String, dynamic>>> getPendingTransactions() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final List<String> queue =
          prefs.getStringList('pending_transactions') ?? [];

      return queue.map((json) {
        return jsonDecode(json) as Map<String, dynamic>;
      }).toList();
    } catch (e) {
      print('$_tag: Error getting pending transactions: $e');
      return [];
    }
  }

  /// Clear pending transactions queue
  static Future<void> clearPendingTransactions() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.remove('pending_transactions');
      print('$_tag: Pending transactions cleared');
    } catch (e) {
      print('$_tag: Error clearing pending transactions: $e');
    }
  }
}
