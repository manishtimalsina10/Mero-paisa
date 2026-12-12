class Transaction {
  final String id;
  final String type; // "income" | "expense"
  final String amount;
  final String accountId;
  final String categoryId;
  final String? paymentMethodId;
  final String? description;
  final String? notes;
  final String transactionDate; // ISO yyyy-MM-dd
  final String source;

  const Transaction({
    required this.id,
    required this.type,
    required this.amount,
    required this.accountId,
    required this.categoryId,
    required this.paymentMethodId,
    required this.description,
    required this.notes,
    required this.transactionDate,
    required this.source,
  });

  factory Transaction.fromJson(Map<String, dynamic> json) => Transaction(
        id: json['id'] as String,
        type: json['type'] as String,
        amount: json['amount'].toString(),
        accountId: json['account_id'] as String,
        categoryId: json['category_id'] as String,
        paymentMethodId: json['payment_method_id'] as String?,
        description: json['description'] as String?,
        notes: json['notes'] as String?,
        transactionDate: json['transaction_date'] as String,
        source: json['source'] as String,
      );
}

class TransactionPage {
  final List<Transaction> items;
  final int total;

  const TransactionPage({required this.items, required this.total});

  factory TransactionPage.fromJson(Map<String, dynamic> json) => TransactionPage(
        items: (json['items'] as List).map((e) => Transaction.fromJson(e as Map<String, dynamic>)).toList(),
        total: json['total'] as int,
      );
}
