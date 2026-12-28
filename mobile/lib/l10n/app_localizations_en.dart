// ignore: unused_import
import 'package:intl/intl.dart' as intl;
import 'app_localizations.dart';

// ignore_for_file: type=lint

/// The translations for English (`en`).
class L10nEn extends L10n {
  L10nEn([String locale = 'en']) : super(locale);

  @override
  String get appTitle => 'RallyTrack';

  @override
  String get appTagline => 'Campaign vehicle records';

  @override
  String get loginIdentifier => 'Username or mobile number';

  @override
  String get loginPassword => 'Password';

  @override
  String get loginButton => 'Log in';

  @override
  String get loginHelp => 'Forgot your password? Ask the administrator.';

  @override
  String get showPassword => 'Show password';

  @override
  String get hidePassword => 'Hide password';

  @override
  String get sessionEnded => 'Your session has ended. Please log in again.';

  @override
  String get language => 'Language';

  @override
  String get navHome => 'Home';

  @override
  String get navMyVehicles => 'My Vehicles';

  @override
  String get navProfile => 'Profile';

  @override
  String get navCampaigns => 'Campaigns';

  @override
  String get navVehicles => 'Vehicles';

  @override
  String get navManagement => 'Management';

  @override
  String get mandalLabel => 'Mandal';

  @override
  String get campaign => 'Campaign';

  @override
  String get chooseCampaign => 'Choose campaign';

  @override
  String get noActiveCampaign => 'No active campaign';

  @override
  String get noActiveCampaignHelp =>
      'You can add vehicles once the administrator starts a campaign for your mandal.';

  @override
  String get addVehicle => 'Add Vehicle';

  @override
  String get noEntries => 'No vehicles yet';

  @override
  String get noResults => 'Nothing found';

  @override
  String get flagDuplicateRegistration =>
      'This vehicle number is already registered in this campaign.';

  @override
  String get flagDuplicatePhoto =>
      'The same photograph was used for another vehicle.';

  @override
  String get flagUnusualRegistration =>
      'The vehicle number has an unusual format.';

  @override
  String get flagHighPassengerCount =>
      'The passenger count is unusually high for this vehicle.';

  @override
  String get takePhoto => 'Take photograph';

  @override
  String get photoHelp =>
      'The whole vehicle and its number plate must be clearly visible. Keep people out of the photograph where possible.';

  @override
  String get retakePhoto => 'Retake';

  @override
  String get photoCheck =>
      'Is the number plate readable? If not, retake the photograph.';

  @override
  String get photoRequired => 'Take a photograph of the vehicle.';

  @override
  String get photoDeleted => 'Photograph deleted';

  @override
  String get photoFailed => 'Could not load. Tap to retry.';

  @override
  String get cameraDenied =>
      'Camera permission is off. Allow camera access in the phone settings.';

  @override
  String get cameraUnavailable => 'The camera could not be opened.';

  @override
  String get openSettings => 'Open settings';

  @override
  String get registrationNumber => 'Vehicle number';

  @override
  String get registrationHint => 'UK04AB1234';

  @override
  String get registrationInvalid =>
      'Enter a valid vehicle number, such as UK04AB1234.';

  @override
  String get plateReading => 'Reading the number plate…';

  @override
  String get plateCheck =>
      'Read from the photograph. Check it, and correct it if needed.';

  @override
  String get plateUnreadable =>
      'The number could not be read. Type it, or retake the photograph.';

  @override
  String get vehicleType => 'Vehicle type';

  @override
  String get vehicleTypeRequired => 'Choose the vehicle type.';

  @override
  String get passengers => 'Passengers (optional)';

  @override
  String get passengersHelp => 'Leave empty if you do not know.';

  @override
  String get passengersInvalid => 'Enter a number from 1 to 150.';

  @override
  String get remarks => 'Remarks (optional)';

  @override
  String get submitVehicle => 'Submit vehicle';

  @override
  String uploadingPhoto(int percent) {
    return 'Uploading photograph… $percent%';
  }

  @override
  String get savingEntry => 'Saving…';

  @override
  String get draftKept =>
      'Your entry is saved on this phone. You can submit it again.';

  @override
  String get draftFound => 'You have an unsent vehicle';

  @override
  String get draftContinue => 'Continue';

  @override
  String get discardDraft => 'Discard';

  @override
  String get discardDraftQuestion => 'Discard this unsent entry?';

  @override
  String get submittedTitle => 'Vehicle registered';

  @override
  String get addAnother => 'Add Another Vehicle';

  @override
  String get goHome => 'Go to Home';

  @override
  String get alreadyReceived =>
      'This entry was already received with earlier details. Open it to make corrections.';

  @override
  String get openEntry => 'Open entry';

  @override
  String get correctEntry => 'Correct entry';

