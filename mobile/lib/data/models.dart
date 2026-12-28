import '../core/api_client.dart';

T _enumOf<T extends _Wire>(List<T> values, Object? wire) => values.firstWhere((v) => v.wire == wire);

abstract interface class _Wire {
  String get wire;
}

enum SubmissionStatus implements _Wire {
  pending('PENDING'),
  flagged('FLAGGED'),
  needsCorrection('NEEDS_CORRECTION'),
  approved('APPROVED'),
  rejected('REJECTED');

  const SubmissionStatus(this.wire);
  @override
  final String wire;
}

enum CampaignStatus implements _Wire {
  upcoming('UPCOMING'),
  active('ACTIVE'),
  completed('COMPLETED');

  const CampaignStatus(this.wire);
  @override
  final String wire;
}

/// A name with an optional Hindi form.
class LocalName {
  const LocalName(this.id, this.name, this.nameHi);

  LocalName.fromJson(Json j)
    : id = j['id'] as String,
      name = (j['name'] ?? j['nameEn']) as String,
      nameHi = j['nameHi'] as String?;

  final String id;
  final String name;
  final String? nameHi;

  String display(String languageCode) => languageCode == 'hi' ? nameHi ?? name : name;
}

class AppUser {
  AppUser.fromJson(this.json)
    : id = json['id'] as String,
      name = json['name'] as String,
      username = json['username'] as String,
      mobile = json['mobile'] as String?,
      isAdmin = json['role'] == 'ADMIN',
      mandal = json['mandal'] == null ? null : LocalName.fromJson(json['mandal'] as Json);

  /// Kept so the profile can be shown when the app starts without a connection.
  final Json json;
  final String id;
  final String name;
  final String username;
  final String? mobile;
  final bool isAdmin;
  final LocalName? mandal;
}

class Campaign {
  Campaign.fromJson(Json j)
    : id = j['id'] as String,
      name = j['name'] as String,
      date = DateTime.parse(j['date'] as String),
      venue = j['venue'] as String,
      description = j['description'] as String?,
      status = _enumOf(CampaignStatus.values, j['status']),
      confirmedAttendance = j['confirmedAttendance'] as int?,
      mandalCount = j['mandalCount'] as int? ?? 0,
      submissionCount = j['submissionCount'] as int? ?? 0,
      mandalIds = [for (final m in j['mandals'] as List? ?? const []) (m as Json)['id'] as String];

  final String id;
  final String name;
  final DateTime date;
  final String venue;
  final String? description;
  final CampaignStatus status;
  final int? confirmedAttendance;
  final int mandalCount;
  final int submissionCount;
  final List<String> mandalIds;
}

class VehicleType {
  VehicleType.fromJson(Json j)
    : name = LocalName.fromJson(j),
      expectedOccupancy = j['expectedOccupancy'] as int,
      isActive = j['isActive'] as bool;

  final LocalName name;
  final int expectedOccupancy;
  final bool isActive;
  String get id => name.id;
}

class Mandal {
  Mandal.fromJson(Json j)
    : name = LocalName.fromJson(j),
      isActive = j['isActive'] as bool,
      presidentName = (j['president'] as Json?)?['name'] as String?;

  final LocalName name;
  final bool isActive;
  final String? presidentName;
  String get id => name.id;
}

class President {
  President.fromJson(Json j)
    : id = j['id'] as String,
      name = j['name'] as String,
      username = j['username'] as String,
      mobile = j['mobile'] as String?,
      isActive = j['isActive'] as bool,
      mandal = j['mandal'] == null ? null : LocalName.fromJson(j['mandal'] as Json);

  final String id;
  final String name;
  final String username;
  final String? mobile;
  final bool isActive;
  final LocalName? mandal;
}

class HistoryItem {
  HistoryItem.fromJson(Json j)
    : action = j['action'] as String,
      note = j['note'] as String?,
      actorName = (j['actor'] as Json)['name'] as String,
      createdAt = DateTime.parse(j['createdAt'] as String).toLocal();

  final String action;
  final String? note;
  final String actorName;
  final DateTime createdAt;
}

/// Where a photograph was taken, as the phone reported it.
class CapturedLocation {
  const CapturedLocation({
    required this.latitude,
    required this.longitude,
    required this.accuracyM,
    required this.locatedAt,
    required this.mocked,
    this.address,
  });

  CapturedLocation.fromJson(Json j)
    : latitude = (j['latitude'] as num).toDouble(),
      longitude = (j['longitude'] as num).toDouble(),
      accuracyM = (j['accuracyM'] as num).toDouble(),
      locatedAt = DateTime.parse(j['locatedAt'] as String),
      mocked = j['mocked'] as bool,
      address = j['address'] as String?;

  /// The server warns the administrator beyond this radius.
  static const maxAccuracyM = 100;

  final double latitude;
  final double longitude;

  /// Radius in metres; 0 when the phone did not say.
  final double accuracyM;
  final DateTime locatedAt;

  /// An app was supplying the phone's location.
  final bool mocked;
  final String? address;

  bool get isRough => accuracyM == 0 || accuracyM > maxAccuracyM;
  String get coordinates => '${latitude.toStringAsFixed(6)}, ${longitude.toStringAsFixed(6)}';

  bool isBetterThan(CapturedLocation? other) =>
      other == null || (accuracyM > 0 && (other.accuracyM == 0 || accuracyM <= other.accuracyM));

  CapturedLocation withAddress(String? address) => CapturedLocation(
    latitude: latitude,
    longitude: longitude,
    accuracyM: accuracyM,
    locatedAt: locatedAt,
    mocked: mocked,
    address: address,
  );

