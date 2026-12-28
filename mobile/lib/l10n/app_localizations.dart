import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:intl/intl.dart' as intl;

import 'app_localizations_en.dart';
import 'app_localizations_hi.dart';

// ignore_for_file: type=lint

/// Callers can lookup localized strings with an instance of L10n
/// returned by `L10n.of(context)`.
///
/// Applications need to include `L10n.delegate()` in their app's
/// `localizationDelegates` list, and the locales they support in the app's
/// `supportedLocales` list. For example:
///
/// ```dart
/// import 'l10n/app_localizations.dart';
///
/// return MaterialApp(
///   localizationsDelegates: L10n.localizationsDelegates,
///   supportedLocales: L10n.supportedLocales,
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
/// be consistent with the languages listed in the L10n.supportedLocales
/// property.
abstract class L10n {
  L10n(String locale)
    : localeName = intl.Intl.canonicalizedLocale(locale.toString());

  final String localeName;

  static L10n of(BuildContext context) {
    return Localizations.of<L10n>(context, L10n)!;
  }

  static const LocalizationsDelegate<L10n> delegate = _L10nDelegate();

  /// A list of this localizations delegate along with the default localizations
  /// delegates.
  ///
  /// Returns a list of localizations delegates containing this delegate along with
  /// GlobalMaterialLocalizations.delegate, GlobalCupertinoLocalizations.delegate,
  /// and GlobalWidgetsLocalizations.delegate.
  ///
  /// Additional delegates can be added by appending to this list in
  /// MaterialApp. This list does not have to be used at all if a custom list
  /// of delegates is preferred or required.
  static const List<LocalizationsDelegate<dynamic>> localizationsDelegates =
      <LocalizationsDelegate<dynamic>>[
        delegate,
        GlobalMaterialLocalizations.delegate,
        GlobalCupertinoLocalizations.delegate,
        GlobalWidgetsLocalizations.delegate,
      ];

  /// A list of this localizations delegate's supported locales.
  static const List<Locale> supportedLocales = <Locale>[
    Locale('en'),
    Locale('hi'),
  ];

  /// No description provided for @appTitle.
  ///
  /// In en, this message translates to:
  /// **'RallyTrack'**
  String get appTitle;

  /// No description provided for @appTagline.
  ///
  /// In en, this message translates to:
  /// **'Campaign vehicle records'**
  String get appTagline;

  /// No description provided for @loginIdentifier.
  ///
  /// In en, this message translates to:
  /// **'Username or mobile number'**
  String get loginIdentifier;

  /// No description provided for @loginPassword.
  ///
  /// In en, this message translates to:
  /// **'Password'**
  String get loginPassword;

  /// No description provided for @loginButton.
  ///
  /// In en, this message translates to:
  /// **'Log in'**
  String get loginButton;

  /// No description provided for @loginHelp.
  ///
  /// In en, this message translates to:
  /// **'Forgot your password? Ask the administrator.'**
  String get loginHelp;

  /// No description provided for @showPassword.
  ///
  /// In en, this message translates to:
  /// **'Show password'**
  String get showPassword;

  /// No description provided for @hidePassword.
  ///
  /// In en, this message translates to:
  /// **'Hide password'**
  String get hidePassword;

  /// No description provided for @sessionEnded.
  ///
  /// In en, this message translates to:
  /// **'Your session has ended. Please log in again.'**
  String get sessionEnded;

  /// No description provided for @language.
  ///
  /// In en, this message translates to:
  /// **'Language'**
  String get language;

  /// No description provided for @navHome.
  ///
  /// In en, this message translates to:
  /// **'Home'**
  String get navHome;

  /// No description provided for @navMyVehicles.
  ///
  /// In en, this message translates to:
  /// **'My Vehicles'**
  String get navMyVehicles;

  /// No description provided for @navProfile.
  ///
  /// In en, this message translates to:
  /// **'Profile'**
  String get navProfile;

  /// No description provided for @navDashboard.
  ///
  /// In en, this message translates to:
  /// **'Dashboard'**
  String get navDashboard;

  /// No description provided for @navCampaigns.
  ///
  /// In en, this message translates to:
  /// **'Campaigns'**
  String get navCampaigns;

  /// No description provided for @navVehicles.
  ///
  /// In en, this message translates to:
  /// **'Vehicles'**
  String get navVehicles;

  /// No description provided for @navManagement.
  ///
  /// In en, this message translates to:
  /// **'Management'**
  String get navManagement;

  /// No description provided for @greeting.
  ///
  /// In en, this message translates to:
  /// **'Namaste, {name}'**
  String greeting(String name);

  /// No description provided for @mandalLabel.
  ///
  /// In en, this message translates to:
  /// **'Mandal'**
  String get mandalLabel;

  /// No description provided for @mandalNamed.
  ///
  /// In en, this message translates to:
  /// **'Mandal: {name}'**
  String mandalNamed(String name);

  /// No description provided for @campaign.
  ///
  /// In en, this message translates to:
  /// **'Campaign'**
  String get campaign;

