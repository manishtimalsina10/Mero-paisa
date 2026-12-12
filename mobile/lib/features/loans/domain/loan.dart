class Loan {
  final String id;
  final String direction; // "lent" | "borrowed"
  final String counterpartyName;
  final String principalAmount;
  final String loanDate;
  final String? dueDate;
  final String? description;
  final String accountId;
  final String status; // "active" | "partially_repaid" | "settled"
  final String amountRepaid;
  final String remainingBalance;

  const Loan({
    required this.id,
    required this.direction,
    required this.counterpartyName,
    required this.principalAmount,
    required this.loanDate,
    required this.dueDate,
    required this.description,
    required this.accountId,
    required this.status,
    required this.amountRepaid,
    required this.remainingBalance,
  });

  factory Loan.fromJson(Map<String, dynamic> json) => Loan(
        id: json['id'] as String,
        direction: json['direction'] as String,
        counterpartyName: json['counterparty_name'] as String,
        principalAmount: json['principal_amount'].toString(),
        loanDate: json['loan_date'] as String,
        dueDate: json['due_date'] as String?,
        description: json['description'] as String?,
        accountId: json['account_id'] as String,
        status: json['status'] as String,
        amountRepaid: json['amount_repaid'].toString(),
        remainingBalance: json['remaining_balance'].toString(),
      );
}

class LoanRepayment {
  final String id;
  final String loanId;
  final String amount;
  final String repaymentDate;
  final String? notes;

  const LoanRepayment({
    required this.id,
    required this.loanId,
    required this.amount,
    required this.repaymentDate,
    required this.notes,
  });

  factory LoanRepayment.fromJson(Map<String, dynamic> json) => LoanRepayment(
        id: json['id'] as String,
        loanId: json['loan_id'] as String,
        amount: json['amount'].toString(),
        repaymentDate: json['repayment_date'] as String,
        notes: json['notes'] as String?,
      );
}
