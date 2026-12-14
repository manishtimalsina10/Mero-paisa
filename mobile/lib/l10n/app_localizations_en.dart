// ignore: unused_import
import 'package:intl/intl.dart' as intl;

import 'app_localizations.dart';

// ignore_for_file: type=lint

/// The translations for English (`en`).
class AppLocalizationsEn extends AppLocalizations {
  AppLocalizationsEn([String locale = 'en']) : super(locale);

  @override
  String get appTitle => 'Mero Paisa';

  @override
  String get appTagline => 'Track your money, the simple way';

  @override
  String get email => 'Email';

  @override
  String get password => 'Password';

  @override
  String get fullName => 'Full name';

  @override
  String get logIn => 'Log in';

  @override
  String get createAccountTitle => 'Create account';

  @override
  String get createAccount => 'Create account';

  @override
  String get dontHaveAccountSignUp => 'Don\'t have an account? Sign up';

  @override
  String get continueAsGuest => 'Continue as guest';

  @override
  String get connectMessagingBot => 'Connect Viber/WhatsApp';

  @override
  String get connectMessagingBotTitle => 'Connect Viber/WhatsApp';

  @override
  String connectMessagingBotInstructions(int minutes) {
    return 'Send this code to the Mero Paisa bot on Viber or WhatsApp, then you can log transactions just by texting it (e.g. \"50 ko chiya\"). Code expires in $minutes minutes.';
  }

  @override
  String couldNotGetLinkCode(String error) {
    return 'Could not get a code: $error';
  }

  @override
  String get serverWakingUpHint =>
      'The server may be waking up after being idle -- this can take up to a minute.';

  @override
  String get errorInvalidEmail => 'Enter a valid email';

  @override
  String get errorPasswordTooShort => 'Password must be at least 8 characters';

  @override
  String get errorEnterYourName => 'Enter your name';

  @override
  String greetingHi(String name) {
    return 'Hi, $name';
  }

  @override
  String get totalBalance => 'Total balance';

  @override
  String get incomeThisMonth => 'Income this month';

  @override
  String get expenseThisMonth => 'Expense this month';

  @override
  String get netSavingsThisMonth => 'Net savings this month';

  @override
  String get youLent => 'You lent';

  @override
  String get youBorrowed => 'You borrowed';

  @override
  String get addIncome => 'Add income';

  @override
  String get addExpense => 'Add expense';

  @override
  String get transfer => 'Transfer';

  @override
  String get whereYourMoneyWent => 'Where your money went';

  @override
  String get recentTransactions => 'Recent transactions';

  @override
  String get seeAll => 'See all';

  @override
  String get noTransactionsYet => 'No transactions yet.';

  @override
  String get navHome => 'Home';

  @override
  String get navTransactions => 'Transactions';

  @override
  String get navBudgets => 'Budgets';

  @override
  String get navLoans => 'Loans';

  @override
  String get navSettings => 'Settings';

  @override
  String get tryAgain => 'Try again';

  @override
  String get cancel => 'Cancel';

  @override
  String get save => 'Save';

  @override
  String get add => 'Add';

  @override
  String get delete => 'Delete';

  @override
  String get archive => 'Archive';

  @override
  String get nameLabel => 'Name';

  @override
  String get none => 'None';

  @override
  String get date => 'Date';

  @override
  String get descriptionOptional => 'Description (optional)';

  @override
  String get notesOptional => 'Notes (optional)';

  @override
  String get amountNpr => 'Amount (NPR)';

  @override
  String get account => 'Account';

  @override
  String get category => 'Category';

  @override
  String get errorEnterAName => 'Enter a name';

  @override
  String get errorEnterValidAmount => 'Enter a valid amount';

  @override
  String get accountsTitle => 'Accounts';

  @override
  String get noAccountsYet =>
      'No accounts yet. Add your first one to start tracking.';

  @override
  String get addAccount => 'Add account';

  @override
  String get newAccount => 'New account';

  @override
  String get accountName => 'Account name';

  @override
  String get accountType => 'Account type';

  @override
  String get openingBalanceNpr => 'Opening balance (NPR)';

  @override
  String get accountTypeCash => 'Cash';

  @override
  String get accountTypeBank => 'Bank';

  @override
  String get accountTypeOther => 'Other';

  @override
  String get renameAccount => 'Rename account';

  @override
  String get archiveAccountTitle => 'Archive account?';

  @override
  String get archiveAccountBody =>
      'Archived accounts are hidden from the main list but their history is kept.';

  @override
  String get accountTitleFallback => 'Account';

  @override
  String accountTypeAndOpeningBalance(String type, String amount) {
    return '$type · Opening balance $amount';
  }