  /// No description provided for @chooseCampaign.
  ///
  /// In en, this message translates to:
  /// **'Choose campaign'**
  String get chooseCampaign;

  /// No description provided for @noActiveCampaign.
  ///
  /// In en, this message translates to:
  /// **'No active campaign'**
  String get noActiveCampaign;

  /// No description provided for @noActiveCampaignHelp.
  ///
  /// In en, this message translates to:
  /// **'You can add vehicles once the administrator starts a campaign for your mandal.'**
  String get noActiveCampaignHelp;

  /// No description provided for @addVehicle.
  ///
  /// In en, this message translates to:
  /// **'Add Vehicle'**
  String get addVehicle;

  /// No description provided for @recentEntries.
  ///
  /// In en, this message translates to:
  /// **'Recent entries'**
  String get recentEntries;

  /// No description provided for @noEntries.
  ///
  /// In en, this message translates to:
  /// **'No vehicles yet'**
  String get noEntries;

  /// No description provided for @noEntriesHelp.
  ///
  /// In en, this message translates to:
  /// **'Tap Add Vehicle to register the first one.'**
  String get noEntriesHelp;

  /// No description provided for @noResults.
  ///
  /// In en, this message translates to:
  /// **'Nothing found'**
  String get noResults;

  /// No description provided for @statSubmitted.
  ///
  /// In en, this message translates to:
  /// **'Submitted'**
  String get statSubmitted;

  /// No description provided for @statVerified.
  ///
  /// In en, this message translates to:
  /// **'Verified'**
  String get statVerified;

  /// No description provided for @statPending.
  ///
  /// In en, this message translates to:
  /// **'Pending'**
  String get statPending;

  /// No description provided for @statFlagged.
  ///
  /// In en, this message translates to:
  /// **'To check'**
  String get statFlagged;

  /// No description provided for @statRejected.
  ///
  /// In en, this message translates to:
  /// **'Rejected'**
  String get statRejected;

  /// No description provided for @statMandals.
  ///
  /// In en, this message translates to:
  /// **'Mandals taking part'**
  String get statMandals;

  /// No description provided for @mandalsOf.
  ///
  /// In en, this message translates to:
  /// **'{count} of {total}'**
  String mandalsOf(int count, int total);

  /// No description provided for @statusPending.
  ///
  /// In en, this message translates to:
  /// **'Pending'**
  String get statusPending;

  /// No description provided for @statusFlagged.
  ///
  /// In en, this message translates to:
  /// **'Under check'**
  String get statusFlagged;

  /// No description provided for @statusNeedsCorrection.
  ///
  /// In en, this message translates to:
  /// **'Correction needed'**
  String get statusNeedsCorrection;

  /// No description provided for @statusApproved.
  ///
  /// In en, this message translates to:
  /// **'Verified'**
  String get statusApproved;

  /// No description provided for @statusRejected.
  ///
  /// In en, this message translates to:
  /// **'Rejected'**
  String get statusRejected;

  /// No description provided for @filterAll.
  ///
  /// In en, this message translates to:
  /// **'All'**
  String get filterAll;

  /// No description provided for @flagDuplicateRegistration.
  ///
  /// In en, this message translates to:
  /// **'This vehicle number is already registered in this campaign.'**
  String get flagDuplicateRegistration;

  /// No description provided for @flagDuplicatePhoto.
  ///
  /// In en, this message translates to:
  /// **'The same photograph was used for another vehicle.'**
  String get flagDuplicatePhoto;

  /// No description provided for @flagUnusualRegistration.
  ///
  /// In en, this message translates to:
  /// **'The vehicle number has an unusual format.'**
  String get flagUnusualRegistration;

  /// No description provided for @flagHighPassengerCount.
  ///
  /// In en, this message translates to:
  /// **'The passenger count is unusually high for this vehicle.'**
  String get flagHighPassengerCount;

  /// No description provided for @takePhoto.
  ///
  /// In en, this message translates to:
  /// **'Take photograph'**
  String get takePhoto;

  /// No description provided for @photoHelp.
  ///
  /// In en, this message translates to:
  /// **'The whole vehicle and its number plate must be clearly visible. Keep people out of the photograph where possible.'**
  String get photoHelp;

  /// No description provided for @retakePhoto.
  ///
  /// In en, this message translates to:
  /// **'Retake'**
  String get retakePhoto;

  /// No description provided for @photoCheck.
  ///
  /// In en, this message translates to:
  /// **'Is the number plate readable? If not, retake the photograph.'**
  String get photoCheck;

  /// No description provided for @photoRequired.
  ///
  /// In en, this message translates to:
  /// **'Take a photograph of the vehicle.'**
  String get photoRequired;

  /// No description provided for @photoDeleted.
  ///
  /// In en, this message translates to:
  /// **'Photograph deleted'**
  String get photoDeleted;

  /// No description provided for @photoFailed.
  ///
  /// In en, this message translates to:
  /// **'Could not load. Tap to retry.'**
  String get photoFailed;

