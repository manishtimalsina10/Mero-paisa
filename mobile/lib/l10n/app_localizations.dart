import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/widgets.dart';
import 'package:material_ui/material_ui.dart' show GlobalMaterialLocalizations;
import 'package:intl/intl.dart' as intl;

import 'app_localizations_en.dart';
import 'app_localizations_ne.dart';

// ignore_for_file: type=lint

/// Callers can lookup localized strings with an instance of AppLocalizations
/// returned by `AppLocalizations.of(context)`.
///
/// Applications need to include `AppLocalizations.delegate()` in their app's
/// `localizationDelegates` list, and the locales they support in the app's
/// `supportedLocales` list. For example:
///
/// ```dart
/// import 'l10n/app_localizations.dart';
///
/// return MaterialApp(
///   localizationsDelegates: AppLocalizations.localizationsDelegates,
///   supportedLocales: AppLocalizations.supportedLocales,
///   home: MyApplicationHome(),
/// );
/// ```
///
/// ## Update pubspec.yaml
///
/// Please make sure to update your pubspec.yaml to include the following
/// packages:
///
/// ```yaml
/// dependencies:
///   # Internationalization support.
///   flutter_localizations:
///     sdk: flutter
///   intl: any # Use the pinned version from flutter_localizations
///
///   # Rest of dependencies
/// ```
///
/// ## iOS Applications
///
/// iOS applications define key application metadata, including supported
/// locales, in an Info.plist file that is built into the application bundle.
/// To configure the locales supported by your app, you’ll need to edit this
/// file.
///
/// First, open your project’s ios/Runner.xcworkspace Xcode workspace file.
/// Then, in the Project Navigator, open the Info.plist file under the Runner
/// project’s Runner folder.
///
/// Next, select the Information Property List item, select Add Item from the
/// Editor menu, then select Localizations from the pop-up menu.
///
/// Select and expand the newly-created Localizations item then, for each
/// locale your application supports, add a new item and select the locale
/// you wish to add from the pop-up menu in the Value field. This list should
/// be consistent with the languages listed in the AppLocalizations.supportedLocales
/// property.
abstract class AppLocalizations {
  AppLocalizations(String locale)
    : localeName = intl.Intl.canonicalizedLocale(locale.toString());

  final String localeName;

  static AppLocalizations of(BuildContext context) {
    return Localizations.of<AppLocalizations>(context, AppLocalizations)!;
  }

  static const LocalizationsDelegate<AppLocalizations> delegate =
      _AppLocalizationsDelegate();

  /// A list of this localizations delegate along with the default localizations
  /// delegates.
  ///
  /// Returns a list of localizations delegates containing this delegate along with
  /// GlobalMaterialLocalizations.delegates.
  ///
  /// Additional delegates can be added by appending to this list in
  /// MaterialApp. This list does not have to be used at all if a custom list
  /// of delegates is preferred or required.
  static const List<LocalizationsDelegate<dynamic>> localizationsDelegates =
      <LocalizationsDelegate<dynamic>>[
        delegate,
        ...GlobalMaterialLocalizations.delegates,
      ];

  /// A list of this localizations delegate's supported locales.
  static const List<Locale> supportedLocales = <Locale>[
    Locale('en'),
    Locale('ne'),
  ];

  /// No description provided for @appTitle.
  ///
  /// In en, this message translates to:
  /// **'Mero Paisa'**
  String get appTitle;

  /// No description provided for @appTagline.
  ///
  /// In en, this message translates to:
  /// **'Track your money, the simple way'**
  String get appTagline;

  /// No description provided for @email.
  ///
  /// In en, this message translates to:
  /// **'Email'**
  String get email;

  /// No description provided for @password.
  ///
  /// In en, this message translates to:
  /// **'Password'**
  String get password;

  /// No description provided for @fullName.
  ///
  /// In en, this message translates to:
  /// **'Full name'**
  String get fullName;

  /// No description provided for @logIn.
  ///
  /// In en, this message translates to:
  /// **'Log in'**
  String get logIn;

  /// No description provided for @createAccountTitle.
  ///
  /// In en, this message translates to:
  /// **'Create account'**
  String get createAccountTitle;

  /// No description provided for @createAccount.
  ///
  /// In en, this message translates to:
  /// **'Create account'**
  String get createAccount;

  /// No description provided for @dontHaveAccountSignUp.
  ///
  /// In en, this message translates to:
  /// **'Don\'t have an account? Sign up'**
  String get dontHaveAccountSignUp;

