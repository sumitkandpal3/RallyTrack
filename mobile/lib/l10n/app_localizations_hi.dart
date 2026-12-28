// ignore: unused_import
import 'package:intl/intl.dart' as intl;
import 'app_localizations.dart';

// ignore_for_file: type=lint

/// The translations for Hindi (`hi`).
class L10nHi extends L10n {
  L10nHi([String locale = 'hi']) : super(locale);

  @override
  String get appTitle => 'RallyTrack';

  @override
  String get appTagline => 'अभियान वाहन रिकॉर्ड';

  @override
  String get loginIdentifier => 'यूज़रनेम या मोबाइल नंबर';

  @override
  String get loginPassword => 'पासवर्ड';

  @override
  String get loginButton => 'लॉग इन करें';

  @override
  String get loginHelp => 'पासवर्ड भूल गए? एडमिन से संपर्क करें।';

  @override
  String get showPassword => 'पासवर्ड दिखाएँ';

  @override
  String get hidePassword => 'पासवर्ड छिपाएँ';

  @override
  String get sessionEnded =>
      'आपका सत्र समाप्त हो गया है। कृपया दोबारा लॉग इन करें।';

  @override
  String get language => 'भाषा';

  @override
  String get navHome => 'होम';

  @override
  String get navMyVehicles => 'मेरे वाहन';

  @override
  String get navProfile => 'प्रोफ़ाइल';

  @override
  String get navDashboard => 'डैशबोर्ड';

  @override
  String get navCampaigns => 'अभियान';

  @override
  String get navVehicles => 'वाहन';

  @override
  String get navManagement => 'प्रबंधन';

  @override
  String greeting(String name) {
    return 'नमस्ते, $name';
  }

  @override
  String get mandalLabel => 'मंडल';

  @override
  String mandalNamed(String name) {
    return 'मंडल: $name';
  }

  @override
  String get campaign => 'अभियान';

  @override
  String get chooseCampaign => 'अभियान चुनें';

  @override
  String get noActiveCampaign => 'कोई सक्रिय अभियान नहीं';

  @override
  String get noActiveCampaignHelp =>
      'जब एडमिन आपके मंडल के लिए अभियान शुरू करेंगे, तब आप वाहन जोड़ सकेंगे।';

  @override
  String get addVehicle => 'वाहन जोड़ें';

  @override
  String get recentEntries => 'हाल की प्रविष्टियाँ';

  @override
  String get noEntries => 'अभी कोई वाहन नहीं';

  @override
  String get noEntriesHelp =>
      'पहला वाहन दर्ज करने के लिए \"वाहन जोड़ें\" दबाएँ।';

  @override
  String get noResults => 'कुछ नहीं मिला';

  @override
  String get statSubmitted => 'दर्ज';

  @override
  String get statVerified => 'सत्यापित';

  @override
  String get statPending => 'लंबित';

  @override
  String get statFlagged => 'जाँच हेतु';

  @override
  String get statRejected => 'अस्वीकृत';

  @override
  String get statMandals => 'भाग ले रहे मंडल';

  @override
  String mandalsOf(int count, int total) {
    return '$total में से $count';
  }

  @override
  String get statusPending => 'लंबित';

  @override
  String get statusFlagged => 'जाँच में';

  @override
  String get statusNeedsCorrection => 'सुधार ज़रूरी';

  @override
  String get statusApproved => 'सत्यापित';

  @override
  String get statusRejected => 'अस्वीकृत';

  @override
  String get filterAll => 'सभी';

  @override
  String get flagDuplicateRegistration =>
      'यह वाहन नंबर इस अभियान में पहले से दर्ज है।';

  @override
  String get flagDuplicatePhoto =>
      'यही फ़ोटो किसी दूसरे वाहन के लिए इस्तेमाल हुई है।';

  @override
  String get flagUnusualRegistration => 'वाहन नंबर का प्रारूप असामान्य है।';

  @override
  String get flagHighPassengerCount =>
      'इस वाहन के लिए यात्रियों की संख्या असामान्य रूप से अधिक है।';

  @override
  String get takePhoto => 'फ़ोटो लें';

  @override
  String get photoHelp =>
      'पूरा वाहन और उसकी नंबर प्लेट साफ़ दिखनी चाहिए। जहाँ तक हो सके, फ़ोटो में लोग न आएँ।';

  @override
  String get retakePhoto => 'दोबारा लें';

  @override
  String get photoCheck =>
      'क्या नंबर प्लेट पढ़ी जा सकती है? नहीं तो दोबारा फ़ोटो लें।';