  /// No description provided for @cameraDenied.
  ///
  /// In en, this message translates to:
  /// **'Camera permission is off. Allow camera access in the phone settings.'**
  String get cameraDenied;

  /// No description provided for @cameraUnavailable.
  ///
  /// In en, this message translates to:
  /// **'The camera could not be opened.'**
  String get cameraUnavailable;

  /// No description provided for @openSettings.
  ///
  /// In en, this message translates to:
  /// **'Open settings'**
  String get openSettings;

  /// No description provided for @registrationNumber.
  ///
  /// In en, this message translates to:
  /// **'Vehicle number'**
  String get registrationNumber;

  /// No description provided for @registrationHint.
  ///
  /// In en, this message translates to:
  /// **'UK04AB1234'**
  String get registrationHint;

  /// No description provided for @registrationInvalid.
  ///
  /// In en, this message translates to:
  /// **'Enter a valid vehicle number, such as UK04AB1234.'**
  String get registrationInvalid;

  /// No description provided for @vehicleType.
  ///
  /// In en, this message translates to:
  /// **'Vehicle type'**
  String get vehicleType;

  /// No description provided for @vehicleTypeRequired.
  ///
  /// In en, this message translates to:
  /// **'Choose the vehicle type.'**
  String get vehicleTypeRequired;

  /// No description provided for @passengers.
  ///
  /// In en, this message translates to:
  /// **'Passengers (optional)'**
  String get passengers;

  /// No description provided for @passengersHelp.
  ///
  /// In en, this message translates to:
  /// **'Leave empty if you do not know.'**
  String get passengersHelp;

  /// No description provided for @passengersInvalid.
  ///
  /// In en, this message translates to:
  /// **'Enter a number from 1 to 150.'**
  String get passengersInvalid;

  /// No description provided for @remarks.
  ///
  /// In en, this message translates to:
  /// **'Remarks (optional)'**
  String get remarks;

  /// No description provided for @submitVehicle.
  ///
  /// In en, this message translates to:
  /// **'Submit vehicle'**
  String get submitVehicle;

  /// No description provided for @uploadingPhoto.
  ///
  /// In en, this message translates to:
  /// **'Uploading photograph… {percent}%'**
  String uploadingPhoto(int percent);

  /// No description provided for @savingEntry.
  ///
  /// In en, this message translates to:
  /// **'Saving…'**
  String get savingEntry;

  /// No description provided for @draftKept.
  ///
  /// In en, this message translates to:
  /// **'Your entry is saved on this phone. You can submit it again.'**
  String get draftKept;

  /// No description provided for @draftFound.
  ///
  /// In en, this message translates to:
  /// **'You have an unsent vehicle'**
  String get draftFound;

  /// No description provided for @draftContinue.
  ///
  /// In en, this message translates to:
  /// **'Continue'**
  String get draftContinue;

  /// No description provided for @discardDraft.
  ///
  /// In en, this message translates to:
  /// **'Discard'**
  String get discardDraft;

  /// No description provided for @discardDraftQuestion.
  ///
  /// In en, this message translates to:
  /// **'Discard this unsent entry?'**
  String get discardDraftQuestion;

  /// No description provided for @submittedTitle.
  ///
  /// In en, this message translates to:
  /// **'Vehicle submitted'**
  String get submittedTitle;

  /// No description provided for @submittedFlagged.
  ///
  /// In en, this message translates to:
  /// **'Submitted. The administrator will check it.'**
  String get submittedFlagged;

  /// No description provided for @addAnother.
  ///
  /// In en, this message translates to:
  /// **'Add Another Vehicle'**
  String get addAnother;

  /// No description provided for @goHome.
  ///
  /// In en, this message translates to:
  /// **'Go to Home'**
  String get goHome;

  /// No description provided for @alreadyReceived.
  ///
  /// In en, this message translates to:
  /// **'This entry was already received with earlier details. Open it to make corrections.'**
  String get alreadyReceived;

  /// No description provided for @openEntry.
  ///
  /// In en, this message translates to:
  /// **'Open entry'**
  String get openEntry;

  /// No description provided for @correctEntry.
  ///
  /// In en, this message translates to:
  /// **'Correct entry'**
  String get correctEntry;

  /// No description provided for @sendCorrection.
  ///
  /// In en, this message translates to:
  /// **'Send correction'**
  String get sendCorrection;

  /// No description provided for @correctionSent.
  ///
  /// In en, this message translates to:
  /// **'Correction sent'**
  String get correctionSent;

  /// No description provided for @adminNote.
  ///
  /// In en, this message translates to:
  /// **'Message from the administrator'**
  String get adminNote;

  /// No description provided for @vehicleDetails.
  ///
  /// In en, this message translates to:
  /// **'Vehicle details'**
  String get vehicleDetails;

  /// No description provided for @reportedPassengers.
  ///
  /// In en, this message translates to:
  /// **'Reported passengers'**
  String get reportedPassengers;

  /// No description provided for @notReported.
  ///
  /// In en, this message translates to:
  /// **'Not reported'**
  String get notReported;

