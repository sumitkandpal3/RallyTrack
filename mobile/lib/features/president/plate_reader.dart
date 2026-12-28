import 'dart:io';
import 'dart:typed_data';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:google_mlkit_text_recognition/google_mlkit_text_recognition.dart';

import '../../core/plate_finder.dart';

final plateReaderProvider = Provider((ref) {
  final reader = PlateReader();
  ref.onDispose(reader.close);
  return reader;
});

/// Reads the number plate in a photograph. This happens on the phone and needs
/// no connection; the photograph is not sent anywhere for it.
class PlateReader {
  static const _timeLimit = Duration(seconds: 10);

  /// Kept open between vehicles, because loading it is the slow part.
  late final _recognizer = TextRecognizer();
  bool _used = false;

  /// Loads the recognizer while the camera is open, so that the first photograph
  /// is read as quickly as the next ones.
  Future<void> prepare() async {
    if (_used) return;
    _used = true;
    const side = 64;
    final blank = Uint8List(side * side * 4)..fillRange(0, side * side * 4, 255);
    try {
      await _recognizer.processImage(InputImage.fromBitmap(bitmap: blank, width: side, height: side));
    } on Exception {
      // Reading the photograph will load it.
    }
  }

  /// Null when no number can be made out, for whatever reason.
  Future<String?> read(File photo) async {
    try {
      _used = true;
      final seen = await _recognizer.processImage(InputImage.fromFile(photo)).timeout(_timeLimit);
      return findPlate([
        for (final block in seen.blocks)
          for (final line in block.lines) (text: line.text, box: line.boundingBox),
      ]);
    } on Exception {
      return null; // The number can always be typed.
    }
  }

  void close() {
    if (_used) _recognizer.close().ignore();
  }
}
