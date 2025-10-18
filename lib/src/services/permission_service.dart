import 'package:permission_handler/permission_handler.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

/// Service to handle permission requests for background automation
class PermissionService {
  static const String _tag = 'PermissionService';
  static const MethodChannel _methodChannel = MethodChannel('com.finsaathi.METHODS');

  /// Request all permissions required for background service
  static Future<bool> requestAllPermissions(BuildContext context) async {
    try {
      // Request SMS permissions
      final smsGranted = await requestSmsPermissions(context);
      
      // Request notification permissions
      final notificationGranted = await requestNotificationPermissions(context);
      
      // Request notification listener access (requires user action)
      await requestNotificationListenerAccess(context);

      print('$_tag: SMS permissions: $smsGranted');
      print('$_tag: Notification permissions: $notificationGranted');

      return smsGranted && notificationGranted;
    } catch (e) {
      print('$_tag: Error requesting permissions: $e');
      return false;
    }
  }

  /// Request SMS read and receive permissions
  static Future<bool> requestSmsPermissions(BuildContext context) async {
    try {
      final status = await [
        Permission.sms,
      ].request();

      final smsGranted = status[Permission.sms]?.isGranted ?? false;

      if (!smsGranted) {
        if (context.mounted) {
          await _showPermissionDialog(
            context,
            'SMS Permissions Required',
            'FinSaathi needs SMS permissions to automatically detect transactions from banking SMS messages.',
            Permission.sms,
          );
        }
      }

      return smsGranted;
    } catch (e) {
      print('$_tag: Error requesting SMS permissions: $e');
      return false;
    }
  }

  /// Request notification permissions
  static Future<bool> requestNotificationPermissions(BuildContext context) async {
    try {
      final status = await Permission.notification.request();

      if (!status.isGranted) {
        if (context.mounted) {
          await _showPermissionDialog(
            context,
            'Notification Permissions Required',
            'FinSaathi needs notification permissions to show you alerts about detected transactions.',
            Permission.notification,
          );
        }
        return false;
      }

      return true;
    } catch (e) {
      print('$_tag: Error requesting notification permissions: $e');
      return false;
    }
  }

  /// Request notification listener access (requires system settings)
  static Future<void> requestNotificationListenerAccess(BuildContext context) async {
    if (!context.mounted) return;

    // Check if already enabled
    final isEnabled = await isNotificationListenerEnabled();
    if (isEnabled) {
      print('$_tag: NotificationListener already enabled');
      return;
    }

    await showDialog(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Enable Notification Access'),
        content: const Text(
          'To automatically detect UPI transactions from notifications, '
          'please enable notification access for FinSaathi in the next screen.\n\n'
          '1. Find "FinSaathi" in the list\n'
          '2. Toggle it ON\n'
          '3. Return to the app',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(context).pop(),
            child: const Text('Cancel'),
          ),
          ElevatedButton(
            onPressed: () async {
              Navigator.of(context).pop();
              await openNotificationListenerSettings();
            },
            child: const Text('Open Settings'),
          ),
        ],
      ),
    );
  }
  
  /// Check if NotificationListener service is enabled
  static Future<bool> isNotificationListenerEnabled() async {
    try {
      final result = await _methodChannel.invokeMethod<bool>('isNotificationListenerEnabled');
      return result ?? false;
    } catch (e) {
      print('$_tag: Error checking NotificationListener: $e');
      return false;
    }
  }
  
  /// Open system settings for NotificationListener
  static Future<void> openNotificationListenerSettings() async {
    try {
      await _methodChannel.invokeMethod('openNotificationListenerSettings');
    } catch (e) {
      print('$_tag: Error opening NotificationListener settings: $e');
    }
  }

  /// Check if all required permissions are granted
  static Future<bool> checkAllPermissions() async {
    try {
      final smsStatus = await Permission.sms.status;
      final notificationStatus = await Permission.notification.status;

      return smsStatus.isGranted && notificationStatus.isGranted;
    } catch (e) {
      print('$_tag: Error checking permissions: $e');
      return false;
    }
  }

  /// Check if SMS permissions are granted
  static Future<bool> checkSmsPermissions() async {
    try {
      final status = await Permission.sms.status;
      return status.isGranted;
    } catch (e) {
      print('$_tag: Error checking SMS permissions: $e');
      return false;
    }
  }

  /// Check if notification permissions are granted
  static Future<bool> checkNotificationPermissions() async {
    try {
      final status = await Permission.notification.status;
      return status.isGranted;
    } catch (e) {
      print('$_tag: Error checking notification permissions: $e');
      return false;
    }
  }

  /// Show permission rationale dialog
  static Future<void> _showPermissionDialog(
    BuildContext context,
    String title,
    String message,
    Permission permission,
  ) async {
    if (!context.mounted) return;

    await showDialog(
      context: context,
      builder: (context) => AlertDialog(
        title: Text(title),
        content: Text(message),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(context).pop(),
            child: const Text('Cancel'),
          ),
          ElevatedButton(
            onPressed: () async {
              Navigator.of(context).pop();
              final status = await permission.request();
              
              if (!status.isGranted) {
                // If still denied, open app settings
                if (context.mounted) {
                  await _showOpenSettingsDialog(context);
                }
              }
            },
            child: const Text('Grant Permission'),
          ),
        ],
      ),
    );
  }

  /// Show dialog to open app settings
  static Future<void> _showOpenSettingsDialog(BuildContext context) async {
    if (!context.mounted) return;

    await showDialog(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Permission Required'),
        content: const Text(
          'Please enable the required permissions in app settings to use background transaction monitoring.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(context).pop(),
            child: const Text('Cancel'),
          ),
          ElevatedButton(
            onPressed: () {
              Navigator.of(context).pop();
              openAppSettings();
            },
            child: const Text('Open Settings'),
          ),
        ],
      ),
    );
  }

  /// Get permission status summary
  static Future<Map<String, bool>> getPermissionStatus() async {
    return {
      'sms': await checkSmsPermissions(),
      'notification': await checkNotificationPermissions(),
      'notificationListener': await isNotificationListenerEnabled(),
    };
  }
}
