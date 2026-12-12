import 'package:flutter/widgets.dart';

import '../../../l10n/app_localizations.dart';

class Account {
  final String id;
  final String name;
  final String accountType;
  final String openingBalance;
  final String currentBalance;
  final String currency;
  final bool isArchived;

  const Account({
    required this.id,
    required this.name,
    required this.accountType,
    required this.openingBalance,
    required this.currentBalance,
    required this.currency,
    required this.isArchived,
  });

  factory Account.fromJson(Map<String, dynamic> json) => Account(
        id: json['id'] as String,
        name: json['name'] as String,
        accountType: json['account_type'] as String,
        openingBalance: json['opening_balance'].toString(),
        currentBalance: json['current_balance'].toString(),
        currency: json['currency'] as String,
        isArchived: json['is_archived'] as bool,
      );
}

const accountTypeOptions = ['cash', 'bank', 'esewa', 'khalti', 'other'];

String accountTypeLabel(BuildContext context, String type) {
  final l10n = AppLocalizations.of(context);
  switch (type) {
    case 'cash':
      return l10n.accountTypeCash;
    case 'bank':
      return l10n.accountTypeBank;
    case 'esewa':
      return 'eSewa';
    case 'khalti':
      return 'Khalti';
    default:
      return l10n.accountTypeOther;
  }
}
