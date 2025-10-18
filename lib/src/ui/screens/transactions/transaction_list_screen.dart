import 'package:finsaathi/src/models/transaction_model.dart';
import 'package:finsaathi/src/providers/transaction_provider.dart';
import 'package:finsaathi/src/ui/screens/transactions/add_edit_transaction_screen_with_ocr.dart';
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:intl/intl.dart';

/// Sort options for transactions
enum SortOption {
  dateNewest,
  dateOldest,
  amountHighest,
  amountLowest,
  merchantAZ,
  merchantZA,
}

extension SortOptionExtension on SortOption {
  String get label {
    switch (this) {
      case SortOption.dateNewest:
        return 'Date: Newest First';
      case SortOption.dateOldest:
        return 'Date: Oldest First';
      case SortOption.amountHighest:
        return 'Amount: Highest First';
      case SortOption.amountLowest:
        return 'Amount: Lowest First';
      case SortOption.merchantAZ:
        return 'Merchant: A-Z';
      case SortOption.merchantZA:
        return 'Merchant: Z-A';
    }
  }

  IconData get icon {
    switch (this) {
      case SortOption.dateNewest:
      case SortOption.dateOldest:
        return Icons.calendar_today;
      case SortOption.amountHighest:
      case SortOption.amountLowest:
        return Icons.currency_rupee;
      case SortOption.merchantAZ:
      case SortOption.merchantZA:
        return Icons.sort_by_alpha;
    }
  }
}

/// Screen displaying a list of all transactions.
/// 
/// Features:
/// - Pull-to-refresh
/// - Swipe-to-delete with undo
/// - Floating action button to add new transaction
/// - Empty state when no transactions
class TransactionListScreen extends StatefulWidget {
  const TransactionListScreen({Key? key}) : super(key: key);

  @override
  State<TransactionListScreen> createState() => _TransactionListScreenState();
}

class _TransactionListScreenState extends State<TransactionListScreen> {
  // Filter and sort state
  String? _selectedCategory;
  DateTimeRange? _dateRange;
  double? _minAmount;
  double? _maxAmount;
  SortOption _sortOption = SortOption.dateNewest;

  @override
  void initState() {
    super.initState();
    // Fetch transactions when screen loads
    WidgetsBinding.instance.addPostFrameCallback((_) {
      context.read<TransactionProvider>().fetchTransactions();
    });
  }

  /// Get filtered and sorted transactions
  List<Transaction> _getFilteredTransactions(List<Transaction> transactions) {
    var filtered = transactions.where((transaction) {
      // Filter by category
      if (_selectedCategory != null && transaction.category != _selectedCategory) {
        return false;
      }

      // Filter by date range
      if (_dateRange != null) {
        if (transaction.date.isBefore(_dateRange!.start) ||
            transaction.date.isAfter(_dateRange!.end.add(const Duration(days: 1)))) {
          return false;
        }
      }

      // Filter by amount range
      if (_minAmount != null && transaction.amount < _minAmount!) {
        return false;
      }
      if (_maxAmount != null && transaction.amount > _maxAmount!) {
        return false;
      }

      return true;
    }).toList();

    // Sort transactions
    filtered.sort((a, b) {
      switch (_sortOption) {
        case SortOption.dateNewest:
          return b.date.compareTo(a.date);
        case SortOption.dateOldest:
          return a.date.compareTo(b.date);
        case SortOption.amountHighest:
          return b.amount.compareTo(a.amount);
        case SortOption.amountLowest:
          return a.amount.compareTo(b.amount);
        case SortOption.merchantAZ:
          return a.merchant.toLowerCase().compareTo(b.merchant.toLowerCase());
        case SortOption.merchantZA:
          return b.merchant.toLowerCase().compareTo(a.merchant.toLowerCase());
      }
    });

    return filtered;
  }

