// ignore: unused_import
import 'package:intl/intl.dart' as intl;

import 'app_localizations.dart';

// ignore_for_file: type=lint

/// The translations for Nepali (`ne`).
class AppLocalizationsNe extends AppLocalizations {
  AppLocalizationsNe([String locale = 'ne']) : super(locale);

  @override
  String get appTitle => 'मेरो पैसा';

  @override
  String get appTagline => 'तपाईंको पैसा, सरल तरिकाले ट्र्याक गर्नुहोस्';

  @override
  String get email => 'इमेल';

  @override
  String get password => 'पासवर्ड';

  @override
  String get fullName => 'पूरा नाम';

  @override
  String get logIn => 'लगइन गर्नुहोस्';

  @override
  String get createAccountTitle => 'खाता बनाउनुहोस्';

  @override
  String get createAccount => 'खाता बनाउनुहोस्';

  @override
  String get dontHaveAccountSignUp => 'खाता छैन? साइन अप गर्नुहोस्';

  @override
  String get continueAsGuest => 'अतिथिको रूपमा जारी राख्नुहोस्';

  @override
  String get connectMessagingBot => 'भाइबर/ह्वाट्सएप जडान गर्नुहोस्';

  @override
  String get connectMessagingBotTitle => 'भाइबर/ह्वाट्सएप जडान गर्नुहोस्';

  @override
  String connectMessagingBotInstructions(int minutes) {
    return 'यो कोड भाइबर वा ह्वाट्सएपमा मेरो पैसा बटलाई पठाउनुहोस्, त्यसपछि तपाईं टेक्स्ट गरेर मात्र कारोबार थप्न सक्नुहुन्छ (जस्तै \"५० को चिया\")। कोड $minutes मिनेटमा समाप्त हुन्छ।';
  }

  @override
  String couldNotGetLinkCode(String error) {
    return 'कोड प्राप्त गर्न सकिएन: $error';
  }

  @override
  String get serverWakingUpHint =>
      'सर्भर निष्क्रिय भएपछि ब्युँझिंदै हुन सक्छ -- यसमा एक मिनेटसम्म लाग्न सक्छ।';

  @override
  String get errorInvalidEmail => 'मान्य इमेल प्रविष्ट गर्नुहोस्';

  @override
  String get errorPasswordTooShort => 'पासवर्ड कम्तीमा ८ अक्षरको हुनुपर्छ';

  @override
  String get errorEnterYourName => 'आफ्नो नाम प्रविष्ट गर्नुहोस्';

  @override
  String greetingHi(String name) {
    return 'नमस्ते, $name';
  }

  @override
  String get totalBalance => 'कुल ब्यालेन्स';

  @override
  String get incomeThisMonth => 'यस महिनाको आम्दानी';

  @override
  String get expenseThisMonth => 'यस महिनाको खर्च';

  @override
  String get netSavingsThisMonth => 'यस महिनाको बचत';

  @override
  String get youLent => 'तपाईंले दिनुभयो';

  @override
  String get youBorrowed => 'तपाईंले लिनुभयो';

  @override
  String get addIncome => 'आम्दानी थप्नुहोस्';

  @override
  String get addExpense => 'खर्च थप्नुहोस्';

  @override
  String get transfer => 'ट्रान्सफर';

  @override
  String get whereYourMoneyWent => 'तपाईंको पैसा कहाँ खर्च भयो';

  @override
  String get recentTransactions => 'हालैका कारोबारहरू';

  @override
  String get seeAll => 'सबै हेर्नुहोस्';

  @override
  String get noTransactionsYet => 'अहिलेसम्म कुनै कारोबार छैन।';

  @override
  String get navHome => 'गृह';

  @override
  String get navTransactions => 'कारोबार';

  @override
  String get navBudgets => 'बजेट';

  @override
  String get navLoans => 'ऋण';

  @override
  String get navSettings => 'सेटिङ';

  @override
  String get tryAgain => 'फेरि प्रयास गर्नुहोस्';