  @override
  String get photoRequired => 'वाहन की फ़ोटो लें।';

  @override
  String get photoDeleted => 'फ़ोटो हटा दी गई है';

  @override
  String get photoFailed => 'लोड नहीं हुई। फिर कोशिश के लिए दबाएँ।';

  @override
  String get cameraDenied =>
      'कैमरे की अनुमति बंद है। फ़ोन की सेटिंग में कैमरे की अनुमति दें।';

  @override
  String get cameraUnavailable => 'कैमरा नहीं खुल सका।';

  @override
  String get openSettings => 'सेटिंग खोलें';

  @override
  String get registrationNumber => 'वाहन नंबर';

  @override
  String get registrationHint => 'UK04AB1234';

  @override
  String get registrationInvalid => 'सही वाहन नंबर लिखें, जैसे UK04AB1234।';

  @override
  String get vehicleType => 'वाहन का प्रकार';

  @override
  String get vehicleTypeRequired => 'वाहन का प्रकार चुनें।';

  @override
  String get passengers => 'यात्री (वैकल्पिक)';

  @override
  String get passengersHelp => 'पता न हो तो खाली छोड़ दें।';

  @override
  String get passengersInvalid => '1 से 150 तक की संख्या लिखें।';

  @override
  String get remarks => 'टिप्पणी (वैकल्पिक)';

  @override
  String get submitVehicle => 'वाहन दर्ज करें';

  @override
  String uploadingPhoto(int percent) {
    return 'फ़ोटो अपलोड हो रही है… $percent%';
  }

  @override
  String get savingEntry => 'सहेजा जा रहा है…';

  @override
  String get draftKept =>
      'आपकी प्रविष्टि इस फ़ोन में सुरक्षित है। आप इसे दोबारा भेज सकते हैं।';

  @override
  String get draftFound => 'एक वाहन भेजना बाकी है';

  @override
  String get draftContinue => 'जारी रखें';

  @override
  String get discardDraft => 'हटाएँ';

  @override
  String get discardDraftQuestion => 'यह बिना भेजी प्रविष्टि हटाएँ?';

  @override
  String get submittedTitle => 'वाहन दर्ज हो गया';

  @override
  String get submittedFlagged => 'दर्ज हो गया। एडमिन इसकी जाँच करेंगे।';

  @override
  String get addAnother => 'एक और वाहन जोड़ें';

  @override
  String get goHome => 'होम पर जाएँ';

  @override
  String get alreadyReceived =>
      'यह प्रविष्टि पहले की जानकारी के साथ मिल चुकी है। सुधार के लिए इसे खोलें।';

  @override
  String get openEntry => 'प्रविष्टि खोलें';

  @override
  String get correctEntry => 'प्रविष्टि सुधारें';

  @override
  String get sendCorrection => 'सुधार भेजें';

  @override
  String get correctionSent => 'सुधार भेज दिया गया';

  @override
  String get adminNote => 'एडमिन का संदेश';

  @override
  String get vehicleDetails => 'वाहन की जानकारी';

  @override
  String get reportedPassengers => 'बताए गए यात्री';

  @override
  String get notReported => 'नहीं बताया';

  @override
  String get expectedOccupancy => 'अपेक्षित यात्री (अनुमान)';

  @override
  String get submittedBy => 'दर्ज करने वाले';

  @override
  String get submittedAt => 'दर्ज करने का समय';

  @override
  String get remarksLabel => 'टिप्पणी';

  @override
  String get matchesTitle => 'इसी वाहन नंबर की अन्य प्रविष्टियाँ';

  @override
  String get historyTitle => 'इतिहास';

  @override
  String historyBy(String name, String time) {
    return '$name, $time';
  }

  @override
  String get actionSubmitted => 'दर्ज किया';

  @override
  String get actionCorrected => 'सुधारा';

  @override
  String get actionApproved => 'सत्यापित किया';

  @override
  String get actionRejected => 'अस्वीकृत किया';

  @override
  String get actionCorrectionRequested => 'सुधार माँगा';

  @override
  String get actionAutoFlagged =>
      'दूसरी प्रविष्टि सत्यापित होने से डुप्लिकेट चिह्नित';

  @override
  String get approve => 'सत्यापित करें';

  @override
  String get reject => 'अस्वीकृत करें';

  @override
  String get requestCorrection => 'सुधार माँगें';

  @override
  String get reason => 'कारण';

  @override
  String get reasonRequired => 'कारण लिखें।';