  /// No description provided for @expectedOccupancy.
  ///
  /// In en, this message translates to:
  /// **'Expected occupancy (estimate)'**
  String get expectedOccupancy;

  /// No description provided for @submittedBy.
  ///
  /// In en, this message translates to:
  /// **'Submitted by'**
  String get submittedBy;

  /// No description provided for @submittedAt.
  ///
  /// In en, this message translates to:
  /// **'Submitted at'**
  String get submittedAt;

  /// No description provided for @remarksLabel.
  ///
  /// In en, this message translates to:
  /// **'Remarks'**
  String get remarksLabel;

  /// No description provided for @matchesTitle.
  ///
  /// In en, this message translates to:
  /// **'Other entries with this vehicle number'**
  String get matchesTitle;

  /// No description provided for @historyTitle.
  ///
  /// In en, this message translates to:
  /// **'History'**
  String get historyTitle;

  /// No description provided for @historyBy.
  ///
  /// In en, this message translates to:
  /// **'{name}, {time}'**
  String historyBy(String name, String time);

  /// No description provided for @actionSubmitted.
  ///
  /// In en, this message translates to:
  /// **'Submitted'**
  String get actionSubmitted;

  /// No description provided for @actionCorrected.
  ///
  /// In en, this message translates to:
  /// **'Corrected'**
  String get actionCorrected;

  /// No description provided for @actionApproved.
  ///
  /// In en, this message translates to:
  /// **'Approved'**
  String get actionApproved;

  /// No description provided for @actionRejected.
  ///
  /// In en, this message translates to:
  /// **'Rejected'**
  String get actionRejected;

  /// No description provided for @actionCorrectionRequested.
  ///
  /// In en, this message translates to:
  /// **'Correction requested'**
  String get actionCorrectionRequested;

  /// No description provided for @actionAutoFlagged.
  ///
  /// In en, this message translates to:
  /// **'Marked as duplicate because another entry was approved'**
  String get actionAutoFlagged;

  /// No description provided for @approve.
  ///
  /// In en, this message translates to:
  /// **'Approve'**
  String get approve;

  /// No description provided for @reject.
  ///
  /// In en, this message translates to:
  /// **'Reject'**
  String get reject;

  /// No description provided for @requestCorrection.
  ///
  /// In en, this message translates to:
  /// **'Ask for correction'**
  String get requestCorrection;

  /// No description provided for @reason.
  ///
  /// In en, this message translates to:
  /// **'Reason'**
  String get reason;

  /// No description provided for @reasonRequired.
  ///
  /// In en, this message translates to:
  /// **'Write a reason.'**
  String get reasonRequired;

  /// No description provided for @approveQuestion.
  ///
  /// In en, this message translates to:
  /// **'Does the photograph match vehicle number {number}?'**
  String approveQuestion(String number);

  /// No description provided for @approveFlagged.
  ///
  /// In en, this message translates to:
  /// **'This entry needs attention. Check these points before approving:'**
  String get approveFlagged;

  /// No description provided for @correctNumber.
  ///
  /// In en, this message translates to:
  /// **'Correct number or type'**
  String get correctNumber;

  /// No description provided for @allCampaigns.
  ///
  /// In en, this message translates to:
  /// **'All campaigns'**
  String get allCampaigns;

  /// No description provided for @attendance.
  ///
  /// In en, this message translates to:
  /// **'Attendance'**
  String get attendance;

  /// No description provided for @attendanceEstimated.
  ///
  /// In en, this message translates to:
  /// **'Estimated'**
  String get attendanceEstimated;

  /// No description provided for @attendanceReported.
  ///
  /// In en, this message translates to:
  /// **'Reported by mandal presidents'**
  String get attendanceReported;

  /// No description provided for @attendanceDefault.
  ///
  /// In en, this message translates to:
  /// **'Estimated from vehicle type'**
  String get attendanceDefault;

  /// No description provided for @attendanceConfirmed.
  ///
  /// In en, this message translates to:
  /// **'Confirmed at the event'**
  String get attendanceConfirmed;

  /// No description provided for @attendanceNotRecorded.
  ///
  /// In en, this message translates to:
  /// **'Not recorded'**
  String get attendanceNotRecorded;

  /// No description provided for @attendanceNote.
  ///
  /// In en, this message translates to:
  /// **'Verified vehicles only. An estimate is not proof of actual attendance.'**
  String get attendanceNote;

  /// No description provided for @vehiclesByType.
  ///
  /// In en, this message translates to:
  /// **'Vehicles by type'**
  String get vehiclesByType;

  /// No description provided for @chartVerified.
  ///
  /// In en, this message translates to:
  /// **'Verified'**
  String get chartVerified;

  /// No description provided for @chartOther.
  ///
  /// In en, this message translates to:
  /// **'Not verified'**
  String get chartOther;

  /// No description provided for @chartValue.
  ///
  /// In en, this message translates to:
  /// **'{verified} of {total}'**
  String chartValue(int verified, int total);

  /// No description provided for @byMandal.
  ///
  /// In en, this message translates to:
  /// **'By mandal'**
  String get byMandal;