  /// No description provided for @continueAsGuest.
  ///
  /// In en, this message translates to:
  /// **'Continue as guest'**
  String get continueAsGuest;

  /// No description provided for @connectMessagingBot.
  ///
  /// In en, this message translates to:
  /// **'Connect Viber/WhatsApp'**
  String get connectMessagingBot;

  /// No description provided for @connectMessagingBotTitle.
  ///
  /// In en, this message translates to:
  /// **'Connect Viber/WhatsApp'**
  String get connectMessagingBotTitle;

  /// No description provided for @connectMessagingBotInstructions.
  ///
  /// In en, this message translates to:
  /// **'Send this code to the Mero Paisa bot on Viber or WhatsApp, then you can log transactions just by texting it (e.g. \"50 ko chiya\"). Code expires in {minutes} minutes.'**
  String connectMessagingBotInstructions(int minutes);

  /// No description provided for @couldNotGetLinkCode.
  ///
  /// In en, this message translates to:
  /// **'Could not get a code: {error}'**
  String couldNotGetLinkCode(String error);

  /// No description provided for @serverWakingUpHint.
  ///
  /// In en, this message translates to:
  /// **'The server may be waking up after being idle -- this can take up to a minute.'**
  String get serverWakingUpHint;

  /// No description provided for @errorInvalidEmail.
  ///
  /// In en, this message translates to:
  /// **'Enter a valid email'**
  String get errorInvalidEmail;

  /// No description provided for @errorPasswordTooShort.
  ///
  /// In en, this message translates to:
  /// **'Password must be at least 8 characters'**
  String get errorPasswordTooShort;

  /// No description provided for @errorEnterYourName.
  ///
  /// In en, this message translates to:
  /// **'Enter your name'**
  String get errorEnterYourName;

  /// No description provided for @greetingHi.
  ///
  /// In en, this message translates to:
  /// **'Hi, {name}'**
  String greetingHi(String name);

  /// No description provided for @totalBalance.
  ///
  /// In en, this message translates to:
  /// **'Total balance'**
  String get totalBalance;

  /// No description provided for @incomeThisMonth.
  ///
  /// In en, this message translates to:
  /// **'Income this month'**
  String get incomeThisMonth;

  /// No description provided for @expenseThisMonth.
  ///
  /// In en, this message translates to:
  /// **'Expense this month'**
  String get expenseThisMonth;

  /// No description provided for @netSavingsThisMonth.
  ///
  /// In en, this message translates to:
  /// **'Net savings this month'**
  String get netSavingsThisMonth;

  /// No description provided for @youLent.
  ///
  /// In en, this message translates to:
  /// **'You lent'**
  String get youLent;

  /// No description provided for @youBorrowed.
  ///
  /// In en, this message translates to:
  /// **'You borrowed'**
  String get youBorrowed;

  /// No description provided for @addIncome.
  ///
  /// In en, this message translates to:
  /// **'Add income'**
  String get addIncome;

  /// No description provided for @addExpense.
  ///
  /// In en, this message translates to:
  /// **'Add expense'**
  String get addExpense;

  /// No description provided for @transfer.
  ///
  /// In en, this message translates to:
  /// **'Transfer'**
  String get transfer;

  /// No description provided for @whereYourMoneyWent.
  ///
  /// In en, this message translates to:
  /// **'Where your money went'**
  String get whereYourMoneyWent;

  /// No description provided for @recentTransactions.
  ///
  /// In en, this message translates to:
  /// **'Recent transactions'**
  String get recentTransactions;

  /// No description provided for @seeAll.
  ///
  /// In en, this message translates to:
  /// **'See all'**
  String get seeAll;

  /// No description provided for @noTransactionsYet.
  ///
  /// In en, this message translates to:
  /// **'No transactions yet.'**
  String get noTransactionsYet;

  /// No description provided for @navHome.
  ///
  /// In en, this message translates to:
  /// **'Home'**
  String get navHome;

  /// No description provided for @navTransactions.
  ///
  /// In en, this message translates to:
  /// **'Transactions'**
  String get navTransactions;

  /// No description provided for @navBudgets.
  ///
  /// In en, this message translates to:
  /// **'Budgets'**
  String get navBudgets;

  /// No description provided for @navLoans.
  ///
  /// In en, this message translates to:
  /// **'Loans'**
  String get navLoans;