  @override
  String approveQuestion(String number) {
    return 'क्या फ़ोटो वाहन नंबर $number से मेल खाती है?';
  }

  @override
  String get approveFlagged =>
      'इस प्रविष्टि पर ध्यान दें। सत्यापित करने से पहले ये बातें जाँचें:';

  @override
  String get correctNumber => 'नंबर या प्रकार सुधारें';

  @override
  String get allCampaigns => 'सभी अभियान';

  @override
  String get attendance => 'उपस्थिति';

  @override
  String get attendanceEstimated => 'अनुमानित';

  @override
  String get attendanceReported => 'मंडल अध्यक्षों द्वारा बताई गई';

  @override
  String get attendanceDefault => 'वाहन के प्रकार से अनुमानित';

  @override
  String get attendanceConfirmed => 'कार्यक्रम में पुष्ट';

  @override
  String get attendanceNotRecorded => 'दर्ज नहीं';

  @override
  String get attendanceNote =>
      'केवल सत्यापित वाहन। अनुमान वास्तविक उपस्थिति का प्रमाण नहीं है।';

  @override
  String get vehiclesByType => 'प्रकार के अनुसार वाहन';

  @override
  String get chartVerified => 'सत्यापित';

  @override
  String get chartOther => 'असत्यापित';

  @override
  String chartValue(int verified, int total) {
    return '$total में से $verified';
  }

  @override
  String get byMandal => 'मंडल के अनुसार';

  @override
  String get noPresident => 'कोई अध्यक्ष नहीं';

  @override
  String estimatedShort(int count) {
    return 'अनुमानित उपस्थिति: $count';
  }

  @override
  String get noCampaigns => 'अभी कोई अभियान नहीं';

  @override
  String get noCampaignsHelp => 'वाहन दर्ज करना शुरू करने के लिए अभियान बनाएँ।';

  @override
  String get newCampaign => 'नया अभियान';

  @override
  String get editCampaign => 'अभियान संपादित करें';

  @override
  String get campaignName => 'अभियान का नाम';

  @override
  String get campaignDate => 'तारीख';

  @override
  String get venue => 'स्थान';

  @override
  String get description => 'विवरण (वैकल्पिक)';

  @override
  String get status => 'स्थिति';

  @override
  String get campaignUpcoming => 'आगामी';

  @override
  String get campaignActive => 'सक्रिय';

  @override
  String get campaignCompleted => 'पूर्ण';

  @override
  String get campaignStatusHelp =>
      'वाहन केवल सक्रिय अभियान में जोड़े जा सकते हैं।';

  @override
  String get assignedMandals => 'चुने गए मंडल';

  @override
  String get selectAll => 'सभी चुनें';

  @override
  String selectedCount(int count) {
    return '$count चुने गए';
  }

  @override
  String get confirmedAttendance => 'पुष्ट उपस्थिति (वैकल्पिक)';

  @override
  String get confirmedAttendanceHelp =>
      'कार्यक्रम के बाद वास्तविक संख्या लिखें।';

  @override
  String campaignSummary(int mandals, int vehicles) {
    return '$mandals मंडल, $vehicles वाहन';
  }

  @override
  String get dataRetention => 'डेटा हटाएँ';

  @override
  String get dataRetentionHelp =>
      'अभियान पूर्ण होने के बाद उपलब्ध। हटाया गया डेटा ऐप में वापस नहीं आ सकता।';

  @override
  String get deletePhotos => 'फ़ोटो हटाएँ';

  @override
  String get deletePhotosQuestion =>
      'इस अभियान की सभी फ़ोटो हमेशा के लिए हटाएँ? वाहन रिकॉर्ड बने रहेंगे।';

  @override
  String get deleteCampaign => 'अभियान हटाएँ';

  @override
  String get deleteCampaignQuestion =>
      'इससे अभियान, उसके वाहन और फ़ोटो हमेशा के लिए हट जाएँगे। पुष्टि के लिए अभियान का नाम लिखें।';

  @override
  String get mandals => 'मंडल';

  @override
  String get presidents => 'मंडल अध्यक्ष';

  @override
  String get vehicleTypes => 'वाहन के प्रकार';

  @override
  String get myAccount => 'मेरा खाता';

  @override
  String get newMandal => 'नया मंडल';

  @override
  String get editMandal => 'मंडल संपादित करें';

  @override
  String get nameEnglish => 'नाम (अंग्रेज़ी में)';

  @override
  String get nameHindi => 'नाम (हिंदी में)';

