import 'package:dio/dio.dart';

import '../l10n/app_localizations.dart';

/// Every way a request can fail, reduced to a code the interface can translate.
class ApiFailure implements Exception {
  const ApiFailure(this.code, {this.field, this.submissionId});

  static const network = 'NETWORK';
  static const sessionEnded = 'SESSION_EXPIRED';

  final String code;
  final String? field;
  final String? submissionId;

  bool get isNetwork => code == network;

  factory ApiFailure.from(Object error) {
    if (error is ApiFailure) return error;
    if (error is! DioException) return const ApiFailure('UNKNOWN');
    final data = error.response?.data;
    if (data is Map && data['error'] is Map) {
      final body = data['error'] as Map<Object?, Object?>;
      final details = body['details'];
      final first = details is List && details.isNotEmpty ? details.first : null;
      return ApiFailure(
        '${body['code']}',
        field: first is Map ? first['field'] as String? : null,
        submissionId: details is Map ? details['submissionId'] as String? : null,
      );
    }
    // No usable reply. A gateway error means the server is restarting: also retryable.
    return ApiFailure(error.response == null || error.response!.statusCode! >= 502 ? network : 'UNKNOWN');
  }

  String message(L10n l) => switch (code) {
    network => l.errorNetwork,
    sessionEnded || 'UNAUTHENTICATED' => l.sessionEnded,
    'INVALID_CREDENTIALS' => l.errorCredentials,
    'ACCOUNT_DISABLED' => l.errorAccountDisabled,
    'RATE_LIMITED' || 'TOO_MANY_UNUSED_UPLOADS' => l.errorRateLimited,
    'FORBIDDEN' => l.errorForbidden,
    'NOT_FOUND' => l.errorNotFound,
    'CAMPAIGN_NOT_OPEN' => l.errorCampaignClosed,
    'CAMPAIGN_NOT_ACTIVE' => l.errorCampaignNotActive,
    'CAMPAIGN_NOT_COMPLETED' => l.errorCampaignNotCompleted,
    'INVALID_REGISTRATION' => l.registrationInvalid,
    'INVALID_IMAGE' || 'IMAGE_TOO_SMALL' || 'IMAGE_TOO_LARGE' || 'INVALID_UPLOAD' ||
    'PHOTO_NOT_AVAILABLE' || 'PHOTO_REQUIRED' => l.errorPhoto,
    'PHOTO_DELETED' => l.photoDeleted,
    'STALE_VERSION' => l.errorStale,
    'ALREADY_REVIEWED' => l.errorReviewed,
    'ALREADY_SUBMITTED' => l.alreadyReceived,
    'VEHICLE_ALREADY_APPROVED' => l.errorAlreadyApproved,
    'NOT_ALLOWED_NOW' => l.errorNotAllowedNow,
    'NAME_MISMATCH' => l.errorNameMismatch,
    'MANDAL_EXISTS' => l.errorMandalExists,
    'MANDAL_NOT_AVAILABLE' => l.errorMandalUnavailable,
    'MANDAL_HAS_PRESIDENT' => l.errorMandalHasPresident,
    'USERNAME_TAKEN' => l.errorUsernameTaken,
    'MOBILE_TAKEN' => l.errorMobileTaken,
    'INVALID_MOBILE' => l.errorMobileInvalid,
    'VEHICLE_TYPE_EXISTS' => l.errorTypeExists,
    'VEHICLE_TYPE_NOT_AVAILABLE' => l.errorTypeUnavailable,
    'WRONG_PASSWORD' => l.errorWrongPassword,
    'VALIDATION_ERROR' => l.errorInvalid,
    _ => l.errorServer,
  };

  @override
  String toString() => 'ApiFailure($code)';
}
