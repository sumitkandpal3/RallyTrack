import 'dart:async';

import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:geocoding/geocoding.dart';
import 'package:geolocator/geolocator.dart';

import '../../data/models.dart';

enum LocationProblem { denied, deniedForever, serviceOff, unavailable }

final locatorProvider = Provider((_) => Locator());

/// Reads the phone's position once, for a photograph that was just taken.
/// Nothing here follows the phone or runs in the background.
class Locator {
  static const _timeLimit = Duration(seconds: 20);
  static const _goodEnough = 30.0; // metres
  static const _maxAge = Duration(seconds: 30);
  static const _maxReadings = 4;

  bool _refusedForGood = false;

  /// Shows the system's question if it can still be asked.
  Future<void> askPermission() async {
    try {
      var permission = await Geolocator.checkPermission();
      if (permission == LocationPermission.denied) permission = await Geolocator.requestPermission();
      _refusedForGood = permission == LocationPermission.deniedForever;
    } on Exception {
      // Asked twice at once, or no answer. current() reports what is wrong.
    }
  }

  /// Throws a [LocationProblem] when there is no position to record.
  Future<CapturedLocation> current() async {
    try {
      if (!await Geolocator.isLocationServiceEnabled()) throw LocationProblem.serviceOff;
      final permission = await Geolocator.checkPermission();
      if (permission == LocationPermission.deniedForever) throw LocationProblem.deniedForever;
      if (permission == LocationPermission.denied) {
        throw _refusedForGood ? LocationProblem.deniedForever : LocationProblem.denied;
      }
      return await _bestReading();
    } on LocationServiceDisabledException {
      throw LocationProblem.serviceOff;
    } on PermissionDeniedException {
      throw LocationProblem.denied;
    } on Exception {
      throw LocationProblem.unavailable;
    }
  }

  /// The first answer is often an old or rough one, so ask a few times.
  Future<CapturedLocation> _bestReading() async {
    final clock = Stopwatch()..start();
    CapturedLocation? best;
    for (var i = 0; i < _maxReadings; i++) {
      final left = _timeLimit - clock.elapsed;
      if (left < const Duration(seconds: 1)) break;
      final Position position;
      try {
        position = await Geolocator.getCurrentPosition(
          locationSettings: LocationSettings(accuracy: LocationAccuracy.best, timeLimit: left),
        );
      } on TimeoutException {
        break;
      }
      final reading = CapturedLocation(
        latitude: position.latitude,
        longitude: position.longitude,
        // Platforms use zero or less for "not known".
        accuracyM: position.accuracy > 0 ? position.accuracy : 0,
        locatedAt: position.timestamp,
        mocked: position.isMocked,
      );
      if (reading.isBetterThan(best)) best = reading;
      final fresh = DateTime.now().difference(position.timestamp).abs() <= _maxAge;
      if (fresh && reading.accuracyM > 0 && reading.accuracyM <= _goodEnough) return reading;
    }
    return best ?? (throw LocationProblem.unavailable);
  }

  /// The address from the phone's own map service, or null if it has none.
  Future<String?> address(CapturedLocation at) async {
    try {
      final places = await Geocoding()
          .placemarkFromCoordinates(at.latitude, at.longitude, locale: const Locale('en', 'IN'))
          .timeout(const Duration(seconds: 5));
      return places.isEmpty ? null : describe(places.first);
    } catch (_) {
      return null; // Offline, or a phone without this service.
    }
  }

  @visibleForTesting
  static String? describe(Placemark place) {
    var text = '';
    for (final part in [
      place.street,
      place.subLocality,
      place.locality,
      place.administrativeArea,
      place.postalCode,
    ]) {
      final value = part?.trim() ?? '';
      // Android puts the whole address in the first field.
      if (value.isEmpty || text.contains(value)) continue;
      text = text.isEmpty ? value : '$text, $value';
    }
    if (text.isEmpty) return null;
    return text.length <= 300 ? text : String.fromCharCodes(text.runes.take(290));
  }

  Future<void> openSettings(LocationProblem problem) async {
    try {
      problem == LocationProblem.serviceOff
          ? await Geolocator.openLocationSettings()
          : await Geolocator.openAppSettings();
    } on PlatformException {
      // Nothing to open on this phone.
    }
  }
}
