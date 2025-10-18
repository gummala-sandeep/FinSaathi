import 'package:flutter/material.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:provider/provider.dart';
import 'package:flutter_dotenv/flutter_dotenv.dart';
import 'firebase_options.dart';
import 'src/config/app_providers.dart';
import 'src/config/theme.dart';
import 'src/providers/theme_provider.dart';
import 'src/services/background_service.dart';
import 'src/services/native_event_bridge.dart';
import 'src/services/permission_service.dart';
import 'src/services/notification_message_service.dart';
import 'src/ui/screens/auth/login_signup_screen.dart';
import 'src/ui/screens/main_screen.dart';

/// Main entry point of the FinSaathi application.
void main() async {
  WidgetsFlutterBinding.ensureInitialized();
  
  // Load environment variables from .env file
  await dotenv.load(fileName: ".env");
  
  // Initialize Firebase
  await Firebase.initializeApp(
    options: DefaultFirebaseOptions.currentPlatform,
  );

  // Initialize background service for transaction monitoring
  // Note: Permissions must be granted before service will work
  try {
    await BackgroundTransactionService.initialize();
    print('Background transaction service initialized');
    
    // Start listening to native events and bridge them to background service
    await NativeEventBridge.startListening();
    print('Native event bridge started');
    
    // Initialize notification message service for categorization API
    final notificationMessageService = NotificationMessageService();
    notificationMessageService.startListening();
    print('Notification message service started');
    
    // Check NotificationListener status
    final isEnabled = await PermissionService.isNotificationListenerEnabled();
    print('⚠️ NotificationListener status: ${isEnabled ? "ENABLED ✅" : "DISABLED ❌"}');
    if (!isEnabled) {
      print('⚠️ IMPORTANT: Please enable NotificationListener in app settings!');
      print('⚠️ Go to Settings > Apps > Background Automation > Grant Permissions');
    }
  } catch (e) {
    print('Failed to initialize background service: $e');
  }
  
  runApp(const MyApp());
}

class MyApp extends StatelessWidget {
  const MyApp({Key? key}) : super(key: key);

  @override
  Widget build(BuildContext context) {
    return MultiProvider(
      providers: AppProviders.providers,
      child: Consumer<ThemeProvider>(
        builder: (context, themeProvider, child) {
          return MaterialApp(
            title: 'FinSaathi',
            debugShowCheckedModeBanner: false,
            theme: AppTheme.lightTheme,
            darkTheme: AppTheme.darkTheme,
            themeMode: themeProvider.themeMode,
            home:  AuthWrapper(),
          );
        },
      ),
    );
  }
}

class AuthWrapper extends StatefulWidget {
  const AuthWrapper({Key? key}) : super(key: key);

  @override
  State<AuthWrapper> createState() => _AuthWrapperState();
}

class _AuthWrapperState extends State<AuthWrapper> with WidgetsBindingObserver {
  bool _hasCheckedPermission = false;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    // Check permission when app comes to foreground
    if (state == AppLifecycleState.resumed) {
      _checkAndShowPermissionDialog();
    }
  }

  Future<void> _checkAndShowPermissionDialog() async {
    // Check SMS permissions first
    final hasSmsPermission = await PermissionService.checkSmsPermissions();
    
    if (!hasSmsPermission && mounted) {
      // Request SMS permission
      final granted = await PermissionService.requestSmsPermissions(context);
      if (!granted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('⚠️ SMS permission denied. SMS detection will not work.'),
            backgroundColor: Colors.orange,
            duration: Duration(seconds: 3),
          ),
        );
      }
    }
    
    // Then check NotificationListener
    final isEnabled = await PermissionService.isNotificationListenerEnabled();
    
    if (!isEnabled && mounted) {
      // Show dialog to enable NotificationListener
      await _showEnableNotificationListenerDialog();
    } else if (isEnabled && mounted) {
      // Show success message when enabled
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Row(
            children: [
              Icon(Icons.check_circle, color: Colors.white),
              SizedBox(width: 8),
              Text('All permissions granted! Ready to monitor ✅'),
            ],
          ),
          backgroundColor: Colors.green,
          duration: Duration(seconds: 2),
        ),
      );
    }
  }

  Future<void> _showEnableNotificationListenerDialog() async {
    if (!mounted) return;

    await showDialog(
      context: context,
      barrierDismissible: false,
      builder: (context) => AlertDialog(
        title: const Row(
          children: [
            Icon(Icons.notifications_active, color: Colors.orange),
            SizedBox(width: 8),
            Expanded(
              child: Text('Enable Notification Access'),
            ),
          ],
        ),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: const [
            Text(
              'FinSaathi needs notification access to automatically detect UPI transactions.',
              style: TextStyle(fontWeight: FontWeight.bold),
            ),
            SizedBox(height: 16),
            Text('Steps to enable:'),
            SizedBox(height: 8),
            Text('1. Find "FinSaathi" or "finsaathi" in the list'),
            Text('2. Toggle it ON'),
            Text('3. Return to the app'),
            SizedBox(height: 16),
            Text(
              '⚠️ Without this permission, automatic transaction detection will NOT work.',
              style: TextStyle(color: Colors.red, fontSize: 12),
            ),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () {
              Navigator.of(context).pop();
              setState(() => _hasCheckedPermission = true);
            },
            child: const Text('Later'),
          ),
          ElevatedButton.icon(
            onPressed: () async {
              Navigator.of(context).pop();
              await PermissionService.openNotificationListenerSettings();
              setState(() => _hasCheckedPermission = true);
            },
            icon: const Icon(Icons.settings),
            label: const Text('Open Settings'),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return StreamBuilder<User?>(
      stream: FirebaseAuth.instance.authStateChanges(),
      builder: (context, snapshot) {
        if (snapshot.connectionState == ConnectionState.waiting) {
          return const Scaffold(
            body: Center(child: CircularProgressIndicator()),
          );
        }
        
        // Check permission after user is logged in
        if (snapshot.hasData && snapshot.data != null) {
          if (!_hasCheckedPermission) {
            WidgetsBinding.instance.addPostFrameCallback((_) {
              _checkAndShowPermissionDialog();
              setState(() => _hasCheckedPermission = true);
            });
          }
          return const MainScreen();
        }
        
        return const LoginSignupScreen();
      },
    );
  }
}