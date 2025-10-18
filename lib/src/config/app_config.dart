import 'package:flutter_dotenv/flutter_dotenv.dart';

/// Application configuration file containing all API endpoints and app-wide constants.
/// 
/// This centralized configuration loads settings from .env file for security.
/// All sensitive endpoints and configuration are stored in environment variables.
class AppConfig {
  // Private constructor to prevent instantiation
  AppConfig._();

  /// Base URL for the backend API
  /// Loaded from .env file - use 10.0.2.2 for Android emulator to access localhost
  static String get baseUrl => dotenv.get('BASE_URL', fallback: 'http://10.0.2.2:3000/api');

  // ============ Authentication Endpoints ============
  
  /// Endpoint to verify Firebase token and get custom session token
  static String get verifyToken => dotenv.get('VERIFY_TOKEN_ENDPOINT', fallback: '/auth/verify-token');
  
  /// Endpoint to refresh session token
  static String get refreshToken => dotenv.get('REFRESH_TOKEN_ENDPOINT', fallback: '/auth/refresh-token');
  
  /// Endpoint to sign out
  static String get signOut => dotenv.get('SIGN_OUT_ENDPOINT', fallback: '/auth/signout');

  // ============ Transaction Endpoints ============
  
  /// Endpoint to get all transactions or create a new transaction
  static String get transactions => dotenv.get('TRANSACTIONS_ENDPOINT', fallback: '/transactions');
  
  /// Endpoint to get, update, or delete a specific transaction
  /// Usage: '$transactionById/123'
  static String get transactionById => dotenv.get('TRANSACTIONS_ENDPOINT', fallback: '/transactions');

  // ============ Analytics Endpoints ============
  
  /// Endpoint to get dashboard summary data
  static String get dashboardSummary => dotenv.get('DASHBOARD_SUMMARY_ENDPOINT', fallback: '/analytics/summary');
  
  /// Endpoint to get spending by category
  static String get spendingByCategory => dotenv.get('SPENDING_BY_CATEGORY_ENDPOINT', fallback: '/analytics/spending-by-category');
  
  /// Endpoint to get spending over time
  static String get spendingOverTime => dotenv.get('SPENDING_OVER_TIME_ENDPOINT', fallback: '/analytics/spending-over-time');
  
  /// Endpoint to get monthly trends
  static String get monthlyTrends => dotenv.get('MONTHLY_TRENDS_ENDPOINT', fallback: '/analytics/monthly-trends');

  // ============ App Settings ============
  
  /// API request timeout duration
  static Duration get requestTimeout => Duration(
    seconds: int.parse(dotenv.get('REQUEST_TIMEOUT_SECONDS', fallback: '30'))
  );
  
  /// Storage key for session token
  static String get sessionTokenKey => dotenv.get('SESSION_TOKEN_KEY', fallback: 'session_token');
  
  /// Storage key for user preferences
  static String get userPreferencesKey => dotenv.get('USER_PREFERENCES_KEY', fallback: 'user_preferences');
  
  /// Default currency symbol
  static String get currencySymbol => dotenv.get('CURRENCY_SYMBOL', fallback: '₹');
  
  /// Date format for display
  static String get dateFormat => dotenv.get('DATE_FORMAT', fallback: 'dd MMM yyyy');
  
  /// Date time format for API
  static String get apiDateTimeFormat => dotenv.get('API_DATE_TIME_FORMAT', fallback: 'yyyy-MM-ddTHH:mm:ss.SSSZ');
}