  /// No description provided for @noPresident.
  ///
  /// In en, this message translates to:
  /// **'No president'**
  String get noPresident;

  /// No description provided for @estimatedShort.
  ///
  /// In en, this message translates to:
  /// **'Estimated attendance: {count}'**
  String estimatedShort(int count);

  /// No description provided for @noCampaigns.
  ///
  /// In en, this message translates to:
  /// **'No campaigns yet'**
  String get noCampaigns;

  /// No description provided for @noCampaignsHelp.
  ///
  /// In en, this message translates to:
  /// **'Create a campaign to start collecting vehicles.'**
  String get noCampaignsHelp;

  /// No description provided for @newCampaign.
  ///
  /// In en, this message translates to:
  /// **'New campaign'**
  String get newCampaign;

  /// No description provided for @editCampaign.
  ///
  /// In en, this message translates to:
  /// **'Edit campaign'**
  String get editCampaign;

  /// No description provided for @campaignName.
  ///
  /// In en, this message translates to:
  /// **'Campaign name'**
  String get campaignName;

  /// No description provided for @campaignDate.
  ///
  /// In en, this message translates to:
  /// **'Date'**
  String get campaignDate;

  /// No description provided for @venue.
  ///
  /// In en, this message translates to:
  /// **'Venue'**
  String get venue;

  /// No description provided for @description.
  ///
  /// In en, this message translates to:
  /// **'Description (optional)'**
  String get description;

  /// No description provided for @status.
  ///
  /// In en, this message translates to:
  /// **'Status'**
  String get status;

  /// No description provided for @campaignUpcoming.
  ///
  /// In en, this message translates to:
  /// **'Upcoming'**
  String get campaignUpcoming;

  /// No description provided for @campaignActive.
  ///
  /// In en, this message translates to:
  /// **'Active'**
  String get campaignActive;

  /// No description provided for @campaignCompleted.
  ///
  /// In en, this message translates to:
  /// **'Completed'**
  String get campaignCompleted;

  /// No description provided for @campaignStatusHelp.
  ///
  /// In en, this message translates to:
  /// **'Vehicles can be added only while a campaign is active.'**
  String get campaignStatusHelp;

  /// No description provided for @assignedMandals.
  ///
  /// In en, this message translates to:
  /// **'Assigned mandals'**
  String get assignedMandals;

  /// No description provided for @selectAll.
  ///
  /// In en, this message translates to:
  /// **'Select all'**
  String get selectAll;

  /// No description provided for @selectedCount.
  ///
  /// In en, this message translates to:
  /// **'{count} selected'**
  String selectedCount(int count);

  /// No description provided for @confirmedAttendance.
  ///
  /// In en, this message translates to:
  /// **'Confirmed attendance (optional)'**
  String get confirmedAttendance;

  /// No description provided for @confirmedAttendanceHelp.
  ///
  /// In en, this message translates to:
  /// **'Enter the actual count after the event.'**
  String get confirmedAttendanceHelp;

  /// No description provided for @campaignSummary.
  ///
  /// In en, this message translates to:
  /// **'{mandals} mandals, {vehicles} vehicles'**
  String campaignSummary(int mandals, int vehicles);

  /// No description provided for @dataRetention.
  ///
  /// In en, this message translates to:
  /// **'Delete data'**
  String get dataRetention;

  /// No description provided for @dataRetentionHelp.
  ///
  /// In en, this message translates to:
  /// **'Available after the campaign is completed. Deleted data cannot be recovered in the app.'**
  String get dataRetentionHelp;

  /// No description provided for @deletePhotos.
  ///
  /// In en, this message translates to:
  /// **'Delete photographs'**
  String get deletePhotos;

  /// No description provided for @deletePhotosQuestion.
  ///
  /// In en, this message translates to:
  /// **'Permanently delete all photographs of this campaign? Vehicle records will remain.'**
  String get deletePhotosQuestion;

  /// No description provided for @deleteCampaign.
  ///
  /// In en, this message translates to:
  /// **'Delete campaign'**
  String get deleteCampaign;

  /// No description provided for @deleteCampaignQuestion.
  ///
  /// In en, this message translates to:
  /// **'This permanently deletes the campaign, its vehicles and photographs. Type the campaign name to confirm.'**
  String get deleteCampaignQuestion;

  /// No description provided for @mandals.
  ///
  /// In en, this message translates to:
  /// **'Mandals'**
  String get mandals;

  /// No description provided for @presidents.
  ///
  /// In en, this message translates to:
  /// **'Mandal presidents'**
  String get presidents;

  /// No description provided for @vehicleTypes.
  ///
  /// In en, this message translates to:
  /// **'Vehicle types'**
  String get vehicleTypes;

  /// No description provided for @myAccount.
  ///
  /// In en, this message translates to:
  /// **'My account'**
  String get myAccount;

  /// No description provided for @newMandal.
  ///
  /// In en, this message translates to:
  /// **'New mandal'**
  String get newMandal;

  /// No description provided for @editMandal.
  ///
  /// In en, this message translates to:
  /// **'Edit mandal'**
  String get editMandal;