  @override
  String get cancel => 'रद्द गर्नुहोस्';

  @override
  String get save => 'सेभ गर्नुहोस्';

  @override
  String get add => 'थप्नुहोस्';

  @override
  String get delete => 'मेटाउनुहोस्';

  @override
  String get archive => 'अभिलेख गर्नुहोस्';

  @override
  String get nameLabel => 'नाम';

  @override
  String get none => 'कुनै छैन';

  @override
  String get date => 'मिति';

  @override
  String get descriptionOptional => 'विवरण (वैकल्पिक)';

  @override
  String get notesOptional => 'नोट (वैकल्पिक)';

  @override
  String get amountNpr => 'रकम (रु.)';

  @override
  String get account => 'खाता';

  @override
  String get category => 'श्रेणी';

  @override
  String get errorEnterAName => 'नाम प्रविष्ट गर्नुहोस्';

  @override
  String get errorEnterValidAmount => 'मान्य रकम प्रविष्ट गर्नुहोस्';

  @override
  String get accountsTitle => 'खाताहरू';

  @override
  String get noAccountsYet =>
      'अहिलेसम्म कुनै खाता छैन। ट्र्याकिङ सुरु गर्न पहिलो खाता थप्नुहोस्।';

  @override
  String get addAccount => 'खाता थप्नुहोस्';

  @override
  String get newAccount => 'नयाँ खाता';

  @override
  String get accountName => 'खाताको नाम';

  @override
  String get accountType => 'खाताको प्रकार';

  @override
  String get openingBalanceNpr => 'सुरुको ब्यालेन्स (रु.)';

  @override
  String get accountTypeCash => 'नगद';

  @override
  String get accountTypeBank => 'बैंक';

  @override
  String get accountTypeOther => 'अन्य';

  @override
  String get renameAccount => 'खाताको नाम परिवर्तन गर्नुहोस्';

  @override
  String get archiveAccountTitle => 'खाता अभिलेख गर्ने हो?';

  @override
  String get archiveAccountBody =>
      'अभिलेख गरिएका खाताहरू मुख्य सूचीबाट लुकाइन्छन् तर तिनको इतिहास सुरक्षित रहन्छ।';

  @override
  String get accountTitleFallback => 'खाता';

  @override
  String accountTypeAndOpeningBalance(String type, String amount) {
    return '$type · सुरुको ब्यालेन्स $amount';
  }

  @override
  String get noTransactionsForAccountYet =>
      'यस खाताको लागि अहिलेसम्म कुनै कारोबार छैन।';

  @override
  String couldNotLoadAccounts(String error) {
    return 'खाताहरू लोड गर्न सकिएन: $error';
  }

  @override
  String get categoriesTitle => 'श्रेणीहरू';

  @override
  String get newCategory => 'नयाँ श्रेणी';

  @override
  String get noCategoriesYet =>
      'अहिलेसम्म कुनै श्रेणी छैन। जारी राख्न एउटा थप्नुहोस्।';

  @override
  String get tabExpense => 'खर्च';

  @override
  String get tabIncome => 'आम्दानी';

  @override
  String couldNotLoadCategories(String error) {
    return 'श्रेणीहरू लोड गर्न सकिएन: $error';
  }

  @override
  String get transactionsTitle => 'कारोबारहरू';

  @override
  String get filterAll => 'सबै';

  @override
  String get income => 'आम्दानी';

  @override
  String get expense => 'खर्च';

  @override
  String get noTransactionsHistoryEmpty =>
      'अहिलेसम्म कुनै कारोबार छैन। गृह स्क्रिनबाट आफ्नो पहिलो आम्दानी वा खर्च थप्नुहोस्।';

  @override
  String get editTransaction => 'कारोबार सम्पादन गर्नुहोस्';

  @override
  String get errorSelectAccountAndCategory => 'खाता र श्रेणी छान्नुहोस्';

  @override
  String get deleteTransactionTitle => 'कारोबार मेटाउने हो?';

