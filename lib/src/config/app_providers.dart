import 'package:provider/provider.dart';
import 'package:provider/single_child_widget.dart';
import '../services/auth_service.dart';
import '../services/transaction_service.dart';
import '../services/analytics_service.dart';
import '../providers/auth_provider.dart';
import '../providers/transaction_provider.dart';
import '../providers/dashboard_provider.dart';
import '../providers/theme_provider.dart';
import '../core/api/api_client.dart';

/// Centralized provider configuration for the entire application.
/// 
/// This class maintains a clean, organized list of all providers
/// used throughout the app, making it easy to manage dependencies
/// and maintain the provider hierarchy.
class AppProviders {
  // Private constructor to prevent instantiation
  AppProviders._();


  static final List<SingleChildWidget> providers = [
    // ============ SERVICES ============
    // These providers make service instances available to the rest of the app.
    // They are not ChangeNotifiers and don't trigger UI rebuilds.
    
    /// API Client - Singleton instance for all HTTP requests
    Provider<ApiClient>(
      create: (_) => ApiClient(),
    ),

    /// Authentication Service - Handles Firebase auth and backend session
    Provider<AuthService>(
      create: (context) => AuthService(
        apiClient: context.read<ApiClient>(),
      ),
    ),

    /// Transaction Service - Handles transaction CRUD operations
    Provider<TransactionService>(
      create: (context) => TransactionService(
        apiClient: context.read<ApiClient>(),
      ),
    ),

    /// Analytics Service - Handles dashboard analytics data
    Provider<AnalyticsService>(
      create: (context) => AnalyticsService(
        apiClient: context.read<ApiClient>(),
      ),
    ),

    
    ChangeNotifierProvider<AuthProvider>(
      create: (context) => AuthProvider(
        context.read<AuthService>(),
      ),
    ),

    /// Transaction Provider - Manages transaction list state
    ChangeNotifierProvider<TransactionProvider>(
      create: (context) => TransactionProvider(
        context.read<TransactionService>(),
      ),
    ),

    /// Dashboard Provider - Manages dashboard analytics state
    ChangeNotifierProxyProvider<TransactionProvider, DashboardProvider>(
      create: (context) => DashboardProvider(
        context.read<AnalyticsService>(),
        context.read<TransactionProvider>(),
      ),
      update: (context, transactionProvider, previous) =>
          previous ?? DashboardProvider(
            context.read<AnalyticsService>(),
            transactionProvider,
          ),
    ),

    /// Theme Provider - Manages app theme state
    ChangeNotifierProvider<ThemeProvider>(
      create: (_) => ThemeProvider(),
    ),
  ];
}