  /// No description provided for @nameEnglish.
  ///
  /// In en, this message translates to:
  /// **'Name in English'**
  String get nameEnglish;

  /// No description provided for @nameHindi.
  ///
  /// In en, this message translates to:
  /// **'Name in Hindi'**
  String get nameHindi;

  /// No description provided for @nameHindiOptional.
  ///
  /// In en, this message translates to:
  /// **'Name in Hindi (optional)'**
  String get nameHindiOptional;

  /// No description provided for @newPresident.
  ///
  /// In en, this message translates to:
  /// **'New mandal president'**
  String get newPresident;

  /// No description provided for @editPresident.
  ///
  /// In en, this message translates to:
  /// **'Edit mandal president'**
  String get editPresident;

  /// No description provided for @fullName.
  ///
  /// In en, this message translates to:
  /// **'Full name'**
  String get fullName;

  /// No description provided for @username.
  ///
  /// In en, this message translates to:
  /// **'Username'**
  String get username;

  /// No description provided for @usernameHelp.
  ///
  /// In en, this message translates to:
  /// **'3 to 40 English letters or numbers, starting with a letter'**
  String get usernameHelp;

  /// No description provided for @mobileOptional.
  ///
  /// In en, this message translates to:
  /// **'Mobile number (optional)'**
  String get mobileOptional;

  /// No description provided for @mobile.
  ///
  /// In en, this message translates to:
  /// **'Mobile number'**
  String get mobile;

  /// No description provided for @newPassword.
  ///
  /// In en, this message translates to:
  /// **'New password'**
  String get newPassword;

  /// No description provided for @currentPassword.
  ///
  /// In en, this message translates to:
  /// **'Current password'**
  String get currentPassword;

  /// No description provided for @passwordHelp.
  ///
  /// In en, this message translates to:
  /// **'At least 8 characters'**
  String get passwordHelp;

  /// No description provided for @resetPassword.
  ///
  /// In en, this message translates to:
  /// **'Reset password'**
  String get resetPassword;

  /// No description provided for @passwordChanged.
  ///
  /// In en, this message translates to:
  /// **'Password changed'**
  String get passwordChanged;

  /// No description provided for @changePassword.
  ///
  /// In en, this message translates to:
  /// **'Change password'**
  String get changePassword;

  /// No description provided for @activeLabel.
  ///
  /// In en, this message translates to:
  /// **'Active'**
  String get activeLabel;

  /// No description provided for @inactiveLabel.
  ///
  /// In en, this message translates to:
  /// **'Inactive'**
  String get inactiveLabel;

  /// No description provided for @activeAccountHelp.
  ///
  /// In en, this message translates to:
  /// **'An inactive account cannot log in.'**
  String get activeAccountHelp;

  /// No description provided for @newVehicleType.
  ///
  /// In en, this message translates to:
  /// **'New vehicle type'**
  String get newVehicleType;

  /// No description provided for @editVehicleType.
  ///
  /// In en, this message translates to:
  /// **'Edit vehicle type'**
  String get editVehicleType;

  /// No description provided for @occupancyField.
  ///
  /// In en, this message translates to:
  /// **'Expected passengers'**
  String get occupancyField;

  /// No description provided for @occupancyHelp.
  ///
  /// In en, this message translates to:
  /// **'Used only to estimate attendance. A change applies to campaigns that are not completed.'**
  String get occupancyHelp;

  /// No description provided for @occupancyValue.
  ///
  /// In en, this message translates to:
  /// **'Expected passengers: {count}'**
  String occupancyValue(int count);

  /// No description provided for @search.
  ///
  /// In en, this message translates to:
  /// **'Search'**
  String get search;

  /// No description provided for @searchVehicle.
  ///
  /// In en, this message translates to:
  /// **'Search vehicle number'**
  String get searchVehicle;

  /// No description provided for @save.
  ///
  /// In en, this message translates to:
  /// **'Save'**
  String get save;

  /// No description provided for @saved.
  ///
  /// In en, this message translates to:
  /// **'Saved'**
  String get saved;

  /// No description provided for @cancel.
  ///
  /// In en, this message translates to:
  /// **'Cancel'**
  String get cancel;

  /// No description provided for @delete.
  ///
  /// In en, this message translates to:
  /// **'Delete'**
  String get delete;

  /// No description provided for @retry.
  ///
  /// In en, this message translates to:
  /// **'Try again'**
  String get retry;

  /// No description provided for @logout.
  ///
  /// In en, this message translates to:
  /// **'Log out'**
  String get logout;

  /// No description provided for @logoutQuestion.
  ///
  /// In en, this message translates to:
  /// **'Log out of this phone?'**
  String get logoutQuestion;

  /// No description provided for @requiredField.
  ///
  /// In en, this message translates to:
  /// **'This is required.'**
  String get requiredField;

  /// No description provided for @errorNetwork.
  ///
  /// In en, this message translates to:
  /// **'No connection. Check the internet and try again.'**
  String get errorNetwork;