  @override
  String get deleteTransactionBody =>
      'यो फिर्ता लिन सकिँदैन र खाताको ब्यालेन्समा यसको प्रभाव उल्टाइनेछ।';

  @override
  String get saveChanges => 'परिवर्तनहरू सेभ गर्नुहोस्';

  @override
  String get voiceTransaction => 'आवाजबाट प्रविष्टि';

  @override
  String get voicePrompt =>
      '\"आज खानामा ५०० रुपैयाँ खर्च गरेँ\" जस्तै बोल्नुहोस्, म विवरण भर्नेछु जुन तपाईं जाँच गर्न सक्नुहुन्छ।';

  @override
  String get startSpeaking => 'बोल्न सुरु गर्नुहोस्';

  @override
  String get listening => 'सुनिरहेको छु...';

  @override
  String get stop => 'रोक्नुहोस्';

  @override
  String get understandingWhatYouSaid => 'तपाईंले भन्नुभएको बुझ्दै...';

  @override
  String heardYouSay(String text) {
    return 'सुनियो: \"$text\"';
  }

  @override
  String get reviewBeforeSaving => 'सेभ गर्नुअघि जाँच गर्नुहोस्';

  @override
  String get addReceiptPhoto => 'रसिद फोटो थप्नुहोस्';

  @override
  String get receiptPhoto => 'रसिद फोटो';

  @override
  String get takePhoto => 'फोटो खिच्नुहोस्';

  @override
  String get chooseFromGallery => 'ग्यालरीबाट छान्नुहोस्';

  @override
  String get transferMoney => 'पैसा ट्रान्सफर गर्नुहोस्';

  @override
  String get fromAccount => 'बाट खाता';

  @override
  String get toAccount => 'मा खाता';

  @override
  String get errorSelectBothAccounts => 'दुवै खाता छान्नुहोस्';

  @override
  String get errorAccountsMustDiffer => 'स्रोत र गन्तव्य खाता फरक हुनुपर्छ';

  @override
  String get needTwoAccountsForTransfer =>
      'ट्रान्सफर गर्न तपाईंलाई कम्तीमा २ खाता चाहिन्छ। जारी राख्न अर्को खाता थप्नुहोस्।';

  @override
  String get budgetsTitle => 'बजेटहरू';

  @override
  String get noBudgetsYet =>
      'यस महिनाको लागि अहिलेसम्म कुनै बजेट सेट गरिएको छैन।';

  @override
  String get createABudget => 'बजेट बनाउनुहोस्';

  @override
  String get overallBudget => 'समग्र';

  @override
  String get categoryFallback => 'श्रेणी';

  @override
  String spentAmount(String amount) {
    return 'खर्च भयो $amount';
  }

  @override
  String overByAmount(String amount) {
    return '$amount ले बढी';
  }

  @override
  String remainingAmount(String amount) {
    return 'बाँकी $amount';
  }

  @override
  String get newBudget => 'नयाँ बजेट';

  @override
  String get byCategory => 'श्रेणी अनुसार';

  @override
  String get monthlyLimitNpr => 'मासिक सीमा (रु.)';

  @override
  String get createBudget => 'बजेट बनाउनुहोस्';

  @override
  String get errorSelectACategory => 'श्रेणी छान्नुहोस्';

  @override
  String get loansTitle => 'ऋणहरू';

  @override
  String get noLoansYet =>
      'अहिलेसम्म कुनै ऋण रेकर्ड गरिएको छैन। यहाँ तपाईंले दिने वा लिने पैसा ट्र्याक गर्नुहोस्।';

  @override
  String get addALoan => 'ऋण थप्नुहोस्';

  @override
  String get moneyLent => 'दिएको पैसा';

  @override
  String get moneyBorrowed => 'लिएको पैसा';

  @override
  String get settled => 'चुक्ता भयो';

  @override
  String dueOn(String date) {
    return 'म्याद $date';
  }

