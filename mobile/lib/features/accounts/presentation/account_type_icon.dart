import 'package:flutter/material.dart';

IconData accountTypeIcon(String type) {
  switch (type) {
    case 'cash':
      return Icons.payments_outlined;
    case 'bank':
      return Icons.account_balance_outlined;
    case 'esewa':
    case 'khalti':
      return Icons.smartphone_outlined;
    default:
      return Icons.account_balance_wallet_outlined;
  }
}