  /// No description provided for @navSettings.
  ///
  /// In en, this message translates to:
  /// **'Settings'**
  String get navSettings;

  /// No description provided for @tryAgain.
  ///
  /// In en, this message translates to:
  /// **'Try again'**
  String get tryAgain;

  /// No description provided for @cancel.
  ///
  /// In en, this message translates to:
  /// **'Cancel'**
  String get cancel;

  /// No description provided for @save.
  ///
  /// In en, this message translates to:
  /// **'Save'**
  String get save;

  /// No description provided for @add.
  ///
  /// In en, this message translates to:
  /// **'Add'**
  String get add;

  /// No description provided for @delete.
  ///
  /// In en, this message translates to:
  /// **'Delete'**
  String get delete;

  /// No description provided for @archive.
  ///
  /// In en, this message translates to:
  /// **'Archive'**
  String get archive;

  /// No description provided for @nameLabel.
  ///
  /// In en, this message translates to:
  /// **'Name'**
  String get nameLabel;

  /// No description provided for @none.
  ///
  /// In en, this message translates to:
  /// **'None'**
  String get none;

  /// No description provided for @date.
  ///
  /// In en, this message translates to:
  /// **'Date'**
  String get date;

  /// No description provided for @descriptionOptional.
  ///
  /// In en, this message translates to:
  /// **'Description (optional)'**
  String get descriptionOptional;

  /// No description provided for @notesOptional.
  ///
  /// In en, this message translates to:
  /// **'Notes (optional)'**
  String get notesOptional;

  /// No description provided for @amountNpr.
  ///
  /// In en, this message translates to:
  /// **'Amount (NPR)'**
  String get amountNpr;

  /// No description provided for @account.
  ///
  /// In en, this message translates to:
  /// **'Account'**
  String get account;

  /// No description provided for @category.
  ///
  /// In en, this message translates to:
  /// **'Category'**
  String get category;

  /// No description provided for @errorEnterAName.
  ///
  /// In en, this message translates to:
  /// **'Enter a name'**
  String get errorEnterAName;

  /// No description provided for @errorEnterValidAmount.
  ///
  /// In en, this message translates to:
  /// **'Enter a valid amount'**
  String get errorEnterValidAmount;

  /// No description provided for @accountsTitle.
  ///
  /// In en, this message translates to:
  /// **'Accounts'**
  String get accountsTitle;

  /// No description provided for @noAccountsYet.
  ///
  /// In en, this message translates to:
  /// **'No accounts yet. Add your first one to start tracking.'**
  String get noAccountsYet;

  /// No description provided for @addAccount.
  ///
  /// In en, this message translates to:
  /// **'Add account'**
  String get addAccount;

  /// No description provided for @newAccount.
  ///
  /// In en, this message translates to:
  /// **'New account'**
  String get newAccount;

  /// No description provided for @accountName.
  ///
  /// In en, this message translates to:
  /// **'Account name'**
  String get accountName;

  /// No description provided for @accountType.
  ///
  /// In en, this message translates to:
  /// **'Account type'**
  String get accountType;

  /// No description provided for @openingBalanceNpr.
  ///
  /// In en, this message translates to:
  /// **'Opening balance (NPR)'**
  String get openingBalanceNpr;

  /// No description provided for @accountTypeCash.
  ///
  /// In en, this message translates to:
  /// **'Cash'**
  String get accountTypeCash;

  /// No description provided for @accountTypeBank.
  ///
  /// In en, this message translates to:
  /// **'Bank'**
  String get accountTypeBank;

  /// No description provided for @accountTypeOther.
  ///
  /// In en, this message translates to:
  /// **'Other'**
  String get accountTypeOther;

  /// No description provided for @renameAccount.
  ///
  /// In en, this message translates to:
  /// **'Rename account'**
  String get renameAccount;

  /// No description provided for @archiveAccountTitle.
  ///
  /// In en, this message translates to:
  /// **'Archive account?'**
  String get archiveAccountTitle;

  /// No description provided for @archiveAccountBody.
  ///
  /// In en, this message translates to:
  /// **'Archived accounts are hidden from the main list but their history is kept.'**
  String get archiveAccountBody;

  /// No description provided for @accountTitleFallback.
  ///
  /// In en, this message translates to:
  /// **'Account'**
  String get accountTitleFallback;

