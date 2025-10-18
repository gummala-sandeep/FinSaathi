import 'package:cloud_firestore/cloud_firestore.dart';
import '../models/transaction_model.dart' as app_models;

/// Firestore Service for managing user data and transactions in Firestore.
/// 
/// This service handles all Firestore database operations including:
/// - User profile creation and updates
/// - Transaction CRUD operations organized by category
/// - User-specific data management
class FirestoreService {
  final FirebaseFirestore _firestore;

  FirestoreService({FirebaseFirestore? firestore})
      : _firestore = firestore ?? FirebaseFirestore.instance;

  // ============ Collection References ============

  /// Get reference to users collection
  CollectionReference get _usersCollection => _firestore.collection('users');

  /// Get reference to a specific user's document
  DocumentReference _userDoc(String userId) => _usersCollection.doc(userId);

  /// Get reference to a user's transactions collection
  CollectionReference _userTransactionsCollection(String userId) =>
      _userDoc(userId).collection('transactions');

  /// Get reference to transactions by category subcollection
  CollectionReference _categoryTransactionsCollection(
    String userId,
    String category,
  ) =>
      _userDoc(userId).collection('transactions_by_category').doc(category).collection('transactions');

  // ============ User Methods ============

  /// Create a new user document in Firestore
  Future<void> createUser({
    required String userId,
    required String email,
    required String displayName,
  }) async {
    try {
      await _userDoc(userId).set({
        'userId': userId,
        'email': email,
        'displayName': displayName,
        'createdAt': FieldValue.serverTimestamp(),
        'updatedAt': FieldValue.serverTimestamp(),
      });
    } catch (e) {
      throw Exception('Failed to create user: ${e.toString()}');
    }
  }

  /// Get user data from Firestore
  Future<Map<String, dynamic>?> getUser(String userId) async {
    try {
      final doc = await _userDoc(userId).get();
      if (doc.exists) {
        return doc.data() as Map<String, dynamic>?;
      }
      return null;
    } catch (e) {
      throw Exception('Failed to get user: ${e.toString()}');
    }
  }

  /// Update user profile
  Future<void> updateUser(String userId, Map<String, dynamic> data) async {
    try {
      await _userDoc(userId).update({
        ...data,
        'updatedAt': FieldValue.serverTimestamp(),
      });
    } catch (e) {
      throw Exception('Failed to update user: ${e.toString()}');
    }
  }

  // ============ Transaction Methods ============

  /// Add a new transaction to Firestore
  /// 
  /// This method stores the transaction in two places:
  /// 1. In the main transactions collection
  /// 2. In a category-specific subcollection for easier querying
  Future<String> addTransaction({
    required String userId,
    required app_models.Transaction transaction,
  }) async {
    try {
      // Add to main transactions collection
      final docRef = await _userTransactionsCollection(userId).add({
        'amount': transaction.amount,
        'category': transaction.category,
        'description': transaction.description,
        'merchant': transaction.merchant,
        'date': Timestamp.fromDate(transaction.date),
        'createdAt': FieldValue.serverTimestamp(),
      });

      // Also add to category-specific subcollection
      await _categoryTransactionsCollection(userId, transaction.category).doc(docRef.id).set({
        'amount': transaction.amount,
        'category': transaction.category,
        'description': transaction.description,
        'merchant': transaction.merchant,
        'date': Timestamp.fromDate(transaction.date),
        'createdAt': FieldValue.serverTimestamp(),
      });

      return docRef.id;
    } catch (e) {
      throw Exception('Failed to add transaction: ${e.toString()}');
    }
  }

  /// Get all transactions for a user
  Future<List<Map<String, dynamic>>> getTransactions(String userId) async {
    try {
      final snapshot = await _userTransactionsCollection(userId)
          .orderBy('date', descending: true)
          .get();

      return snapshot.docs
          .map((doc) => {
                'id': doc.id,
                ...doc.data() as Map<String, dynamic>,
              })
          .toList();
    } catch (e) {
      throw Exception('Failed to get transactions: ${e.toString()}');
    }
  }

  /// Get transactions by category
  Future<List<Map<String, dynamic>>> getTransactionsByCategory(
    String userId,
    String category,
  ) async {
    try {
      final snapshot = await _categoryTransactionsCollection(userId, category)
          .orderBy('date', descending: true)
          .get();

      return snapshot.docs
          .map((doc) => {
                'id': doc.id,
                ...doc.data() as Map<String, dynamic>,
              })
          .toList();
    } catch (e) {
      throw Exception('Failed to get transactions by category: ${e.toString()}');
    }
  }

  /// Update a transaction
  Future<void> updateTransaction({
    required String userId,
    required String transactionId,
    required String oldCategory,
    required app_models.Transaction transaction,
  }) async {
    try {
      final data = {
        'amount': transaction.amount,
        'category': transaction.category,
        'description': transaction.description,
        'merchant': transaction.merchant,
        'date': Timestamp.fromDate(transaction.date),
        'updatedAt': FieldValue.serverTimestamp(),
      };

      // Update in main transactions collection
      await _userTransactionsCollection(userId).doc(transactionId).update(data);

      // If category changed, move to new category subcollection
      if (oldCategory != transaction.category) {
        // Delete from old category
        await _categoryTransactionsCollection(userId, oldCategory)
            .doc(transactionId)
            .delete();

        // Add to new category
        await _categoryTransactionsCollection(userId, transaction.category)
            .doc(transactionId)
            .set(data);
      } else {
        // Just update in same category
        await _categoryTransactionsCollection(userId, transaction.category)
            .doc(transactionId)
            .update(data);
      }
    } catch (e) {
      throw Exception('Failed to update transaction: ${e.toString()}');
    }
  }

  /// Delete a transaction
  Future<void> deleteTransaction({
    required String userId,
    required String transactionId,
    required String category,
  }) async {
    try {
      // Delete from main transactions collection
      await _userTransactionsCollection(userId).doc(transactionId).delete();

      // Delete from category subcollection
      await _categoryTransactionsCollection(userId, category)
          .doc(transactionId)
          .delete();
    } catch (e) {
      throw Exception('Failed to delete transaction: ${e.toString()}');
    }
  }

  /// Get transaction statistics by category
  Future<Map<String, double>> getSpendingByCategory(String userId) async {
    try {
      final snapshot = await _userTransactionsCollection(userId).get();

      final Map<String, double> categoryTotals = {};

      for (var doc in snapshot.docs) {
        final data = doc.data() as Map<String, dynamic>;
        final category = data['category'] as String;
        final amount = (data['amount'] as num).toDouble();

        categoryTotals[category] = (categoryTotals[category] ?? 0) + amount;
      }

      return categoryTotals;
    } catch (e) {
      throw Exception('Failed to get spending by category: ${e.toString()}');
    }
  }

  /// Get all available categories for a user
  Future<List<String>> getCategories(String userId) async {
    try {
      final snapshot = await _userDoc(userId)
          .collection('transactions_by_category')
          .get();

      return snapshot.docs.map((doc) => doc.id).toList();
    } catch (e) {
      throw Exception('Failed to get categories: ${e.toString()}');
    }
  }
}
