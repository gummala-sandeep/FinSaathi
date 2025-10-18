import 'package:flutter/foundation.dart';
import 'package:firebase_auth/firebase_auth.dart';
import '../services/auth_service.dart';

/// Authentication Provider that manages authentication state for the UI.
/// 
/// This ChangeNotifier exposes authentication methods and states,
/// allowing the UI to react to authentication changes and display
/// loading indicators and error messages.
class AuthProvider with ChangeNotifier {
  final AuthService _authService;

  bool _isLoading = false;
  String? _errorMessage;

  AuthProvider(this._authService);

  // ============ Getters ============

  /// Whether an authentication operation is in progress
  bool get isLoading => _isLoading;

  /// Current error message, if any
  String? get errorMessage => _errorMessage;

  /// Current authenticated user
  User? get currentUser => _authService.currentUser;

  /// Stream of authentication state changes
  Stream<User?> get authStateChanges => _authService.authStateChanges;

  // ============ Public Methods ============

  /// Sign in with email and password
  /// 
  /// Returns true if sign in was successful, false otherwise.
  /// Sets errorMessage if an error occurs.
  Future<bool> signIn(String email, String password) async {
    return _handleAuthOperation(
      () => _authService.signInWithEmail(email, password),
    );
  }

  /// Sign up with email and password
  /// 
  /// Returns true if sign up was successful, false otherwise.
  /// Sets errorMessage if an error occurs.
  Future<bool> signUp(String email, String password, {String? displayName}) async {
    return _handleAuthOperation(
      () => _authService.signUpWithEmail(email, password, displayName: displayName),
    );
  }

  /// Sign out the current user
  Future<void> signOut() async {
    _isLoading = true;
    _errorMessage = null;
    notifyListeners();

    try {
      await _authService.signOut();
    } catch (e) {
      _errorMessage = e.toString();
    } finally {
      _isLoading = false;
      notifyListeners();
    }
  }

  /// Refresh the authentication token
  Future<void> refreshToken() async {
    try {
      await _authService.refreshToken();
    } catch (e) {
      _errorMessage = e.toString();
      notifyListeners();
    }
  }

  /// Check if user is authenticated with valid session
  Future<bool> isAuthenticated() async {
    return await _authService.isAuthenticated();
  }

  /// Clear the current error message
  void clearError() {
    _errorMessage = null;
    notifyListeners();
  }

  // ============ Private Methods ============

  /// Generic handler for authentication operations
  /// 
  /// This method handles the common pattern of:
  /// 1. Setting loading state
  /// 2. Clearing previous errors
  /// 3. Performing the operation
  /// 4. Handling errors
  /// 5. Clearing loading state
  Future<bool> _handleAuthOperation(
    Future<UserCredential> Function() operation,
  ) async {
    _isLoading = true;
    _errorMessage = null;
    notifyListeners();

    try {
      final userCredential = await operation();
      return userCredential.user != null;
    } catch (e) {
      // Extract message from exception
      if (e is Exception) {
        _errorMessage = e.toString().replaceFirst('Exception: ', '');
      } else {
        _errorMessage = e.toString();
      }
      return false;
    } finally {
      _isLoading = false;
      notifyListeners();
    }
  }
}
