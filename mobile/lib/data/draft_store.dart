import 'dart:convert';
import 'dart:io';

import 'package:path_provider/path_provider.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:uuid/uuid.dart';

import '../core/api_client.dart';
import 'models.dart';

/// A vehicle entry that has not reached the server yet. It is saved on every
/// change, so a lost connection, a dead battery or an expired login costs nothing.
class Draft {
  Draft({required this.userId, required this.campaignId, String? submitKey, String? photoKey})
    : submitKey = submitKey ?? const Uuid().v4(),
      photoKey = photoKey ?? const Uuid().v4();

  Draft.fromJson(Json j)
    : userId = j['userId'] as String,
      campaignId = j['campaignId'] as String,
      submitKey = j['submitKey'] as String,
      photoKey = j['photoKey'] as String,
      photoFile = j['photoFile'] as String?,
      capturedAt = j['capturedAt'] == null ? null : DateTime.parse(j['capturedAt'] as String),
      _location = j['location'] == null ? null : CapturedLocation.fromJson(j['location'] as Json),
      imageId = j['imageId'] as String?,
      registration = j['registration'] as String? ?? '',
      plateRead = j['plateRead'] as String?,
      vehicleTypeId = j['vehicleTypeId'] as String?,
      passengers = j['passengers'] as String? ?? '',
      remarks = j['remarks'] as String? ?? '';

  final String userId;
  final String campaignId;

  /// Sent with the entry, so that repeating it can never register it twice.
  final String submitKey;

  /// The same for the photograph; replaced whenever the photograph is.
  String photoKey;
  String? photoFile;

  /// Taken from the phone when the photograph was, never typed or changed later.
  DateTime? capturedAt;
  CapturedLocation? _location;

  /// Set once the photograph is on the server, so a retry sends only the form.
  String? imageId;
  String registration = '';

  /// The number read from the photograph, to tell it apart from a typed one.
  String? plateRead;
  String? vehicleTypeId;
  String passengers = '';
  String remarks = '';

  bool get isEmpty => photoFile == null && registration.isEmpty && passengers.isEmpty && remarks.isEmpty;

  /// A new photograph always starts without a location or a number read from the
  /// old one: they are not its own. A number the person typed stays.
  void replacePhoto(String? file, {DateTime? capturedAt}) {
    if (registration == plateRead) registration = '';
    plateRead = null;
    photoFile = file;
    this.capturedAt = capturedAt;
    location = null;
  }

  CapturedLocation? get location => _location;

  /// The upload carries the location, so one sent without it no longer counts.
  set location(CapturedLocation? value) {
    _location = value;
    forgetUpload();
  }

  /// A position read much later would not be where the photograph was taken.
  bool get canStillLocate =>
      capturedAt != null && DateTime.now().difference(capturedAt!).abs() < const Duration(minutes: 5);

  Map<String, String> get captureFields {
    final location = _location;
    return {
      'capturedAt': capturedAt!.toUtc().toIso8601String(),
      if (location != null) ...{
        'latitude': location.latitude.toStringAsFixed(7),
        'longitude': location.longitude.toStringAsFixed(7),
        'accuracy': location.accuracyM.toStringAsFixed(1),
        'locatedAt': location.locatedAt.toUtc().toIso8601String(),
        'mocked': '${location.mocked}',
        'address': ?location.address,
      },
    };
  }

  void forgetUpload() {
    imageId = null;
    photoKey = const Uuid().v4();
  }

  Json toJson() => {
    'userId': userId,
    'campaignId': campaignId,
    'submitKey': submitKey,
    'photoKey': photoKey,
    'photoFile': photoFile,
    'capturedAt': capturedAt?.toUtc().toIso8601String(),
    'location': _location?.toJson(),
    'imageId': imageId,
    'registration': registration,
    'plateRead': plateRead,
    'vehicleTypeId': vehicleTypeId,
    'passengers': passengers,
    'remarks': remarks,
  };
}

class DraftStore {
  DraftStore(this._prefs, {Future<Directory> Function()? directory})
    : _directory = directory ?? getApplicationSupportDirectory;

  static const _key = 'vehicle_draft';
  static const _cameraKey = 'camera_opened';
  final SharedPreferences _prefs;
  final Future<Directory> Function() _directory;

  Draft? read(String userId) {
    final saved = _prefs.getString(_key);
    if (saved == null) return null;
    final draft = Draft.fromJson(jsonDecode(saved) as Json);
    return draft.userId == userId && !draft.isEmpty ? draft : null;
  }

  Future<void> save(Draft draft) => _prefs.setString(_key, jsonEncode(draft.toJson()));

  Future<void> cameraOpened() => _prefs.setInt(_cameraKey, DateTime.now().millisecondsSinceEpoch);

  /// When a photograph handed over after a restart was taken, or null if the
  /// camera was opened too long ago to tell.
  DateTime? recoveredCaptureTime(File photo) {
    final saved = _prefs.getInt(_cameraKey);
    if (saved == null) return null;
    final opened = DateTime.fromMillisecondsSinceEpoch(saved);
    final now = DateTime.now();
    if (opened.isAfter(now) || now.difference(opened) > const Duration(minutes: 10)) return null;
    final written = photo.lastModifiedSync();
    return written.isBefore(opened) || written.isAfter(now) ? now : written;
  }

  /// Only the file name is stored: iOS moves the app folder between updates.
  Future<File> photo(String name) async => File('${(await _directory()).path}/$name');

  /// Moves a camera file out of the temporary folder, which the system may empty.
  Future<String> keepPhoto(String cameraPath) async {
    final name = 'vehicle_${const Uuid().v4()}.jpg';
    final target = await photo(name);
    await target.parent.create(recursive: true);
    await File(cameraPath).copy(target.path);
    await _deleteQuietly(File(cameraPath));
    return name;
  }

  Future<void> deletePhoto(String? name) async {
    if (name != null) await _deleteQuietly(await photo(name));
  }

  Future<void> clear() async {
    final saved = _prefs.getString(_key);
    await _prefs.remove(_key);
    if (saved != null) await deletePhoto((jsonDecode(saved) as Json)['photoFile'] as String?);
  }

  static Future<void> _deleteQuietly(File file) async {
    try {
      await file.delete();
    } on FileSystemException {
      // Already gone.
    }
  }
}
