import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:image_picker/image_picker.dart';

enum CameraProblem { denied, unavailable }

final cameraProvider = Provider((_) => Camera());

/// Takes a new photograph with the phone's camera. There is deliberately no way
/// to choose an existing picture.
class Camera {
  final _picker = ImagePicker();

  /// Returns a temporary file path, or null when the person went back.
  /// Throws a [CameraProblem] when no photograph can be taken.
  Future<String?> take() async {
    try {
      final file = await _picker.pickImage(
        source: ImageSource.camera,
        preferredCameraDevice: CameraDevice.rear,
        // Small enough for weak networks, sharp enough to read a number plate.
        maxWidth: 2048,
        maxHeight: 2048,
        imageQuality: 85,
        requestFullMetadata: false,
      );
      return file?.path;
    } on PlatformException catch (e) {
      throw e.code.startsWith('camera_access') ? CameraProblem.denied : CameraProblem.unavailable;
    } on StateError {
      throw CameraProblem.unavailable;
    }
  }

  Future<String?> recoverLost() async {
    try {
      return (await _picker.retrieveLostData()).file?.path;
    } on UnimplementedError {
      return null; // Only Android needs this.
    } on PlatformException {
      return null;
    }
  }
}
