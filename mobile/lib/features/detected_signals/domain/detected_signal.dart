class DetectedSignal {
  final String id;
  final String source;
  final String senderIdentifier;
  final String rawText;
  final DateTime detectedAt;
  final String? parsedAmount;
  final String? parsedDirection;
  final String? parsedAccountHint;
  final String status;
  final String? pairedSignalId;

  DetectedSignal({
    required this.id,
    required this.source,
    required this.senderIdentifier,
    required this.rawText,
    required this.detectedAt,
    required this.parsedAmount,
    required this.parsedDirection,
    required this.parsedAccountHint,
    required this.status,
    required this.pairedSignalId,
  });

  bool get isMatchedTransfer => status == 'matched';
  bool get canConfirm => parsedAmount != null && parsedDirection != null;

  factory DetectedSignal.fromJson(Map<String, dynamic> json) {
    return DetectedSignal(
      id: json['id'] as String,
      source: json['source'] as String,
      senderIdentifier: json['sender_identifier'] as String,
      rawText: json['raw_text'] as String,
      detectedAt: DateTime.parse(json['detected_at'] as String),
      parsedAmount: json['parsed_amount'] as String?,
      parsedDirection: json['parsed_direction'] as String?,
      parsedAccountHint: json['parsed_account_hint'] as String?,
      status: json['status'] as String,
      pairedSignalId: json['paired_signal_id'] as String?,
    );
  }
}