  @override
  String ofAmount(String amount) {
    return '$amount मध्ये';
  }

  @override
  String get addLoan => 'ऋण थप्नुहोस्';

  @override
  String get iLentMoney => 'मैले पैसा दिएँ';

  @override
  String get iBorrowedMoney => 'मैले पैसा लिएँ';

  @override
  String get otherPersonsName => 'अर्को व्यक्तिको नाम';

  @override
  String get payFromAccount => 'यो खाताबाट तिर्नुहोस्';

  @override
  String get receiveIntoAccount => 'यो खातामा प्राप्त गर्नुहोस्';

  @override
  String get loanDate => 'ऋणको मिति';

  @override
  String get dueDateOptional => 'म्याद मिति (वैकल्पिक)';

  @override
  String get saveLoan => 'ऋण सेभ गर्नुहोस्';

  @override
  String get errorSelectAnAccount => 'खाता छान्नुहोस्';

  @override
  String get loanDetailsTitle => 'ऋणको विवरण';

  @override
  String get youLentLabel => 'तपाईंले दिनुभयो';

  @override
  String get youBorrowedLabel => 'तपाईंले लिनुभयो';

  @override
  String repaidAmount(String amount) {
    return 'तिरेको $amount';
  }

  @override
  String get recordRepayment => 'भुक्तानी रेकर्ड गर्नुहोस्';

  @override
  String get repaymentHistory => 'भुक्तानी इतिहास';

  @override
  String couldNotLoadRepayments(String error) {
    return 'भुक्तानीहरू लोड गर्न सकिएन: $error';
  }

  @override
  String get noRepaymentsYet => 'अहिलेसम्म कुनै भुक्तानी छैन।';

  @override
  String get statusActive => 'सक्रिय';

  @override
  String get statusPartiallyRepaid => 'आंशिक रूपमा तिरिएको';

  @override
  String remainingBalanceAmount(String amount) {
    return 'बाँकी रकम: $amount';
  }

  @override
  String get errorExceedsRemainingBalance => 'बाँकी रकमभन्दा बढी हुन सक्दैन';

  @override
  String get saveRepayment => 'भुक्तानी सेभ गर्नुहोस्';

  @override
  String get reportsTitle => 'प्रतिवेदनहरू';

  @override
  String get seeFullReport => 'पूरा प्रतिवेदन हेर्नुहोस्';

  @override
  String get expenseByCategory => 'श्रेणी अनुसार खर्च';

  @override
  String get accountBalances => 'खाताको ब्यालेन्स';

  @override
  String get savingsTrend6Months => 'बचतको प्रवृत्ति (६ महिना)';

  @override
  String get loansSummaryTitle => 'ऋणको सारांश';

  @override
  String get otherCategory => 'अन्य';

  @override
  String get noDataForPeriod => 'यस अवधिको लागि कुनै डाटा छैन।';

  @override
  String get couldNotConfirmSession =>
      'तपाईंको सेसन पुष्टि गर्न सर्भरसम्म पुग्न सकिएन। तपाईंको लगइन अझै सुरक्षित छ -- नेटवर्क जाँच गरेर फेरि प्रयास गर्नुहोस्।';

  @override
  String get notificationsTitle => 'सूचनाहरू';

  @override
  String get noNotificationsYet => 'अहिलेसम्म कुनै सूचना छैन।';

  @override
  String get settingsTitle => 'सेटिङहरू';

  @override
  String get language => 'भाषा';

  @override
  String get languageEnglish => 'English';

  @override
  String get languageNepali => 'नेपाली';

  @override
  String get calendar => 'पात्रो';

  @override
  String get calendarAd => 'ईस्वी (AD)';

  @override
  String get calendarBs => 'विक्रम सम्वत् (BS)';

  @override
  String get selectDate => 'मिति छान्नुहोस्';

  @override
  String get ok => 'ठिक छ';

  @override
  String get theme => 'थिम';

  @override
  String get themeSystemDefault => 'प्रणाली डिफल्ट';