  @override
  String get sendCorrection => 'Send correction';

  @override
  String get correctionSent => 'Correction sent';

  @override
  String get vehicleDetails => 'Vehicle details';

  @override
  String get reportedPassengers => 'Reported passengers';

  @override
  String get notReported => 'Not reported';

  @override
  String get submittedBy => 'Submitted by';

  @override
  String get submittedAt => 'Submitted at';

  @override
  String get remarksLabel => 'Remarks';

  @override
  String get historyTitle => 'History';

  @override
  String historyBy(String name, String time) {
    return '$name, $time';
  }

  @override
  String get actionSubmitted => 'Submitted';

  @override
  String get actionCorrected => 'Corrected';

  @override
  String get actionApproved => 'Approved';

  @override
  String get actionRejected => 'Removed';

  @override
  String get actionCorrectionRequested => 'Correction requested';

  @override
  String get actionAutoFlagged =>
      'Marked as duplicate because another entry was approved';

  @override
  String get correctNumber => 'Correct number or type';

  @override
  String memberCount(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count members',
      one: '1 member',
      zero: 'No members',
    );
    return '$_temp0';
  }

  @override
  String get noCampaigns => 'No campaigns yet';

  @override
  String get noCampaignsHelp =>
      'Create a campaign to start collecting vehicles.';

  @override
  String get newCampaign => 'New campaign';

  @override
  String get editCampaign => 'Edit campaign';

  @override
  String get campaignName => 'Campaign name';

  @override
  String get campaignDate => 'Date';

  @override
  String get venue => 'Venue';

  @override
  String get description => 'Description (optional)';

  @override
  String get status => 'Status';

  @override
  String get campaignUpcoming => 'Upcoming';

  @override
  String get campaignActive => 'Active';

  @override
  String get campaignCompleted => 'Completed';

  @override
  String get campaignStatusHelp =>
      'Vehicles can be added only while a campaign is active.';

  @override
  String get assignedMandals => 'Assigned mandals';

  @override
  String get selectAll => 'Select all';

  @override
  String selectedCount(int count) {
    return '$count selected';
  }

  @override
  String campaignSummary(int mandals, int vehicles) {
    return '$mandals mandals, $vehicles vehicles';
  }

  @override
  String get dataRetention => 'Delete data';

  @override
  String get dataRetentionHelp =>
      'Available after the campaign is completed. Deleted data cannot be recovered in the app.';

  @override
  String get deletePhotos => 'Delete photographs';

  @override
  String get deletePhotosQuestion =>
      'Permanently delete all photographs of this campaign? Vehicle records will remain.';

  @override
  String get deleteCampaign => 'Delete campaign';

  @override
  String get deleteCampaignQuestion =>
      'This permanently deletes the campaign, its vehicles and photographs. Type the campaign name to confirm.';

  @override
  String get mandals => 'Mandals';

  @override
  String get members => 'Mandal members';

  @override
  String get vehicleTypes => 'Vehicle types';

  @override
  String get myAccount => 'My account';

  @override
  String get newMandal => 'New mandal';

  @override
  String get editMandal => 'Edit mandal';

  @override
  String get nameEnglish => 'Name in English';

  @override
  String get nameHindi => 'Name in Hindi';

  @override
  String get nameHindiOptional => 'Name in Hindi (optional)';

  @override
  String get newMember => 'New mandal member';

  @override
  String get editMember => 'Edit mandal member';

  @override
  String get fullName => 'Full name';

  @override
  String get username => 'Username';

  @override
  String get usernameHelp =>
      '3 to 40 English letters or numbers, starting with a letter';

  @override
  String get mobileOptional => 'Mobile number (optional)';

  @override
  String get mobile => 'Mobile number';

  @override
  String get newPassword => 'New password';

  @override
  String get currentPassword => 'Current password';

  @override
  String get passwordHelp => 'At least 8 characters';

  @override
  String get resetPassword => 'Reset password';

  @override
  String get passwordChanged => 'Password changed';

  @override
  String get changePassword => 'Change password';

  @override
  String get activeLabel => 'Active';

  @override
  String get inactiveLabel => 'Inactive';

  @override
  String get activeAccountHelp => 'An inactive account cannot log in.';

  @override
  String get newVehicleType => 'New vehicle type';

  @override
  String get editVehicleType => 'Edit vehicle type';

  @override
  String get occupancyField => 'Expected passengers';

  @override
  String get occupancyHelp =>
      'Used only to notice an unusually high passenger count.';

  @override
  String occupancyValue(int count) {
    return 'Expected passengers: $count';
  }

  @override
  String get search => 'Search';

  @override
  String get searchVehicle => 'Search vehicle number';

  @override
  String get save => 'Save';

  @override
  String get saved => 'Saved';

  @override
  String get cancel => 'Cancel';

  @override
  String get delete => 'Delete';

  @override
  String get retry => 'Try again';

  @override
  String get logout => 'Log out';

  @override
  String get logoutQuestion => 'Log out of this phone?';

  @override
  String get requiredField => 'This is required.';

  @override
  String get errorNetwork => 'No connection. Check the internet and try again.';

  @override
  String get errorServer => 'Something went wrong. Please try again.';

  @override
  String get errorInvalid => 'Some details are missing or not valid.';

  @override
  String get errorCredentials => 'The username or password is not correct.';

  @override
  String get errorAccountDisabled =>
      'This account is not active. Contact the administrator.';

  @override
  String get errorRateLimited =>
      'Too many attempts. Wait a few minutes and try again.';

  @override
  String get errorForbidden => 'You do not have access to this.';

  @override
  String get errorNotFound => 'This record was not found.';

  @override
  String get errorCampaignClosed =>
      'This campaign is not open for your mandal.';

  @override
  String get errorPhoto => 'This photograph cannot be used. Take it again.';

  @override
  String get errorStale =>
      'This entry has changed. Check the latest details and try again.';

  @override
  String get errorCampaignNotCompleted => 'Complete the campaign first.';

  @override
  String get errorNameMismatch => 'The name does not match.';

  @override
  String get errorMandalExists => 'A mandal with this name already exists.';

  @override
  String get errorMandalUnavailable => 'Choose an active mandal.';

  @override
  String get errorUsernameTaken => 'This username is already in use.';

  @override
  String get errorMobileTaken => 'This mobile number is already in use.';

  @override
  String get errorMobileInvalid => 'Enter a valid 10-digit mobile number.';

  @override
  String get errorTypeExists => 'This vehicle type already exists.';

  @override
  String get errorTypeUnavailable =>
      'This vehicle type is no longer available. Choose another.';

  @override
  String get errorWrongPassword => 'The current password is not correct.';

  @override
  String get flagLocationMissing =>
      'No location was recorded with the photograph.';

  @override
  String get flagLocationUnreliable =>
      'The recorded location may not be exact.';

  @override
  String get flagMockLocation =>
      'The phone reports that an app may have supplied a false location.';

  @override
  String get flagCaptureTimeGap =>
      'The capture time and submission time are far apart.';

  @override
  String get photoWarning => 'Check place or time';

  @override
  String get photoEvidence => 'Photograph time and location';

  @override
  String get capturedAt => 'Photograph taken (phone time)';

  @override
  String get photoSubmittedAt => 'Photograph submitted (server time)';

  @override
  String get timeDifference => 'Time between the two';

  @override
  String duration(int hours, int minutes) {
    return '$hours h $minutes min';
  }

  @override
  String get capturedLocation => 'Location';

  @override
  String get capturedAddress => 'Address';

  @override
  String get coordinates => 'Latitude, longitude';

  @override
  String get locationAccuracy => 'Location accuracy';

  @override
  String accuracyWithin(int metres) {
    return 'Within $metres m';
  }

  @override
  String get accuracyUnknown => 'Accuracy not known';

  @override
  String get viewOnMap => 'View on Map';

  @override
  String get mapFailed => 'The map could not be opened.';

  @override
  String get evidenceNote =>
      'The capture time and location come from the phone. They help in checking an entry but are not proof.';

  @override
  String get locating => 'Getting location…';

  @override
  String get locationNotRecorded => 'Not recorded';

  @override
  String get locationDenied =>
      'Location permission is off. Allow it to record where the photograph was taken.';

  @override
  String get locationOff =>
      'Location is turned off on this phone. Turn it on and try again.';

  @override
  String get locationUnavailable =>
      'The location could not be found. Move into the open and try again.';

  @override
  String get locationRough =>
      'The location is not exact. Move into the open and try again. If this continues, allow precise location in the phone settings.';

  @override
  String get locationMocked =>
      'The phone reports that an app is supplying its location. Turn that app off and try again.';

  @override
  String get locationExpired =>
      'Too much time has passed to record the location of this photograph. Retake the photograph to record it.';

  @override
  String get locationRetry => 'Get location';

  @override
  String get submitWithoutLocation =>
      'The location of this photograph is not recorded. Submit without it?';

  @override
  String get submitAnyway => 'Submit anyway';

  @override
  String get vehiclesRegistered => 'Vehicles registered';

  @override
  String get removeVehicle => 'Remove vehicle';

  @override
  String get errorAlreadyRegistered =>
      'This vehicle is already registered in this campaign. Check the number.';

  @override
  String removeVehicleQuestion(String number) {
    return 'Remove vehicle $number? It will no longer be counted, and its number can be registered again.';
  }

  @override
  String get myVehiclesRegistered => 'Vehicles registered by you';
}
