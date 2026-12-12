class ParsedTransaction {
  final String? type;
  final String? amount;
  final String? categorySuggestion;
  final String? transactionDate;
  final double confidence;
  final bool requiresManualEntry;
  final String rawText;

  const ParsedTransaction({
    required this.type,
    required this.amount,
    required this.categorySuggestion,
    required this.transactionDate,
    required this.confidence,
    required this.requiresManualEntry,
    required this.rawText,
  });

  factory ParsedTransaction.fromJson(Map<String, dynamic> json) => ParsedTransaction(
        type: json['type'] as String?,
        amount: json['amount']?.toString(),
        categorySuggestion: json['category_suggestion'] as String?,
        transactionDate: json['transaction_date'] as String?,
        confidence: (json['confidence'] as num).toDouble(),
        requiresManualEntry: json['requires_manual_entry'] as bool,
        rawText: json['raw_text'] as String,
      );
}