  /// No description provided for @accountTypeAndOpeningBalance.
  ///
  /// In en, this message translates to:
  /// **'{type} · Opening balance {amount}'**
  String accountTypeAndOpeningBalance(String type, String amount);

  /// No description provided for @noTransactionsForAccountYet.
  ///
  /// In en, this message translates to:
  /// **'No transactions for this account yet.'**
  String get noTransactionsForAccountYet;

  /// No description provided for @couldNotLoadAccounts.
  ///
  /// In en, this message translates to:
  /// **'Could not load accounts: {error}'**
  String couldNotLoadAccounts(String error);

  /// No description provided for @categoriesTitle.
  ///
  /// In en, this message translates to:
  /// **'Categories'**
  String get categoriesTitle;

  /// No description provided for @newCategory.
  ///
  /// In en, this message translates to:
  /// **'New category'**
  String get newCategory;

  /// No description provided for @noCategoriesYet.
  ///
  /// In en, this message translates to:
  /// **'No categories yet. Add one to continue.'**
  String get noCategoriesYet;

  /// No description provided for @tabExpense.
  ///
  /// In en, this message translates to:
  /// **'Expense'**
  String get tabExpense;

  /// No description provided for @tabIncome.
  ///
  /// In en, this message translates to:
  /// **'Income'**
  String get tabIncome;

  /// No description provided for @couldNotLoadCategories.
  ///
  /// In en, this message translates to:
  /// **'Could not load categories: {error}'**
  String couldNotLoadCategories(String error);

  /// No description provided for @transactionsTitle.
  ///
  /// In en, this message translates to:
  /// **'Transactions'**
  String get transactionsTitle;

  /// No description provided for @filterAll.
  ///
  /// In en, this message translates to:
  /// **'All'**
  String get filterAll;

  /// No description provided for @income.
  ///
  /// In en, this message translates to:
  /// **'Income'**
  String get income;

  /// No description provided for @expense.
  ///
  /// In en, this message translates to:
  /// **'Expense'**
  String get expense;

  /// No description provided for @noTransactionsHistoryEmpty.
  ///
  /// In en, this message translates to:
  /// **'No transactions yet. Add your first income or expense from the home screen.'**
  String get noTransactionsHistoryEmpty;

  /// No description provided for @editTransaction.
  ///
  /// In en, this message translates to:
  /// **'Edit transaction'**
  String get editTransaction;

  /// No description provided for @errorSelectAccountAndCategory.
  ///
  /// In en, this message translates to:
  /// **'Select an account and category'**
  String get errorSelectAccountAndCategory;

  /// No description provided for @deleteTransactionTitle.
  ///
  /// In en, this message translates to:
  /// **'Delete transaction?'**
  String get deleteTransactionTitle;

  /// No description provided for @deleteTransactionBody.
  ///
  /// In en, this message translates to:
  /// **'This cannot be undone and will reverse its effect on the account balance.'**
  String get deleteTransactionBody;

  /// No description provided for @saveChanges.
  ///
  /// In en, this message translates to:
  /// **'Save changes'**
  String get saveChanges;

  /// No description provided for @voiceTransaction.
  ///
  /// In en, this message translates to:
  /// **'Voice entry'**
  String get voiceTransaction;

  /// No description provided for @voicePrompt.
  ///
  /// In en, this message translates to:
  /// **'Say something like \"I spent 500 on lunch\" and I\'ll fill in the details for you to review.'**
  String get voicePrompt;

  /// No description provided for @startSpeaking.
  ///
  /// In en, this message translates to:
  /// **'Start speaking'**
  String get startSpeaking;

  /// No description provided for @listening.
  ///
  /// In en, this message translates to:
  /// **'Listening...'**
  String get listening;

  /// No description provided for @stop.
  ///
  /// In en, this message translates to:
  /// **'Stop'**
  String get stop;

  /// No description provided for @understandingWhatYouSaid.
  ///
  /// In en, this message translates to:
  /// **'Working out what you said...'**
  String get understandingWhatYouSaid;

  /// No description provided for @heardYouSay.
  ///
  /// In en, this message translates to:
  /// **'Heard: \"{text}\"'**
  String heardYouSay(String text);

  /// No description provided for @reviewBeforeSaving.
  ///
  /// In en, this message translates to:
  /// **'Review before saving'**
  String get reviewBeforeSaving;

  /// No description provided for @addReceiptPhoto.
  ///
  /// In en, this message translates to:
  /// **'Add receipt photo'**
  String get addReceiptPhoto;