  @override
  String get noTransactionsForAccountYet =>
      'No transactions for this account yet.';

  @override
  String couldNotLoadAccounts(String error) {
    return 'Could not load accounts: $error';
  }

  @override
  String get categoriesTitle => 'Categories';

  @override
  String get newCategory => 'New category';

  @override
  String get noCategoriesYet => 'No categories yet. Add one to continue.';

  @override
  String get tabExpense => 'Expense';

  @override
  String get tabIncome => 'Income';

  @override
  String couldNotLoadCategories(String error) {
    return 'Could not load categories: $error';
  }

  @override
  String get transactionsTitle => 'Transactions';

  @override
  String get filterAll => 'All';

  @override
  String get income => 'Income';

  @override
  String get expense => 'Expense';

  @override
  String get noTransactionsHistoryEmpty =>
      'No transactions yet. Add your first income or expense from the home screen.';

  @override
  String get editTransaction => 'Edit transaction';

  @override
  String get errorSelectAccountAndCategory => 'Select an account and category';

  @override
  String get deleteTransactionTitle => 'Delete transaction?';

  @override
  String get deleteTransactionBody =>
      'This cannot be undone and will reverse its effect on the account balance.';

  @override
  String get saveChanges => 'Save changes';

  @override
  String get voiceTransaction => 'Voice entry';

  @override
  String get voicePrompt =>
      'Say something like \"I spent 500 on lunch\" and I\'ll fill in the details for you to review.';

  @override
  String get startSpeaking => 'Start speaking';

  @override
  String get listening => 'Listening...';

  @override
  String get stop => 'Stop';

  @override
  String get understandingWhatYouSaid => 'Working out what you said...';

  @override
  String heardYouSay(String text) {
    return 'Heard: \"$text\"';
  }

  @override
  String get reviewBeforeSaving => 'Review before saving';

  @override
  String get addReceiptPhoto => 'Add receipt photo';

  @override
  String get receiptPhoto => 'Receipt photo';

  @override
  String get takePhoto => 'Take photo';

  @override
  String get chooseFromGallery => 'Choose from gallery';

  @override
  String get transferMoney => 'Transfer money';

  @override
  String get fromAccount => 'From account';

  @override
  String get toAccount => 'To account';

  @override
  String get errorSelectBothAccounts => 'Select both accounts';

  @override
  String get errorAccountsMustDiffer =>
      'Source and destination accounts must be different';

  @override
  String get needTwoAccountsForTransfer =>
      'You need at least 2 accounts to make a transfer. Add another account to continue.';

  @override
  String get budgetsTitle => 'Budgets';

  @override
  String get noBudgetsYet => 'No budgets set for this month yet.';

  @override
  String get createABudget => 'Create a budget';

  @override
  String get overallBudget => 'Overall';

  @override
  String get categoryFallback => 'Category';

  @override
  String spentAmount(String amount) {
    return 'Spent $amount';
  }

  @override
  String overByAmount(String amount) {
    return 'Over by $amount';
  }

  @override
  String remainingAmount(String amount) {
    return 'Remaining $amount';
  }

  @override
  String get newBudget => 'New budget';

  @override
  String get byCategory => 'By category';

  @override
  String get monthlyLimitNpr => 'Monthly limit (NPR)';

  @override
  String get createBudget => 'Create budget';

  @override
  String get errorSelectACategory => 'Select a category';

  @override
  String get loansTitle => 'Loans';

  @override
  String get noLoansYet =>
      'No loans recorded. Track money you lend or borrow here.';

  @override
  String get addALoan => 'Add a loan';

  @override
  String get moneyLent => 'Money lent';

  @override
  String get moneyBorrowed => 'Money borrowed';

  @override
  String get settled => 'Settled';

  @override
  String dueOn(String date) {
    return 'Due $date';
  }

  @override
  String ofAmount(String amount) {
    return 'of $amount';
  }

  @override
  String get addLoan => 'Add loan';

  @override
  String get iLentMoney => 'I lent money';

  @override
  String get iBorrowedMoney => 'I borrowed money';

  @override
  String get otherPersonsName => 'Other person\'s name';

  @override
  String get payFromAccount => 'Pay from account';

  @override
  String get receiveIntoAccount => 'Receive into account';

  @override
  String get loanDate => 'Loan date';

  @override
  String get dueDateOptional => 'Due date (optional)';

  @override
  String get saveLoan => 'Save loan';

  @override
  String get errorSelectAnAccount => 'Select an account';

  @override
  String get loanDetailsTitle => 'Loan details';

  @override
  String get youLentLabel => 'You lent';

