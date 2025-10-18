import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import '../config/app_config.dart';

/// Model representing a financial transaction.
/// 
/// This model includes methods for JSON serialization/deserialization
/// and provides helper getters for displaying transaction data in the UI.
class Transaction {
  final String id;
  final String merchant;
  final double amount;
  final String category;
  final DateTime date;
  final String? description;
  final String? userId;

  Transaction({
    required this.id,
    required this.merchant,
    required this.amount,
    required this.category,
    required this.date,
    this.description,
    this.userId,
  });

  // ============ Factory Constructors ============

  /// Create a Transaction from JSON data
  factory Transaction.fromJson(Map<String, dynamic> json) {
    return Transaction(
      id: json['id'] as String? ?? json['_id'] as String? ?? '',
      merchant: json['merchant'] as String? ?? '',
      amount: (json['amount'] as num?)?.toDouble() ?? 0.0,
      category: json['category'] as String? ?? '',
      date: json['date'] != null
          ? DateTime.parse(json['date'] as String)
          : DateTime.now(),
      description: json['description'] as String?,
      userId: json['userId'] as String?,
    );
  }

  // ============ Serialization Methods ============

  /// Convert Transaction to JSON for API requests
  Map<String, dynamic> toJson() {
    return {
      'id': id,
      'merchant': merchant,
      'amount': amount,
      'category': category,
      'date': date.toIso8601String(),
      if (description != null) 'description': description,
      if (userId != null) 'userId': userId,
    };
  }

  /// Convert Transaction to JSON without ID (for creating new transactions)
  Map<String, dynamic> toJsonCreate() {
    return {
      'amount': amount,
      'category': category,
      'description': description ?? '',
      'merchant': merchant,
      'date': date.toIso8601String(),
    };
  }

  // ============ Helper Getters ============

  /// Get formatted date string for display
  String get formattedDate {
    return DateFormat(AppConfig.dateFormat).format(date);
  }

  /// Get formatted date with time
  String get formattedDateTime {
    return DateFormat('dd MMM yyyy, hh:mm a').format(date);
  }

  /// Get formatted amount with currency symbol
  String get formattedAmount {
    return '${AppConfig.currencySymbol}${amount.toStringAsFixed(2)}';
  }

  /// Get icon based on category
  IconData get categoryIcon {
    switch (category.toLowerCase()) {
      case 'food':
      case 'food & drinks':
      case 'dining':
      case 'restaurant':
        return Icons.restaurant_rounded;
      
      case 'groceries':
      case 'grocery':
        return Icons.shopping_basket_rounded;
      
      case 'transport':
      case 'transportation':
      case 'travel':
        return Icons.directions_car_rounded;
      
      case 'shopping':
      case 'retail':
        return Icons.shopping_bag_rounded;
      
      case 'entertainment':
      case 'fun':
      case 'leisure':
        return Icons.movie_rounded;
      
      case 'bills':
      case 'utilities':
      case 'utility':
        return Icons.receipt_long_rounded;
      
      case 'health':
      case 'healthcare':
      case 'medical':
        return Icons.local_hospital_rounded;
      
      case 'education':
      case 'learning':
        return Icons.school_rounded;
      
      case 'fitness':
      case 'gym':
      case 'sports':
        return Icons.fitness_center_rounded;
      
      case 'personal':
      case 'personal care':
        return Icons.face_rounded;
      
      case 'home':
      case 'housing':
      case 'rent':
        return Icons.home_rounded;
      
      case 'insurance':
        return Icons.security_rounded;
      
      case 'investment':
      case 'savings':
        return Icons.trending_up_rounded;
      
      case 'gifts':
      case 'donations':
        return Icons.card_giftcard_rounded;
      
      case 'subscriptions':
      case 'subscription':
        return Icons.subscriptions_rounded;
      
      case 'pets':
        return Icons.pets_rounded;
      
      default:
        return Icons.attach_money_rounded;
    }
  }

  /// Get color based on category
  Color get categoryColor {
    switch (category.toLowerCase()) {
      case 'food':
      case 'food & drinks':
      case 'dining':
        return Colors.orange;
      
      case 'groceries':
      case 'grocery':
        return Colors.green;
      
      case 'transport':
      case 'transportation':
        return Colors.blue;
      
      case 'shopping':
      case 'retail':
        return Colors.purple;
      
      case 'entertainment':
        return Colors.pink;
      
      case 'bills':
      case 'utilities':
        return Colors.red;
      
      case 'health':
      case 'healthcare':
        return Colors.teal;
      
      case 'education':
        return Colors.indigo;
      
      case 'fitness':
      case 'gym':
        return Colors.deepOrange;
      
      case 'personal':
        return Colors.amber;
      
      case 'home':
      case 'housing':
        return Colors.brown;
      
      default:
        return Colors.grey;
    }
  }

  // ============ Utility Methods ============

  /// Create a copy of this transaction with modified fields
  Transaction copyWith({
    String? id,
    String? merchant,
    double? amount,
    String? category,
    DateTime? date,
    String? description,
    String? userId,
  }) {
    return Transaction(
      id: id ?? this.id,
      merchant: merchant ?? this.merchant,
      amount: amount ?? this.amount,
      category: category ?? this.category,
      date: date ?? this.date,
      description: description ?? this.description,
      userId: userId ?? this.userId,
    );
  }

  @override
  String toString() {
    return 'Transaction(id: $id, merchant: $merchant, amount: $amount, category: $category, date: $date)';
  }

  @override
  bool operator ==(Object other) {
    if (identical(this, other)) return true;
    return other is Transaction && other.id == id;
  }

  @override
  int get hashCode => id.hashCode;
}