  /// No description provided for @receiptPhoto.
  ///
  /// In en, this message translates to:
  /// **'Receipt photo'**
  String get receiptPhoto;

  /// No description provided for @takePhoto.
  ///
  /// In en, this message translates to:
  /// **'Take photo'**
  String get takePhoto;

  /// No description provided for @chooseFromGallery.
  ///
  /// In en, this message translates to:
  /// **'Choose from gallery'**
  String get chooseFromGallery;

  /// No description provided for @transferMoney.
  ///
  /// In en, this message translates to:
  /// **'Transfer money'**
  String get transferMoney;

  /// No description provided for @fromAccount.
  ///
  /// In en, this message translates to:
  /// **'From account'**
  String get fromAccount;

  /// No description provided for @toAccount.
  ///
  /// In en, this message translates to:
  /// **'To account'**
  String get toAccount;

  /// No description provided for @errorSelectBothAccounts.
  ///
  /// In en, this message translates to:
  /// **'Select both accounts'**
  String get errorSelectBothAccounts;

  /// No description provided for @errorAccountsMustDiffer.
  ///
  /// In en, this message translates to:
  /// **'Source and destination accounts must be different'**
  String get errorAccountsMustDiffer;

  /// No description provided for @needTwoAccountsForTransfer.
  ///
  /// In en, this message translates to:
  /// **'You need at least 2 accounts to make a transfer. Add another account to continue.'**
  String get needTwoAccountsForTransfer;

  /// No description provided for @budgetsTitle.
  ///
  /// In en, this message translates to:
  /// **'Budgets'**
  String get budgetsTitle;

  /// No description provided for @noBudgetsYet.
  ///
  /// In en, this message translates to:
  /// **'No budgets set for this month yet.'**
  String get noBudgetsYet;

  /// No description provided for @createABudget.
  ///
  /// In en, this message translates to:
  /// **'Create a budget'**
  String get createABudget;

  /// No description provided for @overallBudget.
  ///
  /// In en, this message translates to:
  /// **'Overall'**
  String get overallBudget;

  /// No description provided for @categoryFallback.
  ///
  /// In en, this message translates to:
  /// **'Category'**
  String get categoryFallback;

  /// No description provided for @spentAmount.
  ///
  /// In en, this message translates to:
  /// **'Spent {amount}'**
  String spentAmount(String amount);

  /// No description provided for @overByAmount.
  ///
  /// In en, this message translates to:
  /// **'Over by {amount}'**
  String overByAmount(String amount);

  /// No description provided for @remainingAmount.
  ///
  /// In en, this message translates to:
  /// **'Remaining {amount}'**
  String remainingAmount(String amount);

  /// No description provided for @newBudget.
  ///
  /// In en, this message translates to:
  /// **'New budget'**
  String get newBudget;

  /// No description provided for @byCategory.
  ///
  /// In en, this message translates to:
  /// **'By category'**
  String get byCategory;

  /// No description provided for @monthlyLimitNpr.
  ///
  /// In en, this message translates to:
  /// **'Monthly limit (NPR)'**
  String get monthlyLimitNpr;

  /// No description provided for @createBudget.
  ///
  /// In en, this message translates to:
  /// **'Create budget'**
  String get createBudget;

  /// No description provided for @errorSelectACategory.
  ///
  /// In en, this message translates to:
  /// **'Select a category'**
  String get errorSelectACategory;

  /// No description provided for @loansTitle.
  ///
  /// In en, this message translates to:
  /// **'Loans'**
  String get loansTitle;

  /// No description provided for @noLoansYet.
  ///
  /// In en, this message translates to:
  /// **'No loans recorded. Track money you lend or borrow here.'**
  String get noLoansYet;

  /// No description provided for @addALoan.
  ///
  /// In en, this message translates to:
  /// **'Add a loan'**
  String get addALoan;

  /// No description provided for @moneyLent.
  ///
  /// In en, this message translates to:
  /// **'Money lent'**
  String get moneyLent;

  /// No description provided for @moneyBorrowed.
  ///
  /// In en, this message translates to:
  /// **'Money borrowed'**
  String get moneyBorrowed;

  /// No description provided for @settled.
  ///
  /// In en, this message translates to:
  /// **'Settled'**
  String get settled;

  /// No description provided for @dueOn.
  ///
  /// In en, this message translates to:
  /// **'Due {date}'**
  String dueOn(String date);

