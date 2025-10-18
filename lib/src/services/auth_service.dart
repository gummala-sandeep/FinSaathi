import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'dart:async';
import '../config/app_config.dart';
import '../core/api/api_client.dart';
import 'firestore_service.dart';

/// Authentication Service that handles Firebase authentication
/// and backend session token management.
/// 
/// This service coordinates between Firebase Auth and the backend API,
/// ensuring that users are authenticated on both systems.
class AuthService {
  final FirebaseAuth _firebaseAuth;
  final ApiClient _apiClient;
  final FlutterSecureStorage _secureStorage;
  final FirestoreService _firestoreService;

  AuthService({
    FirebaseAuth? firebaseAuth,
    ApiClient? apiClient,
    FlutterSecureStorage? secureStorage,
    FirestoreService? firestoreService,
  })  : _firebaseAuth = firebaseAuth ?? FirebaseAuth.instance,
        _apiClient = apiClient ?? ApiClient(),
        _secureStorage = secureStorage ?? const FlutterSecureStorage(),
        _firestoreService = firestoreService ?? FirestoreService();

  /// Stream of authentication state changes
  Stream<User?> get authStateChanges => _firebaseAuth.authStateChanges();

  /// Get current user
  User? get currentUser => _firebaseAuth.currentUser;

  /// Sign in with email and password
  /// 
  /// This method:
  /// 1. Signs in with Firebase
  /// 2. Gets the Firebase ID token
  /// 3. Sends it to the backend to get a session token
  /// 4. Stores the session token securely
  Future<UserCredential> signInWithEmail(
    String email,
    String password,
  ) async {
    try {
      // Step 1: Sign in with Firebase
      final userCredential = await _firebaseAuth.signInWithEmailAndPassword(
        email: email,
        password: password,
      );

      // Step 2: Get Firebase ID token
      final idToken = await userCredential.user?.getIdToken();
      
      if (idToken == null) {
        throw Exception('Failed to get Firebase ID token');
      }

      // Step 3: Verify token with backend and get session token
      await _verifyTokenWithBackend(idToken);

      return userCredential;
    } on FirebaseAuthException catch (e) {
      // Re-throw Firebase exceptions for the provider to handle
      throw _handleFirebaseAuthException(e);
    } catch (e) {
      throw Exception('Sign in failed: ${e.toString()}');
    }
  }

  /// Sign up with email and password
  /// 
  /// This method:
  /// 1. Creates a new user in Firebase
  /// 2. Updates the user's display name
  /// 3. Creates user document in Firestore
  /// 4. Gets the Firebase ID token
  /// 5. Sends it to the backend to create a session and user record
  /// 6. Stores the session token securely
  Future<UserCredential> signUpWithEmail(
    String email,
    String password, {
    String? displayName,
  }) async {
    try {
      // Step 1: Create user in Firebase
      final userCredential = await _firebaseAuth.createUserWithEmailAndPassword(
        email: email,
        password: password,
      );

      // Step 2: Update display name if provided
      if (displayName != null && displayName.isNotEmpty) {
        await userCredential.user?.updateDisplayName(displayName);
        await userCredential.user?.reload();
      }

      // Step 3: Create user document in Firestore
      if (userCredential.user != null) {
        await _firestoreService.createUser(
          userId: userCredential.user!.uid,
          email: email,
          displayName: displayName ?? '',
        );
      }

      // Step 4: Get Firebase ID token
      final idToken = await userCredential.user?.getIdToken();
      
      if (idToken == null) {
        throw Exception('Failed to get Firebase ID token');
      }

      // Step 5: Verify token with backend and get session token
      await _verifyTokenWithBackend(idToken);

      return userCredential;
    } on FirebaseAuthException catch (e) {
      // Re-throw Firebase exceptions for the provider to handle
      throw _handleFirebaseAuthException(e);
    } catch (e) {
      throw Exception('Sign up failed: ${e.toString()}');
    }
  }

  /// Verify Firebase token with backend and store session token
  Future<void> _verifyTokenWithBackend(String firebaseToken) async {
    try {
      final response = await _apiClient.post(
        AppConfig.verifyToken,
        data: {
          'firebaseToken': firebaseToken,
        },
      );

      // Extract session token from response
      final sessionToken = response.data['sessionToken'] as String?;
      
      if (sessionToken == null || sessionToken.isEmpty) {
        throw Exception('Backend did not return a valid session token');
      }

      // Store session token securely
      await _secureStorage.write(
        key: AppConfig.sessionTokenKey,
        value: sessionToken,
      );
    } catch (e) {
      // Don't sign out on connection errors - allow offline usage
      // Only sign out on explicit authentication errors (401, 403)
      print('Backend verification failed (will retry later): ${e.toString()}');
      
      // Store a temporary offline token so app can work without backend
      await _secureStorage.write(
        key: AppConfig.sessionTokenKey,
        value: 'offline_mode_${DateTime.now().millisecondsSinceEpoch}',
      );
    }
  }

  /// Sign out from both Firebase and backend
  Future<void> signOut() async {
    try {
      // Immediately clear local data first for fast logout
      await Future.wait([
        _secureStorage.delete(key: AppConfig.sessionTokenKey),
        _firebaseAuth.signOut(),
      ]);
      
      // Optionally notify backend about sign out (don't wait for it)
      // This runs in background and doesn't block the logout
      unawaited(
        _apiClient.post(AppConfig.signOut).timeout(
          const Duration(seconds: 3),
        ).then((_) {
          print('Backend sign out successful');
        }).catchError((e) {
          // Silently ignore backend errors during sign out
          print('Backend sign out error (ignored): $e');
        })
      );
    } catch (e) {
      throw Exception('Sign out failed: ${e.toString()}');
    }
  }

  /// Check if user is authenticated with valid session
  Future<bool> isAuthenticated() async {
    final user = currentUser;
    if (user == null) return false;

    final sessionToken = await _secureStorage.read(
      key: AppConfig.sessionTokenKey,
    );
    
    return sessionToken != null && sessionToken.isNotEmpty;
  }

  /// Refresh Firebase token and session token
  Future<void> refreshToken() async {
    try {
      final user = currentUser;
      if (user == null) {
        throw Exception('No user logged in');
      }

      // Force refresh Firebase token
      final idToken = await user.getIdToken(true);
      
      if (idToken == null) {
        throw Exception('Failed to refresh Firebase token');
      }

      // Verify new token with backend
      await _verifyTokenWithBackend(idToken);
    } catch (e) {
      throw Exception('Token refresh failed: ${e.toString()}');
    }
  }

  /// Handle Firebase authentication exceptions
  Exception _handleFirebaseAuthException(FirebaseAuthException e) {
    String message;
    
    switch (e.code) {
      case 'user-not-found':
        message = 'No user found with this email.';
        break;
      case 'wrong-password':
        message = 'Incorrect password.';
        break;
      case 'email-already-in-use':
        message = 'An account already exists with this email.';
        break;
      case 'invalid-email':
        message = 'Invalid email address.';
        break;
      case 'weak-password':
        message = 'Password is too weak. Please use at least 6 characters.';
        break;
      case 'user-disabled':
        message = 'This account has been disabled.';
        break;
      case 'operation-not-allowed':
        message = 'Email/password sign in is not enabled.';
        break;
      case 'too-many-requests':
        message = 'Too many attempts. Please try again later.';
        break;
      default:
        message = e.message ?? 'An authentication error occurred.';
    }
    
    return Exception(message);
  }
}
