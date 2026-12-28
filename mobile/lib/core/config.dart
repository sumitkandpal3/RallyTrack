import 'package:flutter/foundation.dart';

/// Set at build time with `--dart-define-from-file=config/<name>.json`.
const apiBaseUrl = String.fromEnvironment('API_BASE_URL');

/// Fails at startup instead of sending passwords over an unprotected connection.
void checkConfig() {
  final uri = Uri.tryParse(apiBaseUrl);
  if (uri == null || !uri.hasAuthority) {
    throw StateError('API_BASE_URL is missing. See the README for build commands.');
  }
  if (kReleaseMode && uri.scheme != 'https') {
    throw StateError('Release builds must use an https API_BASE_URL.');
  }
}
