import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'app.dart';
import 'core/config.dart';
import 'core/providers.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  checkConfig();
  runApp(
    ProviderScope(
      // Errors are shown with a "try again" button instead of retrying silently.
      retry: (_, _) => null,
      overrides: [preferencesProvider.overrideWithValue(await SharedPreferences.getInstance())],
      child: const RallyTrackApp(),
    ),
  );
}