  @override
  String get themeLight => 'लाइट';

  @override
  String get themeDark => 'डार्क';

  @override
  String get logOut => 'लगआउट गर्नुहोस्';

  @override
  String get logOutTitle => 'लगआउट गर्ने हो?';

  @override
  String get deleteAccountAction => 'खाता मेटाउनुहोस्';

  @override
  String get deleteYourAccountTitle => 'आफ्नो खाता मेटाउने हो?';

  @override
  String get deleteYourAccountBody =>
      'यसले तपाईंको खाता र सबै डाटा — खाताहरू, कारोबारहरू, बजेटहरू, र ऋणहरू — सधैंका लागि मेटाउँछ। यो फिर्ता लिन सकिँदैन।';

  @override
  String get detectTransactionsFromNotifications =>
      'सूचनाबाट कारोबार पत्ता लगाउनुहोस्';

  @override
  String get notificationDetectionExplainer =>
      'मेरो पैसाले बैंक/इसेवा/खल्ती सूचनाहरू पढेर कारोबार सुझाव दिन सक्छ -- तपाईंले तल पुष्टि नगरेसम्म केही पनि सेभ हुँदैन।';

  @override
  String get enabled => 'सक्रिय';

  @override
  String get notificationAccessDenied => 'सूचना पहुँच स्वीकृत भएन।';

  @override
  String get detectionSources => 'यी एपहरूबाट सूचना पढ्दै:';

  @override
  String get addBankAppPackageName => 'बैंक एपको प्याकेज नाम थप्नुहोस्';

  @override
  String get reviewDetectedTransactionsTitle =>
      'पत्ता लागेका कारोबारहरू समीक्षा गर्नुहोस्';

  @override
  String get noDetectedTransactionsPending =>
      'समीक्षाका लागि कुनै पत्ता लागेको कारोबार छैन।';

  @override
  String get couldNotParseThisMessage =>
      'यो म्यासेज बुझ्न सकिएन -- तपाईं यसलाई हटाउन सक्नुहुन्छ।';

  @override
  String get dismiss => 'हटाउनुहोस्';

  @override
  String get confirm => 'पुष्टि गर्नुहोस्';

  @override
  String get confirmDetectedTransaction => 'कारोबार पुष्टि गर्नुहोस्';

  @override
  String get confirmDetectedTransfer => 'ट्रान्सफर पुष्टि गर्नुहोस्';

  @override
  String get looksLikeATransfer =>
      'तपाईंका खाताहरू बीचको ट्रान्सफर जस्तो देखिन्छ';

  @override
  String get guestModeTitle => 'तपाईं मेरो पैसा अफलाइन प्रयोग गर्दै हुनुहुन्छ';

  @override
  String get guestModeBody =>
      'तपाईंको डाटा यो डिभाइसमा मात्र सुरक्षित छ। ब्याकअप र खातामा सिंक गर्न साइन इन गर्नुहोस्।';

  @override
  String get signInToSync => 'सिंक गर्न साइन इन गर्नुहोस्';

  @override
  String get guestFeatureLocked =>
      'यो सुविधाका लागि खाता चाहिन्छ। प्रयोग गर्न साइन इन गरेर सिंक गर्नुहोस्।';

  @override
  String get guestSignInHint =>
      'साइन इन गर्दा तपाईंले अतिथिको रूपमा थपेका कुराहरू त्यो खातामा अपलोड हुनेछन्।';

  @override
  String get guestProfileSubtitle => 'अफलाइन अतिथि';

  @override
  String get deleteGuestData => 'अतिथि डाटा मेटाउनुहोस्';

  @override
  String get deleteGuestDataTitle => 'अतिथि डाटा मेटाउने?';

  @override
  String get deleteGuestDataBody =>
      'यसले यो डिभाइसमा सुरक्षित खाता, वर्ग र कारोबारहरू स्थायी रूपमा मेटाउँछ। यो फिर्ता गर्न सकिँदैन।';
}
