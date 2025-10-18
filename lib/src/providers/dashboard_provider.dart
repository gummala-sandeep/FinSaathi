import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import '../services/analytics_service.dart';
import '../models/transaction_model.dart';
import 'transaction_provider.dart';

/// Model for category spending data
class CategorySpending {
  final String category;
  final double amount;
  final IconData icon;
  final Color color;

  CategorySpending({
    required this.category,
    required this.amount,
    required this.icon,
    required this.color,
  });
}

/// Model for spending over time data point
class SpendingDataPoint {
  final String label;
  final double amount;
  final DateTime date;

  SpendingDataPoint({
    required this.label,
    required this.amount,
    required this.date,
  });
}

/// Provider for managing dashboard state and analytics data.
/// 
/// Calculates analytics from real transaction data and provides
/// it to the UI for display in charts and summary cards.
class DashboardProvider with ChangeNotifier {
  // ignore: unused_field
  final AnalyticsService _analyticsService;
  final TransactionProvider _transactionProvider;

  bool _isLoading = false;
  String? _errorMessage;

  // Dashboard data
  double _totalSpentThisMonth = 0.0;
  int _transactionCount = 0;
  List<CategorySpending> _topSpendingCategories = [];
  List<SpendingDataPoint> _spendingOverTime = [];
  Map<String, dynamic> _monthlyTrends = {};

  DashboardProvider(this._analyticsService, this._transactionProvider) {
    // Initialize with dummy data so there's always something to show
    _initializeWithDummyData();
    // Listen to transaction changes to update dashboard
    _transactionProvider.addListener(_onTransactionsChanged);
  }

  @override
  void dispose() {
    _transactionProvider.removeListener(_onTransactionsChanged);
    super.dispose();
  }

  /// Called when transactions change
  void _onTransactionsChanged() {
    // Recalculate dashboard data when transactions update
    _calculateDashboardFromTransactions();
  }

  // ============ Getters ============

  bool get isLoading => _isLoading;
  String? get errorMessage => _errorMessage;
  double get totalSpentThisMonth => _totalSpentThisMonth;
  int get transactionCount => _transactionCount;
  List<CategorySpending> get topSpendingCategories => 
      List.unmodifiable(_topSpendingCategories);
  List<SpendingDataPoint> get spendingOverTime => 
      List.unmodifiable(_spendingOverTime);
  Map<String, dynamic> get monthlyTrends => Map.unmodifiable(_monthlyTrends);

  // ============ Public Methods ============

  /// Fetch all dashboard data
  Future<void> fetchDashboardData() async {
    _isLoading = true;
    _errorMessage = null;
    notifyListeners();

    try {
      // Fetch transactions if not already loaded
      if (_transactionProvider.transactions.isEmpty) {
        await _transactionProvider.fetchTransactions(showLoading: false);
      }
      
      // Calculate dashboard data from transactions
      _calculateDashboardFromTransactions();
      
      _errorMessage = null;
    } catch (e) {
      _errorMessage = 'Failed to load dashboard: $e';
      debugPrint('❌ Dashboard fetch error: $e');
      
      // Keep existing data on error, don't replace it
      // This way users always see something even if calculation fails
      if (_topSpendingCategories.isEmpty) {
        _initializeWithDummyData();
      }
    } finally {
      _isLoading = false;
      notifyListeners();
    }
  }

  /// Refresh dashboard data (for pull-to-refresh)
  Future<void> refreshDashboardData() async {
    await fetchDashboardData();
  }

  /// Clear error message
  void clearError() {
    _errorMessage = null;
    notifyListeners();
  }

  /// Clear all data (for logout, etc.) and reinitialize with dummy data
  void clear() {
    _isLoading = false;
    _errorMessage = null;
    // Reinitialize with dummy data so dashboard always shows something
    _initializeWithDummyData();
    notifyListeners();
  }

  // ============ Private Helper Methods ============

  /// Calculate dashboard data from transactions
  void _calculateDashboardFromTransactions() {
    final allTransactions = _transactionProvider.transactions;
    
    // Filter transactions for current month
    final now = DateTime.now();
    final startOfMonth = DateTime(now.year, now.month, 1);
    final endOfMonth = DateTime(now.year, now.month + 1, 0, 23, 59, 59);
    
    final thisMonthTransactions = allTransactions.where((transaction) {
      return transaction.date.isAfter(startOfMonth.subtract(const Duration(seconds: 1))) &&
             transaction.date.isBefore(endOfMonth.add(const Duration(seconds: 1)));
    }).toList();
    
    // Calculate total spending and transaction count
    _totalSpentThisMonth = thisMonthTransactions.fold(
      0.0,
      (sum, transaction) => sum + transaction.amount,
    );
    _transactionCount = thisMonthTransactions.length;
    
    // Calculate spending by category
    _topSpendingCategories = _calculateCategorySpending(thisMonthTransactions);
    
    // Calculate spending over time (weekly)
    _spendingOverTime = _calculateSpendingOverTime(thisMonthTransactions);
    
    debugPrint('✅ Dashboard calculated: ₹${_totalSpentThisMonth.toStringAsFixed(2)}, ${_transactionCount} transactions');
  }

  /// Calculate spending grouped by category
  List<CategorySpending> _calculateCategorySpending(List<Transaction> transactions) {
    if (transactions.isEmpty) return [];
    
    // Group transactions by category
    final categoryTotals = <String, double>{};
    for (final transaction in transactions) {
      final category = transaction.category.isEmpty ? 'Other' : transaction.category;
      categoryTotals[category] = (categoryTotals[category] ?? 0.0) + transaction.amount;
    }
    
    // Convert to CategorySpending list
    final categories = categoryTotals.entries.map((entry) {
      return CategorySpending(
        category: entry.key,
        amount: entry.value,
        icon: _getCategoryIcon(entry.key),
        color: _getCategoryColor(entry.key),
      );
    }).toList();
    
    // Sort by amount (highest first) and take top 5
    categories.sort((a, b) => b.amount.compareTo(a.amount));
    return categories.take(5).toList();
  }