  /// No description provided for @ofAmount.
  ///
  /// In en, this message translates to:
  /// **'of {amount}'**
  String ofAmount(String amount);

  /// No description provided for @addLoan.
  ///
  /// In en, this message translates to:
  /// **'Add loan'**
  String get addLoan;

  /// No description provided for @iLentMoney.
  ///
  /// In en, this message translates to:
  /// **'I lent money'**
  String get iLentMoney;

  /// No description provided for @iBorrowedMoney.
  ///
  /// In en, this message translates to:
  /// **'I borrowed money'**
  String get iBorrowedMoney;

  /// No description provided for @otherPersonsName.
  ///
  /// In en, this message translates to:
  /// **'Other person\'s name'**
  String get otherPersonsName;

  /// No description provided for @payFromAccount.
  ///
  /// In en, this message translates to:
  /// **'Pay from account'**
  String get payFromAccount;

  /// No description provided for @receiveIntoAccount.
  ///
  /// In en, this message translates to:
  /// **'Receive into account'**
  String get receiveIntoAccount;

  /// No description provided for @loanDate.
  ///
  /// In en, this message translates to:
  /// **'Loan date'**
  String get loanDate;

  /// No description provided for @dueDateOptional.
  ///
  /// In en, this message translates to:
  /// **'Due date (optional)'**
  String get dueDateOptional;

  /// No description provided for @saveLoan.
  ///
  /// In en, this message translates to:
  /// **'Save loan'**
  String get saveLoan;

  /// No description provided for @errorSelectAnAccount.
  ///
  /// In en, this message translates to:
  /// **'Select an account'**
  String get errorSelectAnAccount;

  /// No description provided for @loanDetailsTitle.
  ///
  /// In en, this message translates to:
  /// **'Loan details'**
  String get loanDetailsTitle;

  /// No description provided for @youLentLabel.
  ///
  /// In en, this message translates to:
  /// **'You lent'**
  String get youLentLabel;

  /// No description provided for @youBorrowedLabel.
  ///
  /// In en, this message translates to:
  /// **'You borrowed'**
  String get youBorrowedLabel;

  /// No description provided for @repaidAmount.
  ///
  /// In en, this message translates to:
  /// **'Repaid {amount}'**
  String repaidAmount(String amount);

  /// No description provided for @recordRepayment.
  ///
  /// In en, this message translates to:
  /// **'Record repayment'**
  String get recordRepayment;

  /// No description provided for @repaymentHistory.
  ///
  /// In en, this message translates to:
  /// **'Repayment history'**
  String get repaymentHistory;

  /// No description provided for @couldNotLoadRepayments.
  ///
  /// In en, this message translates to:
  /// **'Could not load repayments: {error}'**
  String couldNotLoadRepayments(String error);

  /// No description provided for @noRepaymentsYet.
  ///
  /// In en, this message translates to:
  /// **'No repayments yet.'**
  String get noRepaymentsYet;

  /// No description provided for @statusActive.
  ///
  /// In en, this message translates to:
  /// **'Active'**
  String get statusActive;

  /// No description provided for @statusPartiallyRepaid.
  ///
  /// In en, this message translates to:
  /// **'Partially repaid'**
  String get statusPartiallyRepaid;

  /// No description provided for @remainingBalanceAmount.
  ///
  /// In en, this message translates to:
  /// **'Remaining balance: {amount}'**
  String remainingBalanceAmount(String amount);

  /// No description provided for @errorExceedsRemainingBalance.
  ///
  /// In en, this message translates to:
  /// **'Cannot exceed remaining balance'**
  String get errorExceedsRemainingBalance;

  /// No description provided for @saveRepayment.
  ///
  /// In en, this message translates to:
  /// **'Save repayment'**
  String get saveRepayment;

  /// No description provided for @reportsTitle.
  ///
  /// In en, this message translates to:
  /// **'Reports'**
  String get reportsTitle;

  /// No description provided for @seeFullReport.
  ///
  /// In en, this message translates to:
  /// **'See full report'**
  String get seeFullReport;

  /// No description provided for @expenseByCategory.
  ///
  /// In en, this message translates to:
  /// **'Expense by category'**
  String get expenseByCategory;

  /// No description provided for @accountBalances.
  ///
  /// In en, this message translates to:
  /// **'Account balances'**
  String get accountBalances;

  /// No description provided for @savingsTrend6Months.
  ///
  /// In en, this message translates to:
  /// **'Savings trend (6 months)'**
  String get savingsTrend6Months;