  Json toJson() => {
    'latitude': latitude,
    'longitude': longitude,
    'accuracyM': accuracyM,
    'locatedAt': locatedAt.toUtc().toIso8601String(),
    'mocked': mocked,
    'address': address,
  };
}

const _photoWarnings = {'LOCATION_MISSING', 'LOCATION_UNRELIABLE', 'MOCK_LOCATION', 'CAPTURE_TIME_GAP'};

DateTime? _timeOf(Object? value) => value == null ? null : DateTime.parse(value as String);

class Submission {
  Submission.fromJson(Json j)
    : id = j['id'] as String,
      registrationNumber = j['registrationNumber'] as String,
      status = _enumOf(SubmissionStatus.values, j['status']),
      flags = (j['flags'] as List).cast<String>(),
      reviewNote = j['reviewNote'] as String?,
      reportedPassengers = j['reportedPassengers'] as int?,
      expectedOccupancy = j['expectedOccupancy'] as int,
      remarks = j['remarks'] as String?,
      version = j['version'] as int,
      createdAt = DateTime.parse(j['createdAt'] as String).toLocal(),
      campaignId = (j['campaign'] as Json)['id'] as String,
      campaignName = (j['campaign'] as Json)['name'] as String,
      campaignActive = (j['campaign'] as Json)['status'] == 'ACTIVE',
      mandal = LocalName.fromJson(j['mandal'] as Json),
      vehicleType = LocalName.fromJson(j['vehicleType'] as Json),
      submittedByName = (j['submittedBy'] as Json)['name'] as String,
      photoId = (j['photo'] as Json?)?['id'] as String?,
      photoAvailable = (j['photo'] as Json?)?['available'] as bool? ?? false,
      photoCapturedAt = _timeOf((j['photo'] as Json?)?['capturedAt']),
      photoSubmittedAt = _timeOf((j['photo'] as Json?)?['submittedAt']),
      photoLocation = switch ((j['photo'] as Json?)?['location']) {
        final Json location => CapturedLocation.fromJson(location),
        _ => null,
      },
      matches = [for (final m in j['matches'] as List? ?? const []) Submission.fromJson(m as Json)],
      history = [for (final h in j['history'] as List? ?? const []) HistoryItem.fromJson(h as Json)];

  final String id;
  final String registrationNumber;
  final SubmissionStatus status;
  final List<String> flags;
  final String? reviewNote;
  final int? reportedPassengers;
  final int expectedOccupancy;
  final String? remarks;
  final int version;
  final DateTime createdAt;
  final String campaignId;
  final String campaignName;
  final bool campaignActive;
  final LocalName mandal;
  final LocalName vehicleType;
  final String submittedByName;
  final String? photoId;
  final bool photoAvailable;

  /// The phone's clock. This and the location come only with a single entry.
  final DateTime? photoCapturedAt;

  /// The server's clock.
  final DateTime? photoSubmittedAt;
  final CapturedLocation? photoLocation;
  final List<Submission> matches;
  final List<HistoryItem> history;

  bool get hasPhotoWarning => flags.any(_photoWarnings.contains);

  bool get canBeCorrectedByOwner =>
      campaignActive && status != SubmissionStatus.approved && status != SubmissionStatus.rejected;
}

class Counts {
  Counts.fromJson(Json j)
    : submitted = j['submitted'] as int,
      verified = j['verified'] as int,
      pending = j['pending'] as int,
      flagged = j['flagged'] as int,
      rejected = j['rejected'] as int;

  final int submitted;
  final int verified;
  final int pending;
  final int flagged;
  final int rejected;
}

class ReportRow {
  ReportRow.fromJson(Json j, String key)
    : name = LocalName.fromJson(j[key] as Json),
      presidentName = j['presidentName'] as String?,
      counts = Counts.fromJson(j),
      estimatedAttendance = j['estimatedAttendance'] as int;

  final LocalName name;
  final String? presidentName;
  final Counts counts;
  final int estimatedAttendance;
}

class Dashboard {
  Dashboard.fromJson(Json j)
    : totals = Counts.fromJson(j['totals'] as Json),
      participatingMandals = (j['totals'] as Json)['participatingMandals'] as int,
      assignedMandals = (j['totals'] as Json)['assignedMandals'] as int,
      estimated = (j['attendance'] as Json)['estimated'] as int,
      reportedPassengers = (j['attendance'] as Json)['reportedPassengers'] as int,
      defaultEstimate = (j['attendance'] as Json)['defaultEstimate'] as int,
      confirmed = (j['attendance'] as Json)['confirmed'] as int?,
      mandals = [for (final m in j['mandals'] as List) ReportRow.fromJson(m as Json, 'mandal')],
      vehicleTypes = [for (final v in j['vehicleTypes'] as List) ReportRow.fromJson(v as Json, 'vehicleType')],
      recent = [for (final s in j['recent'] as List) Submission.fromJson(s as Json)];

  final Counts totals;
  final int participatingMandals;
  final int assignedMandals;
  final int estimated;
  final int reportedPassengers;
  final int defaultEstimate;
  final int? confirmed;
  final List<ReportRow> mandals;
  final List<ReportRow> vehicleTypes;
  final List<Submission> recent;
}

class HomeSummary {
  HomeSummary.fromJson(Json j)
    : totals = Counts.fromJson(j['totals'] as Json),
      recent = [for (final s in j['recent'] as List) Submission.fromJson(s as Json)];

  final Counts totals;
  final List<Submission> recent;
}