  /// No description provided for @errorServer.
  ///
  /// In en, this message translates to:
  /// **'Something went wrong. Please try again.'**
  String get errorServer;

  /// No description provided for @errorInvalid.
  ///
  /// In en, this message translates to:
  /// **'Some details are missing or not valid.'**
  String get errorInvalid;

  /// No description provided for @errorCredentials.
  ///
  /// In en, this message translates to:
  /// **'The username or password is not correct.'**
  String get errorCredentials;

  /// No description provided for @errorAccountDisabled.
  ///
  /// In en, this message translates to:
  /// **'This account is not active. Contact the administrator.'**
  String get errorAccountDisabled;

  /// No description provided for @errorRateLimited.
  ///
  /// In en, this message translates to:
  /// **'Too many attempts. Wait a few minutes and try again.'**
  String get errorRateLimited;

  /// No description provided for @errorForbidden.
  ///
  /// In en, this message translates to:
  /// **'You do not have access to this.'**
  String get errorForbidden;

  /// No description provided for @errorNotFound.
  ///
  /// In en, this message translates to:
  /// **'This record was not found.'**
  String get errorNotFound;

  /// No description provided for @errorCampaignClosed.
  ///
  /// In en, this message translates to:
  /// **'This campaign is not open for your mandal.'**
  String get errorCampaignClosed;

  /// No description provided for @errorPhoto.
  ///
  /// In en, this message translates to:
  /// **'This photograph cannot be used. Take it again.'**
  String get errorPhoto;

  /// No description provided for @errorStale.
  ///
  /// In en, this message translates to:
  /// **'This entry has changed. Check the latest details and try again.'**
  String get errorStale;

  /// No description provided for @errorReviewed.
  ///
  /// In en, this message translates to:
  /// **'This entry has already been reviewed.'**
  String get errorReviewed;

  /// No description provided for @errorAlreadyApproved.
  ///
  /// In en, this message translates to:
  /// **'This vehicle is already approved in this campaign. Reject the other entry first.'**
  String get errorAlreadyApproved;

  /// No description provided for @errorNotAllowedNow.
  ///
  /// In en, this message translates to:
  /// **'This is not possible right now.'**
  String get errorNotAllowedNow;

  /// No description provided for @errorCampaignNotActive.
  ///
  /// In en, this message translates to:
  /// **'Corrections can be requested only while the campaign is active.'**
  String get errorCampaignNotActive;

  /// No description provided for @errorCampaignNotCompleted.
  ///
  /// In en, this message translates to:
  /// **'Complete the campaign first.'**
  String get errorCampaignNotCompleted;

  /// No description provided for @errorNameMismatch.
  ///
  /// In en, this message translates to:
  /// **'The name does not match.'**
  String get errorNameMismatch;

  /// No description provided for @errorMandalExists.
  ///
  /// In en, this message translates to:
  /// **'A mandal with this name already exists.'**
  String get errorMandalExists;

  /// No description provided for @errorMandalUnavailable.
  ///
  /// In en, this message translates to:
  /// **'Choose an active mandal.'**
  String get errorMandalUnavailable;

  /// No description provided for @errorMandalHasPresident.
  ///
  /// In en, this message translates to:
  /// **'This mandal already has an active president.'**
  String get errorMandalHasPresident;

  /// No description provided for @errorUsernameTaken.
  ///
  /// In en, this message translates to:
  /// **'This username is already in use.'**
  String get errorUsernameTaken;

  /// No description provided for @errorMobileTaken.
  ///
  /// In en, this message translates to:
  /// **'This mobile number is already in use.'**
  String get errorMobileTaken;

  /// No description provided for @errorMobileInvalid.
  ///
  /// In en, this message translates to:
  /// **'Enter a valid 10-digit mobile number.'**
  String get errorMobileInvalid;

  /// No description provided for @errorTypeExists.
  ///
  /// In en, this message translates to:
  /// **'This vehicle type already exists.'**
  String get errorTypeExists;

  /// No description provided for @errorTypeUnavailable.
  ///
  /// In en, this message translates to:
  /// **'This vehicle type is no longer available. Choose another.'**
  String get errorTypeUnavailable;

  /// No description provided for @errorWrongPassword.
  ///
  /// In en, this message translates to:
  /// **'The current password is not correct.'**
  String get errorWrongPassword;

  /// No description provided for @flagLocationMissing.
  ///
  /// In en, this message translates to:
  /// **'No location was recorded with the photograph.'**
  String get flagLocationMissing;

  /// No description provided for @flagLocationUnreliable.
  ///
  /// In en, this message translates to:
  /// **'The recorded location may not be exact.'**
  String get flagLocationUnreliable;

  /// No description provided for @flagMockLocation.
  ///
  /// In en, this message translates to:
  /// **'The phone reports that an app may have supplied a false location.'**
  String get flagMockLocation;

  /// No description provided for @flagCaptureTimeGap.
  ///
  /// In en, this message translates to:
  /// **'The capture time and submission time are far apart.'**
  String get flagCaptureTimeGap;

  /// No description provided for @photoWarning.
  ///
  /// In en, this message translates to:
  /// **'Check place or time'**
  String get photoWarning;