  /// No description provided for @loansSummaryTitle.
  ///
  /// In en, this message translates to:
  /// **'Loans summary'**
  String get loansSummaryTitle;

  /// No description provided for @otherCategory.
  ///
  /// In en, this message translates to:
  /// **'Other'**
  String get otherCategory;

  /// No description provided for @noDataForPeriod.
  ///
  /// In en, this message translates to:
  /// **'No data for this period.'**
  String get noDataForPeriod;

  /// No description provided for @couldNotConfirmSession.
  ///
  /// In en, this message translates to:
  /// **'Couldn\'t reach the server to confirm your session. Your login is still saved -- check your connection and try again.'**
  String get couldNotConfirmSession;

  /// No description provided for @notificationsTitle.
  ///
  /// In en, this message translates to:
  /// **'Notifications'**
  String get notificationsTitle;

  /// No description provided for @noNotificationsYet.
  ///
  /// In en, this message translates to:
  /// **'No notifications yet.'**
  String get noNotificationsYet;

  /// No description provided for @settingsTitle.
  ///
  /// In en, this message translates to:
  /// **'Settings'**
  String get settingsTitle;

  /// No description provided for @language.
  ///
  /// In en, this message translates to:
  /// **'Language'**
  String get language;

  /// No description provided for @languageEnglish.
  ///
  /// In en, this message translates to:
  /// **'English'**
  String get languageEnglish;

  /// No description provided for @languageNepali.
  ///
  /// In en, this message translates to:
  /// **'नेपाली'**
  String get languageNepali;

  /// No description provided for @calendar.
  ///
  /// In en, this message translates to:
  /// **'Calendar'**
  String get calendar;

  /// No description provided for @calendarAd.
  ///
  /// In en, this message translates to:
  /// **'AD (Gregorian)'**
  String get calendarAd;

  /// No description provided for @calendarBs.
  ///
  /// In en, this message translates to:
  /// **'BS (Bikram Sambat)'**
  String get calendarBs;

  /// No description provided for @selectDate.
  ///
  /// In en, this message translates to:
  /// **'Select date'**
  String get selectDate;

  /// No description provided for @ok.
  ///
  /// In en, this message translates to:
  /// **'OK'**
  String get ok;

  /// No description provided for @theme.
  ///
  /// In en, this message translates to:
  /// **'Theme'**
  String get theme;

  /// No description provided for @themeSystemDefault.
  ///
  /// In en, this message translates to:
  /// **'System default'**
  String get themeSystemDefault;

  /// No description provided for @themeLight.
  ///
  /// In en, this message translates to:
  /// **'Light'**
  String get themeLight;

  /// No description provided for @themeDark.
  ///
  /// In en, this message translates to:
  /// **'Dark'**
  String get themeDark;

  /// No description provided for @logOut.
  ///
  /// In en, this message translates to:
  /// **'Log out'**
  String get logOut;

  /// No description provided for @logOutTitle.
  ///
  /// In en, this message translates to:
  /// **'Log out?'**
  String get logOutTitle;

  /// No description provided for @deleteAccountAction.
  ///
  /// In en, this message translates to:
  /// **'Delete account'**
  String get deleteAccountAction;

  /// No description provided for @deleteYourAccountTitle.
  ///
  /// In en, this message translates to:
  /// **'Delete your account?'**
  String get deleteYourAccountTitle;

  /// No description provided for @deleteYourAccountBody.
  ///
  /// In en, this message translates to:
  /// **'This permanently deletes your account and all its data -- accounts, transactions, budgets, and loans. This cannot be undone.'**
  String get deleteYourAccountBody;

  /// No description provided for @detectTransactionsFromNotifications.
  ///
  /// In en, this message translates to:
  /// **'Detect transactions from notifications'**
  String get detectTransactionsFromNotifications;

  /// No description provided for @notificationDetectionExplainer.
  ///
  /// In en, this message translates to:
  /// **'Mero Paisa can read bank/eSewa/Khalti notifications to suggest transactions -- nothing is saved until you confirm it below.'**
  String get notificationDetectionExplainer;

  /// No description provided for @enabled.
  ///
  /// In en, this message translates to:
  /// **'Enabled'**
  String get enabled;

  /// No description provided for @notificationAccessDenied.
  ///
  /// In en, this message translates to:
  /// **'Notification access wasn\'t granted.'**
  String get notificationAccessDenied;