  /// Calculate spending over time (grouped by week)
  List<SpendingDataPoint> _calculateSpendingOverTime(List<Transaction> transactions) {
    if (transactions.isEmpty) return [];
    
    final now = DateTime.now();
    final startOfMonth = DateTime(now.year, now.month, 1);
    
    // Create weekly buckets
    final weeklyData = <int, double>{};
    for (final transaction in transactions) {
      final daysSinceStart = transaction.date.difference(startOfMonth).inDays;
      final weekNumber = (daysSinceStart / 7).floor();
      weeklyData[weekNumber] = (weeklyData[weekNumber] ?? 0.0) + transaction.amount;
    }
    
    // Convert to SpendingDataPoint list
    final dataPoints = weeklyData.entries.map((entry) {
      final weekStart = startOfMonth.add(Duration(days: entry.key * 7));
      return SpendingDataPoint(
        label: 'Week ${entry.key + 1}',
        amount: entry.value,
        date: weekStart,
      );
    }).toList();
    
    // Sort by date
    dataPoints.sort((a, b) => a.date.compareTo(b.date));
    return dataPoints;
  }

  /// Get icon for category
  IconData _getCategoryIcon(String category) {
    switch (category.toLowerCase()) {
      case 'food':
      case 'food & drinks':
        return Icons.restaurant_rounded;
      case 'groceries':
        return Icons.shopping_basket_rounded;
      case 'transport':
        return Icons.directions_car_rounded;
      case 'shopping':
        return Icons.shopping_bag_rounded;
      case 'entertainment':
        return Icons.movie_rounded;
      case 'bills':
      case 'utilities':
        return Icons.receipt_long_rounded;
      case 'health':
        return Icons.local_hospital_rounded;
      case 'education':
        return Icons.school_rounded;
      default:
        return Icons.attach_money_rounded;
    }
  }

  /// Get color for category
  Color _getCategoryColor(String category) {
    switch (category.toLowerCase()) {
      case 'food':
      case 'food & drinks':
        return const Color(0xFFFF6B35); // Vibrant Orange
      case 'groceries':
        return const Color(0xFF4CAF50); // Material Green
      case 'transport':
        return const Color(0xFF2196F3); // Material Blue
      case 'shopping':
        return const Color(0xFF9C27B0); // Deep Purple
      case 'entertainment':
        return const Color(0xFFE91E63); // Pink
      case 'bills':
      case 'utilities':
        return const Color(0xFFF44336); // Red
      case 'health':
      case 'healthcare':
        return const Color(0xFF00BCD4); // Cyan
      case 'education':
        return const Color(0xFF3F51B5); // Indigo
      case 'travel':
        return const Color(0xFF009688); // Teal
      case 'investment':
        return const Color(0xFFFFB300); // Amber
      case 'insurance':
        return const Color(0xFF8E24AA); // Purple
      case 'personal care':
        return const Color(0xFFEC407A); // Light Pink
      case 'gifts':
        return const Color(0xFFAB47BC); // Light Purple
      case 'subscriptions':
        return const Color(0xFF5E35B1); // Deep Purple
      case 'fuel':
        return const Color(0xFF6D4C41); // Brown
      case 'dining':
        return const Color(0xFFFF7043); // Deep Orange
      case 'coffee':
        return const Color(0xFF8D6E63); // Light Brown
      case 'rent':
        return const Color(0xFF546E7A); // Blue Grey
      case 'emi':
        return const Color(0xFF757575); // Grey
      case 'other':
        return const Color(0xFF9E9E9E); // Medium Grey
      default:
        return const Color(0xFFB0BEC5); // Light Grey
    }
  }

  /// Initialize or use dummy data for development/testing
  void _initializeWithDummyData() {
    _totalSpentThisMonth = 25480.50;
    _transactionCount = 42;
    _topSpendingCategories = [
      CategorySpending(
        category: 'Food & Drinks',
        amount: 8250.00,
        icon: Icons.restaurant_rounded,
        color: const Color(0xFFFF6B35), // Vibrant Orange
      ),
      CategorySpending(
        category: 'Shopping',
        amount: 6100.00,
        icon: Icons.shopping_bag_rounded,
        color: const Color(0xFF9C27B0), // Deep Purple
      ),
      CategorySpending(
        category: 'Transport',
        amount: 3450.00,
        icon: Icons.directions_car_rounded,
        color: const Color(0xFF2196F3), // Material Blue
      ),
      CategorySpending(
        category: 'Bills',
        amount: 5120.50,
        icon: Icons.receipt_long_rounded,
        color: const Color(0xFFF44336), // Red
      ),
      CategorySpending(
        category: 'Entertainment',
        amount: 2560.00,
        icon: Icons.movie_rounded,
        color: const Color(0xFFE91E63), // Pink
      ),
    ];
    
    _spendingOverTime = [
      SpendingDataPoint(
        label: 'Week 1',
        amount: 5200.0,
        date: DateTime.now().subtract(const Duration(days: 21)),
      ),
      SpendingDataPoint(
        label: 'Week 2',
        amount: 7800.0,
        date: DateTime.now().subtract(const Duration(days: 14)),
      ),
      SpendingDataPoint(
        label: 'Week 3',
        amount: 6500.0,
        date: DateTime.now().subtract(const Duration(days: 7)),
      ),
      SpendingDataPoint(
        label: 'Week 4',
        amount: 5980.50,
        date: DateTime.now(),
      ),
    ];
  }
}