  @override
  String get nameHindiOptional => 'नाम हिंदी में (वैकल्पिक)';

  @override
  String get newPresident => 'नया मंडल अध्यक्ष';

  @override
  String get editPresident => 'मंडल अध्यक्ष संपादित करें';

  @override
  String get fullName => 'पूरा नाम';

  @override
  String get username => 'यूज़रनेम';

  @override
  String get usernameHelp => '3 से 40 अंग्रेज़ी अक्षर या अंक, पहला अक्षर हो';

  @override
  String get mobileOptional => 'मोबाइल नंबर (वैकल्पिक)';

  @override
  String get mobile => 'मोबाइल नंबर';

  @override
  String get newPassword => 'नया पासवर्ड';

  @override
  String get currentPassword => 'मौजूदा पासवर्ड';

  @override
  String get passwordHelp => 'कम से कम 8 अक्षर';

  @override
  String get resetPassword => 'पासवर्ड बदलें';

  @override
  String get passwordChanged => 'पासवर्ड बदल गया';

  @override
  String get changePassword => 'पासवर्ड बदलें';

  @override
  String get activeLabel => 'सक्रिय';

  @override
  String get inactiveLabel => 'निष्क्रिय';

  @override
  String get activeAccountHelp => 'निष्क्रिय खाते से लॉग इन नहीं हो सकता।';

  @override
  String get newVehicleType => 'वाहन का नया प्रकार';

  @override
  String get editVehicleType => 'वाहन का प्रकार संपादित करें';

  @override
  String get occupancyField => 'अपेक्षित यात्री';

  @override
  String get occupancyHelp =>
      'केवल उपस्थिति के अनुमान के लिए। बदलाव उन अभियानों पर लागू होगा जो पूर्ण नहीं हुए हैं।';

  @override
  String occupancyValue(int count) {
    return 'अपेक्षित यात्री: $count';
  }

  @override
  String get search => 'खोजें';

  @override
  String get searchVehicle => 'वाहन नंबर खोजें';

  @override
  String get save => 'सहेजें';

  @override
  String get saved => 'सहेजा गया';

  @override
  String get cancel => 'रद्द करें';

  @override
  String get delete => 'हटाएँ';

  @override
  String get retry => 'फिर कोशिश करें';

  @override
  String get logout => 'लॉग आउट';

  @override
  String get logoutQuestion => 'इस फ़ोन से लॉग आउट करें?';

  @override
  String get requiredField => 'यह ज़रूरी है।';

  @override
  String get errorNetwork =>
      'कनेक्शन नहीं है। इंटरनेट जाँचें और फिर कोशिश करें।';

  @override
  String get errorServer => 'कुछ गड़बड़ हुई। कृपया फिर कोशिश करें।';

  @override
  String get errorInvalid => 'कुछ जानकारी अधूरी या गलत है।';

  @override
  String get errorCredentials => 'यूज़रनेम या पासवर्ड सही नहीं है।';

  @override
  String get errorAccountDisabled =>
      'यह खाता सक्रिय नहीं है। एडमिन से संपर्क करें।';

  @override
  String get errorRateLimited =>
      'बहुत अधिक प्रयास हुए। कुछ मिनट रुककर फिर कोशिश करें।';

  @override
  String get errorForbidden => 'आपको इसकी अनुमति नहीं है।';

  @override
  String get errorNotFound => 'यह रिकॉर्ड नहीं मिला।';

  @override
  String get errorCampaignClosed => 'यह अभियान आपके मंडल के लिए खुला नहीं है।';

  @override
  String get errorPhoto => 'यह फ़ोटो इस्तेमाल नहीं हो सकती। दोबारा लें।';

  @override
  String get errorStale =>
      'यह प्रविष्टि बदल गई है। नई जानकारी देखकर फिर कोशिश करें।';

  @override
  String get errorReviewed => 'इस प्रविष्टि की समीक्षा हो चुकी है।';

  @override
  String get errorAlreadyApproved =>
      'यह वाहन इस अभियान में पहले ही सत्यापित है। पहले दूसरी प्रविष्टि अस्वीकृत करें।';

  @override
  String get errorNotAllowedNow => 'यह अभी संभव नहीं है।';

  @override
  String get errorCampaignNotActive =>
      'सुधार केवल सक्रिय अभियान में माँगा जा सकता है।';

  @override
  String get errorCampaignNotCompleted => 'पहले अभियान को पूर्ण करें।';

  @override
  String get errorNameMismatch => 'नाम मेल नहीं खाता।';