  /// No description provided for @detectionSources.
  ///
  /// In en, this message translates to:
  /// **'Reading notifications from:'**
  String get detectionSources;

  /// No description provided for @addBankAppPackageName.
  ///
  /// In en, this message translates to:
  /// **'Add bank app package name'**
  String get addBankAppPackageName;

  /// No description provided for @reviewDetectedTransactionsTitle.
  ///
  /// In en, this message translates to:
  /// **'Review detected transactions'**
  String get reviewDetectedTransactionsTitle;

  /// No description provided for @noDetectedTransactionsPending.
  ///
  /// In en, this message translates to:
  /// **'No detected transactions waiting for review.'**
  String get noDetectedTransactionsPending;

  /// No description provided for @couldNotParseThisMessage.
  ///
  /// In en, this message translates to:
  /// **'Couldn\'t understand this message -- you can still dismiss it.'**
  String get couldNotParseThisMessage;

  /// No description provided for @dismiss.
  ///
  /// In en, this message translates to:
  /// **'Dismiss'**
  String get dismiss;

  /// No description provided for @confirm.
  ///
  /// In en, this message translates to:
  /// **'Confirm'**
  String get confirm;

  /// No description provided for @confirmDetectedTransaction.
  ///
  /// In en, this message translates to:
  /// **'Confirm transaction'**
  String get confirmDetectedTransaction;

  /// No description provided for @confirmDetectedTransfer.
  ///
  /// In en, this message translates to:
  /// **'Confirm transfer'**
  String get confirmDetectedTransfer;

  /// No description provided for @looksLikeATransfer.
  ///
  /// In en, this message translates to:
  /// **'Looks like a transfer between your accounts'**
  String get looksLikeATransfer;

  /// No description provided for @guestModeTitle.
  ///
  /// In en, this message translates to:
  /// **'You\'re using Mero Paisa offline'**
  String get guestModeTitle;

  /// No description provided for @guestModeBody.
  ///
  /// In en, this message translates to:
  /// **'Your data is saved only on this device. Sign in to back it up and sync it to your account.'**
  String get guestModeBody;

  /// No description provided for @signInToSync.
  ///
  /// In en, this message translates to:
  /// **'Sign in to sync'**
  String get signInToSync;

  /// No description provided for @guestFeatureLocked.
  ///
  /// In en, this message translates to:
  /// **'This feature needs an account. Sign in to sync to use it.'**
  String get guestFeatureLocked;

  /// No description provided for @guestSignInHint.
  ///
  /// In en, this message translates to:
  /// **'Signing in will upload what you added as a guest to that account.'**
  String get guestSignInHint;

  /// No description provided for @guestProfileSubtitle.
  ///
  /// In en, this message translates to:
  /// **'Offline guest'**
  String get guestProfileSubtitle;

  /// No description provided for @deleteGuestData.
  ///
  /// In en, this message translates to:
  /// **'Delete guest data'**
  String get deleteGuestData;

  /// No description provided for @deleteGuestDataTitle.
  ///
  /// In en, this message translates to:
  /// **'Delete guest data?'**
  String get deleteGuestDataTitle;

  /// No description provided for @deleteGuestDataBody.
  ///
  /// In en, this message translates to:
  /// **'This permanently deletes the accounts, categories and transactions saved on this device. This can\'t be undone.'**
  String get deleteGuestDataBody;
}

class _AppLocalizationsDelegate
    extends LocalizationsDelegate<AppLocalizations> {
  const _AppLocalizationsDelegate();

  @override
  Future<AppLocalizations> load(Locale locale) {
    return SynchronousFuture<AppLocalizations>(lookupAppLocalizations(locale));
  }

  @override
  bool isSupported(Locale locale) =>
      <String>['en', 'ne'].contains(locale.languageCode);

  @override
  bool shouldReload(_AppLocalizationsDelegate old) => false;
}

AppLocalizations lookupAppLocalizations(Locale locale) {
  // Lookup logic when only language code is specified.
  switch (locale.languageCode) {
    case 'en':
      return AppLocalizationsEn();
    case 'ne':
      return AppLocalizationsNe();
  }

  throw FlutterError(
    'AppLocalizations.delegate failed to load unsupported locale "$locale". This is likely '
    'an issue with the localizations generation tool. Please file an issue '
    'on GitHub with a reproducible sample app and the gen-l10n configuration '
    'that was used.',
  );
}