  /// No description provided for @photoEvidence.
  ///
  /// In en, this message translates to:
  /// **'Photograph time and location'**
  String get photoEvidence;

  /// No description provided for @capturedAt.
  ///
  /// In en, this message translates to:
  /// **'Photograph taken (phone time)'**
  String get capturedAt;

  /// No description provided for @photoSubmittedAt.
  ///
  /// In en, this message translates to:
  /// **'Photograph submitted (server time)'**
  String get photoSubmittedAt;

  /// No description provided for @timeDifference.
  ///
  /// In en, this message translates to:
  /// **'Time between the two'**
  String get timeDifference;

  /// No description provided for @duration.
  ///
  /// In en, this message translates to:
  /// **'{hours} h {minutes} min'**
  String duration(int hours, int minutes);

  /// No description provided for @capturedLocation.
  ///
  /// In en, this message translates to:
  /// **'Location'**
  String get capturedLocation;

  /// No description provided for @capturedAddress.
  ///
  /// In en, this message translates to:
  /// **'Address'**
  String get capturedAddress;

  /// No description provided for @coordinates.
  ///
  /// In en, this message translates to:
  /// **'Latitude, longitude'**
  String get coordinates;

  /// No description provided for @locationAccuracy.
  ///
  /// In en, this message translates to:
  /// **'Location accuracy'**
  String get locationAccuracy;

  /// No description provided for @accuracyWithin.
  ///
  /// In en, this message translates to:
  /// **'Within {metres} m'**
  String accuracyWithin(int metres);

  /// No description provided for @accuracyUnknown.
  ///
  /// In en, this message translates to:
  /// **'Accuracy not known'**
  String get accuracyUnknown;

  /// No description provided for @viewOnMap.
  ///
  /// In en, this message translates to:
  /// **'View on Map'**
  String get viewOnMap;

  /// No description provided for @mapFailed.
  ///
  /// In en, this message translates to:
  /// **'The map could not be opened.'**
  String get mapFailed;

  /// No description provided for @evidenceNote.
  ///
  /// In en, this message translates to:
  /// **'The capture time and location come from the phone. They help in checking an entry but are not proof.'**
  String get evidenceNote;

  /// No description provided for @locating.
  ///
  /// In en, this message translates to:
  /// **'Getting location…'**
  String get locating;

  /// No description provided for @locationNotRecorded.
  ///
  /// In en, this message translates to:
  /// **'Not recorded'**
  String get locationNotRecorded;

  /// No description provided for @locationDenied.
  ///
  /// In en, this message translates to:
  /// **'Location permission is off. Allow it to record where the photograph was taken.'**
  String get locationDenied;

  /// No description provided for @locationOff.
  ///
  /// In en, this message translates to:
  /// **'Location is turned off on this phone. Turn it on and try again.'**
  String get locationOff;

  /// No description provided for @locationUnavailable.
  ///
  /// In en, this message translates to:
  /// **'The location could not be found. Move into the open and try again.'**
  String get locationUnavailable;

  /// No description provided for @locationRough.
  ///
  /// In en, this message translates to:
  /// **'The location is not exact. Move into the open and try again. If this continues, allow precise location in the phone settings.'**
  String get locationRough;

  /// No description provided for @locationMocked.
  ///
  /// In en, this message translates to:
  /// **'The phone reports that an app is supplying its location. Turn that app off and try again.'**
  String get locationMocked;

  /// No description provided for @locationExpired.
  ///
  /// In en, this message translates to:
  /// **'Too much time has passed to record the location of this photograph. Retake the photograph to record it.'**
  String get locationExpired;

  /// No description provided for @locationRetry.
  ///
  /// In en, this message translates to:
  /// **'Get location'**
  String get locationRetry;

  /// No description provided for @submitWithoutLocation.
  ///
  /// In en, this message translates to:
  /// **'The location of this photograph is not recorded. If you submit now, the administrator will check the entry.'**
  String get submitWithoutLocation;

  /// No description provided for @submitAnyway.
  ///
  /// In en, this message translates to:
  /// **'Submit anyway'**
  String get submitAnyway;
}

class _L10nDelegate extends LocalizationsDelegate<L10n> {
  const _L10nDelegate();

  @override
  Future<L10n> load(Locale locale) {
    return SynchronousFuture<L10n>(lookupL10n(locale));
  }

  @override
  bool isSupported(Locale locale) =>
      <String>['en', 'hi'].contains(locale.languageCode);

  @override
  bool shouldReload(_L10nDelegate old) => false;
}

L10n lookupL10n(Locale locale) {
  // Lookup logic when only language code is specified.
  switch (locale.languageCode) {
    case 'en':
      return L10nEn();
    case 'hi':
      return L10nHi();
  }

  throw FlutterError(
    'L10n.delegate failed to load unsupported locale "$locale". This is likely '
    'an issue with the localizations generation tool. Please file an issue '
    'on GitHub with a reproducible sample app and the gen-l10n configuration '
    'that was used.',
  );
}