  @override
  String get youBorrowedLabel => 'You borrowed';

  @override
  String repaidAmount(String amount) {
    return 'Repaid $amount';
  }

  @override
  String get recordRepayment => 'Record repayment';

  @override
  String get repaymentHistory => 'Repayment history';

  @override
  String couldNotLoadRepayments(String error) {
    return 'Could not load repayments: $error';
  }

  @override
  String get noRepaymentsYet => 'No repayments yet.';

  @override
  String get statusActive => 'Active';

  @override
  String get statusPartiallyRepaid => 'Partially repaid';

  @override
  String remainingBalanceAmount(String amount) {
    return 'Remaining balance: $amount';
  }

  @override
  String get errorExceedsRemainingBalance => 'Cannot exceed remaining balance';

  @override
  String get saveRepayment => 'Save repayment';

  @override
  String get reportsTitle => 'Reports';

  @override
  String get seeFullReport => 'See full report';

  @override
  String get expenseByCategory => 'Expense by category';

  @override
  String get accountBalances => 'Account balances';

  @override
  String get savingsTrend6Months => 'Savings trend (6 months)';

  @override
  String get loansSummaryTitle => 'Loans summary';

  @override
  String get otherCategory => 'Other';

  @override
  String get noDataForPeriod => 'No data for this period.';

  @override
  String get couldNotConfirmSession =>
      'Couldn\'t reach the server to confirm your session. Your login is still saved -- check your connection and try again.';

  @override
  String get notificationsTitle => 'Notifications';

  @override
  String get noNotificationsYet => 'No notifications yet.';

  @override
  String get settingsTitle => 'Settings';

  @override
  String get language => 'Language';

  @override
  String get languageEnglish => 'English';

  @override
  String get languageNepali => 'नेपाली';

  @override
  String get calendar => 'Calendar';

  @override
  String get calendarAd => 'AD (Gregorian)';

  @override
  String get calendarBs => 'BS (Bikram Sambat)';

  @override
  String get selectDate => 'Select date';

  @override
  String get ok => 'OK';

  @override
  String get theme => 'Theme';

  @override
  String get themeSystemDefault => 'System default';

  @override
  String get themeLight => 'Light';

  @override
  String get themeDark => 'Dark';

  @override
  String get logOut => 'Log out';

  @override
  String get logOutTitle => 'Log out?';

  @override
  String get deleteAccountAction => 'Delete account';

  @override
  String get deleteYourAccountTitle => 'Delete your account?';

  @override
  String get deleteYourAccountBody =>
      'This permanently deletes your account and all its data -- accounts, transactions, budgets, and loans. This cannot be undone.';

  @override
  String get detectTransactionsFromNotifications =>
      'Detect transactions from notifications';

  @override
  String get notificationDetectionExplainer =>
      'Mero Paisa can read bank/eSewa/Khalti notifications to suggest transactions -- nothing is saved until you confirm it below.';

  @override
  String get enabled => 'Enabled';

  @override
  String get notificationAccessDenied => 'Notification access wasn\'t granted.';

  @override
  String get detectionSources => 'Reading notifications from:';

  @override
  String get addBankAppPackageName => 'Add bank app package name';

  @override
  String get reviewDetectedTransactionsTitle => 'Review detected transactions';

  @override
  String get noDetectedTransactionsPending =>
      'No detected transactions waiting for review.';

  @override
  String get couldNotParseThisMessage =>
      'Couldn\'t understand this message -- you can still dismiss it.';

  @override
  String get dismiss => 'Dismiss';

  @override
  String get confirm => 'Confirm';

  @override
  String get confirmDetectedTransaction => 'Confirm transaction';

  @override
  String get confirmDetectedTransfer => 'Confirm transfer';

  @override
  String get looksLikeATransfer =>
      'Looks like a transfer between your accounts';

  @override
  String get guestModeTitle => 'You\'re using Mero Paisa offline';

  @override
  String get guestModeBody =>
      'Your data is saved only on this device. Sign in to back it up and sync it to your account.';

  @override
  String get signInToSync => 'Sign in to sync';

  @override
  String get guestFeatureLocked =>
      'This feature needs an account. Sign in to sync to use it.';

  @override
  String get guestSignInHint =>
      'Signing in will upload what you added as a guest to that account.';

  @override
  String get guestProfileSubtitle => 'Offline guest';

  @override
  String get deleteGuestData => 'Delete guest data';

  @override
  String get deleteGuestDataTitle => 'Delete guest data?';

  @override
  String get deleteGuestDataBody =>
      'This permanently deletes the accounts, categories and transactions saved on this device. This can\'t be undone.';
}