  /// Check if any filters are active
  bool get _hasActiveFilters =>
      _selectedCategory != null ||
      _dateRange != null ||
      _minAmount != null ||
      _maxAmount != null ||
      _sortOption != SortOption.dateNewest;

  /// Clear all filters
  void _clearFilters() {
    setState(() {
      _selectedCategory = null;
      _dateRange = null;
      _minAmount = null;
      _maxAmount = null;
      _sortOption = SortOption.dateNewest;
    });
  }

  /// Show filter bottom sheet
  void _showFilterSheet() {
    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      ),
      builder: (context) => _FilterBottomSheet(
        selectedCategory: _selectedCategory,
        dateRange: _dateRange,
        minAmount: _minAmount,
        maxAmount: _maxAmount,
        sortOption: _sortOption,
        onApply: (category, dateRange, minAmount, maxAmount, sortOption) {
          setState(() {
            _selectedCategory = category;
            _dateRange = dateRange;
            _minAmount = minAmount;
            _maxAmount = maxAmount;
            _sortOption = sortOption;
          });
          Navigator.pop(context);
        },
      ),
    );
  }

  /// Navigate to edit transaction screen
  void _navigateToEditTransaction(Transaction transaction) {
    Navigator.of(context).push(
      MaterialPageRoute(
        builder: (context) => AddEditTransactionScreen(transaction: transaction),
      ),
    );
  }

  /// Handle transaction deletion with undo option
  Future<void> _deleteTransaction(
    BuildContext context,
    Transaction transaction,
  ) async {
    final provider = context.read<TransactionProvider>();
    
    // Delete transaction
    final success = await provider.deleteTransaction(transaction.id);

    if (!mounted) return;

    if (success) {
      // Show success message with undo option
      final snackBar = SnackBar(
        content: Text('${transaction.merchant} deleted'),
        action: SnackBarAction(
          label: 'Undo',
          onPressed: () {
            // Undo deletion by adding it back
            provider.addTransaction(transaction);
          },
        ),
        duration: const Duration(seconds: 4),
        behavior: SnackBarBehavior.floating,
      );
      ScaffoldMessenger.of(context).showSnackBar(snackBar);
    } else {
      // Show error message
      final errorMessage = provider.errorMessage ?? 'Failed to delete transaction';
      _showErrorSnackBar(errorMessage);
    }
  }

  /// Show error message
  void _showErrorSnackBar(String message) {
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(message),
        backgroundColor: Theme.of(context).colorScheme.error,
        behavior: SnackBarBehavior.floating,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Consumer<TransactionProvider>(
        builder: (context, provider, child) {
          // Loading state
          if (provider.isLoading && !provider.hasTransactions) {
            return const Center(child: CircularProgressIndicator());
          }

          // Error state
          if (provider.errorMessage != null && !provider.hasTransactions) {
            return Center(
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Icon(
                    Icons.error_outline,
                    size: 64,
                    color: Colors.grey[400],
                  ),
                  const SizedBox(height: 16),
                  Text(
                    provider.errorMessage!,
                    style: TextStyle(
                      fontSize: 16,
                      color: Colors.grey[600],
                    ),
                    textAlign: TextAlign.center,
                  ),
                  const SizedBox(height: 16),
                  ElevatedButton.icon(
                    onPressed: () => provider.fetchTransactions(),
                    icon: const Icon(Icons.refresh),
                    label: const Text('Retry'),
                  ),
                ],
              ),
            );
          }

          // Empty state
          if (!provider.hasTransactions) {
            return Center(
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Icon(
                    Icons.receipt_long_outlined,
                    size: 80,
                    color: Colors.grey[300],
                  ),
                  const SizedBox(height: 16),
                  Text(
                    'No transactions yet',
                    style: TextStyle(
                      fontSize: 20,
                      fontWeight: FontWeight.w500,
                      color: Colors.grey[600],
                    ),
                  ),
                  const SizedBox(height: 8),
                  Text(
                    'Tap the + button to add your first transaction',
                    style: TextStyle(
                      fontSize: 14,
                      color: Colors.grey[500],
                    ),
                  ),
                ],
              ),
            );
          }

          // Get filtered and sorted transactions
          final filteredTransactions = _getFilteredTransactions(provider.transactions);

          // Empty state after filtering
          if (filteredTransactions.isEmpty && provider.hasTransactions) {
            return Center(
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Icon(
                    Icons.filter_alt_off,
                    size: 80,
                    color: Colors.grey[300],
                  ),
                  const SizedBox(height: 16),
                  Text(
                    'No transactions match filters',
                    style: TextStyle(
                      fontSize: 20,
                      fontWeight: FontWeight.w500,
                      color: Colors.grey[600],
                    ),
                  ),
                  const SizedBox(height: 8),
                  Text(
                    'Try adjusting your filter criteria',
                    style: TextStyle(
                      fontSize: 14,
                      color: Colors.grey[500],
                    ),
                  ),
                  const SizedBox(height: 16),
                  ElevatedButton.icon(
                    onPressed: _clearFilters,
                    icon: const Icon(Icons.clear),
                    label: const Text('Clear Filters'),
                  ),
                ],
              ),
            );
          }

          // Transaction list
          return Column(
            children: [
              // Filter/Sort bar
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
                decoration: BoxDecoration(
                  color: Colors.white,
                  border: Border(
                    bottom: BorderSide(color: Colors.grey[200]!),
                  ),
                ),
                child: Row(
                  children: [
                    // Filter button
                    Expanded(
                      child: OutlinedButton.icon(
                        onPressed: _showFilterSheet,
                        icon: Icon(
                          _hasActiveFilters ? Icons.filter_alt : Icons.filter_alt_outlined,
                          size: 20,
                        ),
                        label: Text(_hasActiveFilters ? 'Filtered' : 'Filter'),
                        style: OutlinedButton.styleFrom(
                          foregroundColor: _hasActiveFilters 
                              ? Theme.of(context).primaryColor 
                              : Colors.grey[700],
                          side: BorderSide(
                            color: _hasActiveFilters 
                                ? Theme.of(context).primaryColor 
                                : Colors.grey[300]!,
                          ),
                        ),
                      ),
                    ),
                    const SizedBox(width: 12),
                    // Sort indicator
                    OutlinedButton.icon(
                      onPressed: _showFilterSheet,
                      icon: Icon(_sortOption.icon, size: 20),
                      label: const Text('Sort'),
                      style: OutlinedButton.styleFrom(
                        foregroundColor: Colors.grey[700],
                        side: BorderSide(color: Colors.grey[300]!),
                      ),
                    ),
                    if (_hasActiveFilters) ...[
                      const SizedBox(width: 8),
                      IconButton(
                        onPressed: _clearFilters,
                        icon: const Icon(Icons.clear, size: 20),
                        tooltip: 'Clear filters',
                        color: Colors.grey[600],
                      ),
                    ],
                  ],
                ),
              ),
              // Transaction count
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
                width: double.infinity,
                color: Colors.grey[50],
                child: Text(
                  '${filteredTransactions.length} transaction${filteredTransactions.length != 1 ? 's' : ''}',
                  style: TextStyle(
                    fontSize: 13,
                    color: Colors.grey[600],
                    fontWeight: FontWeight.w500,
                  ),
                ),
              ),
              // List
              Expanded(
                child: RefreshIndicator(
                  onRefresh: provider.refreshTransactions,
                  child: ListView.builder(
                    padding: const EdgeInsets.all(16.0),
                    itemCount: filteredTransactions.length,
                    itemBuilder: (context, index) {
                      final transaction = filteredTransactions[index];
                      return _buildTransactionCard(context, transaction);
                    },
                  ),
                ),
              ),
            ],
          );
        },
      );
  }

  /// Build a transaction card with swipe-to-delete
  Widget _buildTransactionCard(BuildContext context, Transaction transaction) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 12.0),
      child: Dismissible(
        key: Key(transaction.id),
        direction: DismissDirection.endToStart,
        background: Container(
          decoration: BoxDecoration(
            color: Colors.red,
            borderRadius: BorderRadius.circular(12),
          ),
          alignment: Alignment.centerRight,
          padding: const EdgeInsets.only(right: 20.0),
          child: const Icon(
            Icons.delete_outline,
            color: Colors.white,
            size: 28,
          ),
        ),
        confirmDismiss: (direction) async {
          // Show confirmation dialog
          return await showDialog<bool>(
            context: context,
            builder: (context) => AlertDialog(
              title: const Text('Delete Transaction'),
              content: Text(
                'Are you sure you want to delete this transaction from ${transaction.merchant}?',
              ),
              actions: [
                TextButton(
                  onPressed: () => Navigator.of(context).pop(false),
                  child: const Text('Cancel'),
                ),
                TextButton(
                  onPressed: () => Navigator.of(context).pop(true),
                  style: TextButton.styleFrom(
                    foregroundColor: Colors.red,
                  ),
                  child: const Text('Delete'),
                ),
              ],
            ),
          );
        },
        onDismissed: (direction) {
          _deleteTransaction(context, transaction);
        },
        child: Card(
          elevation: 0,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(12),
            side: BorderSide(color: Colors.grey[200]!),
          ),
          child: InkWell(
            onTap: () => _navigateToEditTransaction(transaction),
            borderRadius: BorderRadius.circular(12),
            child: Padding(
              padding: const EdgeInsets.all(16.0),
              child: Row(
                children: [
                  // Category Icon
                  CircleAvatar(
                    radius: 24,
                    backgroundColor: transaction.categoryColor.withOpacity(0.1),
                    child: Icon(
                      transaction.categoryIcon,
                      color: transaction.categoryColor,
                      size: 24,
                    ),
                  ),
                  const SizedBox(width: 16),

                  // Transaction Details
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          transaction.merchant,
                          style: const TextStyle(
                            fontSize: 16,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                        const SizedBox(height: 4),
                        Row(
                          children: [
                            Text(
                              transaction.category,
                              style: TextStyle(
                                fontSize: 13,
                                color: Colors.grey[600],
                              ),
                            ),
                            const SizedBox(width: 8),
                            Container(
                              width: 4,
                              height: 4,
                              decoration: BoxDecoration(
                                color: Colors.grey[400],
                                shape: BoxShape.circle,
                              ),
                            ),
                            const SizedBox(width: 8),
                            Text(
                              transaction.formattedDate,
                              style: TextStyle(
                                fontSize: 13,
                                color: Colors.grey[600],
                              ),
                            ),
                          ],
                        ),
                      ],
                    ),
                  ),

                  // Amount
                  Text(
                    transaction.formattedAmount,
                    style: TextStyle(
                      fontSize: 18,
                      fontWeight: FontWeight.bold,
                      color: Theme.of(context).primaryColor,
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// Filter bottom sheet widget
class _FilterBottomSheet extends StatefulWidget {
  final String? selectedCategory;
  final DateTimeRange? dateRange;
  final double? minAmount;
  final double? maxAmount;
  final SortOption sortOption;
  final Function(String?, DateTimeRange?, double?, double?, SortOption) onApply;

  const _FilterBottomSheet({
    required this.selectedCategory,
    required this.dateRange,
    required this.minAmount,
    required this.maxAmount,
    required this.sortOption,
    required this.onApply,
  });

  @override
  State<_FilterBottomSheet> createState() => _FilterBottomSheetState();
}

class _FilterBottomSheetState extends State<_FilterBottomSheet> {
  late String? _selectedCategory;
  late DateTimeRange? _dateRange;
  late TextEditingController _minAmountController;
  late TextEditingController _maxAmountController;
  late SortOption _sortOption;

  // Common categories
  final List<String> _categories = [
    'Food',
    'Shopping',
    'Transport',
    'Bills',
    'Entertainment',
    'Health',
    'Education',
    'Other',
  ];

  @override
  void initState() {
    super.initState();
    _selectedCategory = widget.selectedCategory;
    _dateRange = widget.dateRange;
    _minAmountController = TextEditingController(
      text: widget.minAmount?.toString() ?? '',
    );
    _maxAmountController = TextEditingController(
      text: widget.maxAmount?.toString() ?? '',
    );
    _sortOption = widget.sortOption;
  }

  @override
  void dispose() {
    _minAmountController.dispose();
    _maxAmountController.dispose();
    super.dispose();
  }

  Future<void> _selectDateRange() async {
    final DateTimeRange? picked = await showDateRangePicker(
      context: context,
      firstDate: DateTime(2020),
      lastDate: DateTime.now(),
      initialDateRange: _dateRange,
      builder: (context, child) {
        return Theme(
          data: Theme.of(context).copyWith(
            colorScheme: ColorScheme.light(
              primary: Theme.of(context).primaryColor,
            ),
          ),
          child: child!,
        );
      },
    );

    if (picked != null) {
      setState(() {
        _dateRange = picked;
      });
    }
  }

  void _clearDateRange() {
    setState(() {
      _dateRange = null;
    });
  }

  void _applyFilters() {
    final minAmount = double.tryParse(_minAmountController.text);
    final maxAmount = double.tryParse(_maxAmountController.text);
    
    widget.onApply(
      _selectedCategory,
      _dateRange,
      minAmount,
      maxAmount,
      _sortOption,
    );
  }

  @override
  Widget build(BuildContext context) {
    return DraggableScrollableSheet(
      initialChildSize: 0.9,
      minChildSize: 0.5,
      maxChildSize: 0.95,
      expand: false,
      builder: (context, scrollController) {
        return Container(
          decoration: const BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
          ),
          child: Column(
            children: [
              // Handle bar
              Container(
                margin: const EdgeInsets.only(top: 8),
                width: 40,
                height: 4,
                decoration: BoxDecoration(
                  color: Colors.grey[300],
                  borderRadius: BorderRadius.circular(2),
                ),
              ),
              
              // Header
              Padding(
                padding: const EdgeInsets.all(16.0),
                child: Row(
                  children: [
                    const Text(
                      'Filter & Sort',
                      style: TextStyle(
                        fontSize: 20,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                    const Spacer(),
                    TextButton(
                      onPressed: () {
                        setState(() {
                          _selectedCategory = null;
                          _dateRange = null;
                          _minAmountController.clear();
                          _maxAmountController.clear();
                          _sortOption = SortOption.dateNewest;
                        });
                      },
                      child: const Text('Reset'),
                    ),
                  ],
                ),
              ),

              const Divider(height: 1),

              // Content
              Expanded(
                child: ListView(
                  controller: scrollController,
                  padding: const EdgeInsets.all(16.0),
                  children: [
                    // Sort section
                    const Text(
                      'Sort By',
                      style: TextStyle(
                        fontSize: 16,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                    const SizedBox(height: 12),
                    Wrap(
                      spacing: 8,
                      runSpacing: 8,
                      children: SortOption.values.map((option) {
                        final isSelected = _sortOption == option;
                        return ChoiceChip(
                          label: Text(option.label),
                          avatar: Icon(
                            option.icon,
                            size: 18,
                            color: isSelected ? Colors.white : Colors.grey[700],
                          ),
                          selected: isSelected,
                          onSelected: (selected) {
                            if (selected) {
                              setState(() {
                                _sortOption = option;
                              });
                            }
                          },
                          selectedColor: Theme.of(context).primaryColor,
                          labelStyle: TextStyle(
                            color: isSelected ? Colors.white : Colors.grey[700],
                          ),
                        );
                      }).toList(),
                    ),

                    const SizedBox(height: 24),
                    const Divider(),
                    const SizedBox(height: 16),

                    // Category filter
                    const Text(
                      'Filter by Category',
                      style: TextStyle(
                        fontSize: 16,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                    const SizedBox(height: 12),
                    Wrap(
                      spacing: 8,
                      runSpacing: 8,
                      children: _categories.map((category) {
                        final isSelected = _selectedCategory == category;
                        return FilterChip(
                          label: Text(category),
                          selected: isSelected,
                          onSelected: (selected) {
                            setState(() {
                              _selectedCategory = selected ? category : null;
                            });
                          },
                          selectedColor: Theme.of(context).primaryColor.withOpacity(0.2),
                          checkmarkColor: Theme.of(context).primaryColor,
                        );
                      }).toList(),
                    ),

                    const SizedBox(height: 24),
                    const Divider(),
                    const SizedBox(height: 16),

                    // Date range filter
                    const Text(
                      'Filter by Date',
                      style: TextStyle(
                        fontSize: 16,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                    const SizedBox(height: 12),
                    OutlinedButton.icon(
                      onPressed: _selectDateRange,
                      icon: const Icon(Icons.calendar_today),
                      label: Text(
                        _dateRange == null
                            ? 'Select Date Range'
                            : '${DateFormat('MMM d, y').format(_dateRange!.start)} - ${DateFormat('MMM d, y').format(_dateRange!.end)}',
                      ),
                      style: OutlinedButton.styleFrom(
                        alignment: Alignment.centerLeft,
                        padding: const EdgeInsets.all(16),
                      ),
                    ),
                    if (_dateRange != null) ...[
                      const SizedBox(height: 8),
                      TextButton.icon(
                        onPressed: _clearDateRange,
                        icon: const Icon(Icons.clear, size: 18),
                        label: const Text('Clear Date Range'),
                      ),
                    ],

                    const SizedBox(height: 24),
                    const Divider(),
                    const SizedBox(height: 16),

                    // Amount range filter
                    const Text(
                      'Filter by Amount',
                      style: TextStyle(
                        fontSize: 16,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                    const SizedBox(height: 12),
                    Row(
                      children: [
                        Expanded(
                          child: TextField(
                            controller: _minAmountController,
                            decoration: const InputDecoration(
                              labelText: 'Min Amount',
                              prefixText: '₹ ',
                              border: OutlineInputBorder(),
                            ),
                            keyboardType: TextInputType.number,
                          ),
                        ),
                        const SizedBox(width: 16),
                        Expanded(
                          child: TextField(
                            controller: _maxAmountController,
                            decoration: const InputDecoration(
                              labelText: 'Max Amount',
                              prefixText: '₹ ',
                              border: OutlineInputBorder(),
                            ),
                            keyboardType: TextInputType.number,
                          ),
                        ),
                      ],
                    ),

                    const SizedBox(height: 80), // Space for button
                  ],
                ),
              ),

              // Apply button
              Container(
                padding: const EdgeInsets.all(16.0),
                decoration: BoxDecoration(
                  color: Colors.white,
                  boxShadow: [
                    BoxShadow(
                      color: Colors.grey.withOpacity(0.2),
                      spreadRadius: 1,
                      blurRadius: 5,
                      offset: const Offset(0, -3),
                    ),
                  ],
                ),
                child: SafeArea(
                  child: SizedBox(
                    width: double.infinity,
                    child: ElevatedButton(
                      onPressed: _applyFilters,
                      style: ElevatedButton.styleFrom(
                        padding: const EdgeInsets.symmetric(vertical: 16),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(12),
                        ),
                      ),
                      child: const Text(
                        'Apply Filters',
                        style: TextStyle(
                          fontSize: 16,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ),
                  ),
                ),
              ),
            ],
          ),
        );
      },
    );
  }
}