  @override
  String get errorMandalExists => 'इस नाम का मंडल पहले से है।';

  @override
  String get errorMandalUnavailable => 'सक्रिय मंडल चुनें।';

  @override
  String get errorMandalHasPresident =>
      'इस मंडल में पहले से एक सक्रिय अध्यक्ष हैं।';

  @override
  String get errorUsernameTaken => 'यह यूज़रनेम पहले से इस्तेमाल में है।';

  @override
  String get errorMobileTaken => 'यह मोबाइल नंबर पहले से इस्तेमाल में है।';

  @override
  String get errorMobileInvalid => 'सही 10 अंकों का मोबाइल नंबर लिखें।';

  @override
  String get errorTypeExists => 'वाहन का यह प्रकार पहले से है।';

  @override
  String get errorTypeUnavailable =>
      'वाहन का यह प्रकार अब उपलब्ध नहीं है। दूसरा चुनें।';

  @override
  String get errorWrongPassword => 'मौजूदा पासवर्ड सही नहीं है।';

  @override
  String get flagLocationMissing => 'फ़ोटो के साथ लोकेशन दर्ज नहीं हुई।';

  @override
  String get flagLocationUnreliable => 'दर्ज की गई लोकेशन सटीक नहीं हो सकती।';

  @override
  String get flagMockLocation =>
      'फ़ोन के अनुसार किसी ऐप ने नकली लोकेशन दी हो सकती है।';

  @override
  String get flagCaptureTimeGap =>
      'फ़ोटो लेने और दर्ज करने के समय में बड़ा अंतर है।';

  @override
  String get photoWarning => 'जगह या समय जाँचें';

  @override
  String get photoEvidence => 'फ़ोटो का समय और लोकेशन';

  @override
  String get capturedAt => 'फ़ोटो लेने का समय (फ़ोन के अनुसार)';

  @override
  String get photoSubmittedAt => 'फ़ोटो दर्ज होने का समय (सर्वर के अनुसार)';

  @override
  String get timeDifference => 'दोनों के बीच का अंतर';

  @override
  String duration(int hours, int minutes) {
    return '$hours घंटे $minutes मिनट';
  }

  @override
  String get capturedLocation => 'लोकेशन';

  @override
  String get capturedAddress => 'पता';

  @override
  String get coordinates => 'अक्षांश, देशांतर';

  @override
  String get locationAccuracy => 'लोकेशन की सटीकता';

  @override
  String accuracyWithin(int metres) {
    return '$metres मीटर के भीतर';
  }

  @override
  String get accuracyUnknown => 'सटीकता पता नहीं';

  @override
  String get viewOnMap => 'मैप पर देखें';

  @override
  String get mapFailed => 'मैप नहीं खुल सका।';

  @override
  String get evidenceNote =>
      'फ़ोटो लेने का समय और लोकेशन फ़ोन से मिलते हैं। ये जाँच में मदद करते हैं, पक्का सबूत नहीं हैं।';

  @override
  String get locating => 'लोकेशन ली जा रही है…';

  @override
  String get locationNotRecorded => 'दर्ज नहीं';

  @override
  String get locationDenied =>
      'लोकेशन की अनुमति बंद है। फ़ोटो की जगह दर्ज करने के लिए अनुमति दें।';

  @override
  String get locationOff =>
      'इस फ़ोन में लोकेशन बंद है। इसे चालू करके फिर कोशिश करें।';

  @override
  String get locationUnavailable =>
      'लोकेशन नहीं मिली। खुली जगह में जाकर फिर कोशिश करें।';

  @override
  String get locationRough =>
      'लोकेशन सटीक नहीं है। खुली जगह में जाकर फिर कोशिश करें। फिर भी न हो तो फ़ोन की सेटिंग में सटीक लोकेशन की अनुमति दें।';

  @override
  String get locationMocked =>
      'फ़ोन के अनुसार कोई ऐप इसकी लोकेशन दे रहा है। उस ऐप को बंद करके फिर कोशिश करें।';

  @override
  String get locationExpired =>
      'इस फ़ोटो की लोकेशन दर्ज करने का समय निकल गया है। इसके लिए दोबारा फ़ोटो लें।';

  @override
  String get locationRetry => 'लोकेशन लें';

  @override
  String get submitWithoutLocation =>
      'इस फ़ोटो की लोकेशन दर्ज नहीं हुई है। अभी भेजने पर एडमिन इस एंट्री की जाँच करेंगे।';

  @override
  String get submitAnyway => 'फिर भी भेजें';
}
