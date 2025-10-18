import 'package:flutter/foundation.dart';
import '../models/transaction_model.dart';
import '../services/transaction_service.dart';

/// Provider for managing transaction state in the application.
/// 
/// This ChangeNotifier manages a list of transactions and implements
/// optimistic UI updates for a smooth user experience. Local state
/// is updated immediately while API calls are made in the background.
class TransactionProvider with ChangeNotifier {
  final TransactionService _transactionService;

  List<Transaction> _transactions = [];
  bool _isLoading = false;
  String? _errorMessage;

  TransactionProvider(this._transactionService);

  // ============ Getters ============

  /// List of all transactions
  List<Transaction> get transactions => List.unmodifiable(_transactions);

  /// Whether a fetch operation is in progress
  bool get isLoading => _isLoading;

  /// Current error message, if any
  String? get errorMessage => _errorMessage;

  /// Whether there are any transactions
  bool get hasTransactions => _transactions.isNotEmpty;

  /// Total number of transactions
  int get transactionCount => _transactions.length;

  /// Get total spending (sum of all transaction amounts)
  double get totalSpending {
    return _transactions.fold(0.0, (sum, transaction) => sum + transaction.amount);
  }

  // ============ Public Methods ============

  /// Fetch all transactions from the backend
  Future<void> fetchTransactions({
    DateTime? startDate,
    DateTime? endDate,
    String? category,
    bool showLoading = true,
  }) async {
    if (showLoading) {
      _isLoading = true;
      _errorMessage = null;
      notifyListeners();
    }

    try {
      _transactions = await _transactionService.fetchTransactions(
        startDate: startDate,
        endDate: endDate,
        category: category,
      );
      
      // Sort transactions by date (newest first)
      _transactions.sort((a, b) => b.date.compareTo(a.date));
      
      _errorMessage = null;
    } catch (e) {
      _errorMessage = e.toString().replaceFirst('Exception: ', '');
      _transactions = [];
    } finally {
      _isLoading = false;
      notifyListeners();
    }
  }

  /// Add a new transaction with optimistic UI update
  Future<bool> addTransaction(Transaction transaction) async {
    // Optimistic update: Add to list immediately
    _transactions.insert(0, transaction);
    _errorMessage = null;
    notifyListeners();

    try {
      // Call backend API
      final createdTransaction = await _transactionService.addTransaction(transaction);
      
      // Replace temporary transaction with the one from backend (which has proper ID)
      final index = _transactions.indexWhere((t) => t.id == transaction.id);
      if (index != -1) {
        _transactions[index] = createdTransaction;
      } else {
        _transactions.insert(0, createdTransaction);
      }
      
      // Resort transactions
      _transactions.sort((a, b) => b.date.compareTo(a.date));
      
      notifyListeners();
      return true;
    } catch (e) {
      // Rollback optimistic update
      _transactions.removeWhere((t) => t.id == transaction.id);
      _errorMessage = e.toString().replaceFirst('Exception: ', '');
      notifyListeners();
      return false;
    }
  }

  /// Update an existing transaction with optimistic UI update
  Future<bool> updateTransaction(Transaction transaction) async {
    // Store old transaction for rollback
    final oldIndex = _transactions.indexWhere((t) => t.id == transaction.id);
    if (oldIndex == -1) {
      _errorMessage = 'Transaction not found';
      notifyListeners();
      return false;
    }
    
    final oldTransaction = _transactions[oldIndex];

    // Optimistic update: Update in list immediately
    _transactions[oldIndex] = transaction;
    _errorMessage = null;
    notifyListeners();

    try {
      // Call backend API
      final updatedTransaction = await _transactionService.updateTransaction(transaction);
      
      // Update with response from backend
      final currentIndex = _transactions.indexWhere((t) => t.id == transaction.id);
      if (currentIndex != -1) {
        _transactions[currentIndex] = updatedTransaction;
      }
      
      // Resort transactions
      _transactions.sort((a, b) => b.date.compareTo(a.date));
      
      notifyListeners();
      return true;
    } catch (e) {
      // Rollback optimistic update
      final currentIndex = _transactions.indexWhere((t) => t.id == transaction.id);
      if (currentIndex != -1) {
        _transactions[currentIndex] = oldTransaction;
      }
      _errorMessage = e.toString().replaceFirst('Exception: ', '');
      notifyListeners();
      return false;
    }
  }

  /// Delete a transaction with optimistic UI update
  Future<bool> deleteTransaction(String transactionId) async {
    // Store old transaction for rollback
    final oldIndex = _transactions.indexWhere((t) => t.id == transactionId);
    if (oldIndex == -1) {
      _errorMessage = 'Transaction not found';
      notifyListeners();
      return false;
    }
    
    final oldTransaction = _transactions[oldIndex];

    // Optimistic update: Remove from list immediately
    _transactions.removeAt(oldIndex);
    _errorMessage = null;
    notifyListeners();

    try {
      // Call backend API
      await _transactionService.deleteTransaction(transactionId);
      return true;
    } catch (e) {
      // Rollback optimistic update
      _transactions.insert(oldIndex, oldTransaction);
      _errorMessage = e.toString().replaceFirst('Exception: ', '');
      notifyListeners();
      return false;
    }
  }

  /// Refresh transactions (pull-to-refresh)
  Future<void> refreshTransactions() async {
    await fetchTransactions(showLoading: false);
  }

  /// Clear error message
  void clearError() {
    _errorMessage = null;
    notifyListeners();
  }

  /// Clear all transactions (for logout, etc.)
  void clear() {
    _transactions = [];
    _isLoading = false;
    _errorMessage = null;
    notifyListeners();
  }

  // ============ Filtering & Sorting Methods ============

  /// Get transactions filtered by category
  List<Transaction> getTransactionsByCategory(String category) {
    return _transactions
        .where((t) => t.category.toLowerCase() == category.toLowerCase())
        .toList();
  }

  /// Get transactions filtered by date range
  List<Transaction> getTransactionsByDateRange(DateTime start, DateTime end) {
    return _transactions
        .where((t) => t.date.isAfter(start) && t.date.isBefore(end))
        .toList();
  }

  /// Get transactions for a specific month
  List<Transaction> getTransactionsForMonth(int year, int month) {
    return _transactions
        .where((t) => t.date.year == year && t.date.month == month)
        .toList();
  }

  /// Get spending by category
  Map<String, double> getSpendingByCategory() {
    final categorySpending = <String, double>{};
    
    for (final transaction in _transactions) {
      categorySpending[transaction.category] =
          (categorySpending[transaction.category] ?? 0) + transaction.amount;
    }
    
    return categorySpending;
  }
}
