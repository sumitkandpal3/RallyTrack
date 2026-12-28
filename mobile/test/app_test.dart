import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:rallytrack/app.dart';
import 'package:rallytrack/core/providers.dart';
import 'package:rallytrack/data/draft_store.dart';
import 'package:rallytrack/data/models.dart';
import 'package:rallytrack/features/president/camera.dart';
import 'package:rallytrack/features/president/locator.dart';
import 'package:rallytrack/features/president/plate_reader.dart';
import 'package:rallytrack/features/shared/home_screen.dart';
import 'package:geocoding/geocoding.dart' show Placemark;
import 'package:shared_preferences/shared_preferences.dart';

import 'support/fake_server.dart';

class FakeCamera extends Camera {
  CameraProblem? problem;
  String? path;
  @override
  Future<String?> take() async => problem == null ? path : throw problem!;
  @override
  Future<String?> recoverLost() async => null;
}

class FakeLocator extends Locator {
  /// One answer for each reading: a location or a problem. The last one repeats.
  List<Object> answers = [CapturedLocation.fromJson({...locationJson, 'address': null})];
  int asked = 0;

  @override
  Future<void> askPermission() async => asked++;
  @override
  Future<CapturedLocation> current() async {
    final answer = answers.length > 1 ? answers.removeAt(0) : answers.first;
    return switch (answer) {
      final Future<CapturedLocation> later => later,
      final CapturedLocation location => location,
      _ => throw answer,
    };
  }

  @override
  Future<String?> address(CapturedLocation at) async => 'Address at ${at.latitude}';
}

class FakePlateReader extends PlateReader {
  /// One answer for each photograph: a number, null or a later answer. The last one repeats.
  List<Object?> answers = [null];
  int photos = 0;
  @override
  Future<void> prepare() async {}
  @override
  Future<String?> read(File photo) async {
    photos++;
    final answer = answers.length > 1 ? answers.removeAt(0) : answers.first;
    return answer is Future<String?> ? await answer : answer as String?;
  }
}

/// Real file operations never finish inside a widget test.
class FakeDraftStore extends DraftStore {
  FakeDraftStore(super.prefs);
  int _photos = 0;
  @override
  Future<String> keepPhoto(String cameraPath) async => 'photo${++_photos}';
  @override
  Future<File> photo(String name) async => File('pubspec.yaml');
  @override
  Future<void> deletePhoto(String? name) async {}
}

CapturedLocation located({double latitude = 29.5, double accuracy = 8, bool mocked = false}) => CapturedLocation(
  latitude: latitude,
  longitude: 79.5,
  accuracyM: accuracy,
  locatedAt: DateTime.now(),
  mocked: mocked,
);

void main() {
  late FakeCamera camera;
  late FakeLocator locator;
  late FakePlateReader plates;
  setUp(() {
    camera = FakeCamera();
    locator = FakeLocator();
    plates = FakePlateReader();
  });

  Reply answer(Call c, {bool admin = false}) => switch (c.path) {
    '/auth/login' || '/auth/refresh' => ok(sessionJson(1, admin: admin)),
    '/auth/logout' => ok(null),
    '/campaigns' => page([campaignJson]),
    '/campaigns/c1/summary' => ok(summaryJson(admin: admin)),
    '/submissions' => page([submissionJson()]),
    '/submissions/s1' when c.method == 'DELETE' => ok(null),
    '/submissions/s1' => ok({
      ...submissionJson(flags: const ['HIGH_PASSENGER_COUNT']),
      'history': <Object>[],
    }),
    '/vehicle-types' => ok([vehicleTypeJson]),
    '/mandals' || '/users' => page([]),
    _ => refuse(404, 'NOT_FOUND'),
  };

  Future<FakeServer> start(
    WidgetTester tester, {
    bool signedIn = true,
    bool admin = false,
    String language = 'en',
    double textScale = 1,
    FakeServer? server,
    Map<String, Object> saved = const {},
  }) async {
    // A small, cheap phone: 360 x 640.
    tester.view.physicalSize = const Size(720, 1280);
    tester.view.devicePixelRatio = 2;
    tester.platformDispatcher.textScaleFactorTestValue = textScale;
    addTearDown(tester.view.reset);
    addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
    SharedPreferences.setMockInitialValues({'language': language, 'installed': true, ...saved});
    final preferences = await SharedPreferences.getInstance();
    final fake = server ?? FakeServer((c) => answer(c, admin: admin));
    await tester.pumpWidget(
      ProviderScope(
        retry: (_, _) => null,
        overrides: [
          preferencesProvider.overrideWithValue(preferences),
          apiProvider.overrideWithValue(fake.client(MemoryTokens(signedIn ? 'refresh-0' : null))),
          cameraProvider.overrideWithValue(camera),
          locatorProvider.overrideWithValue(locator),
          plateReaderProvider.overrideWithValue(plates),
          draftStoreProvider.overrideWithValue(FakeDraftStore(preferences)),
        ],
        child: const RallyTrackApp(),
      ),
    );
    await tester.pumpAndSettle();
    return fake;
  }

  testWidgets('a wrong password is explained and a right one opens the home screen', (tester) async {
    var correct = false;
    await start(
      tester,
      signedIn: false,
      server: FakeServer((c) => c.path == '/auth/login' && !correct ? refuse(401, 'INVALID_CREDENTIALS') : answer(c)),
    );
    await tester.enterText(find.byType(TextFormField).first, 'ramesh');
    await tester.enterText(find.byType(TextFormField).last, 'password');
    await tester.tap(find.text('Log in'));
    await tester.pumpAndSettle();
    expect(find.text('The username or password is not correct.'), findsOneWidget);
    correct = true;
    await tester.tap(find.text('Log in'));
    await tester.pumpAndSettle();
    expect(find.text('Vehicles registered by you'), findsOneWidget);
    expect(find.byType(NavigationDestination), findsNWidgets(3));
  });

  List<String?> homeTexts(WidgetTester tester) => tester
      .widgetList<Text>(find.descendant(of: find.byType(ListView), matching: find.byType(Text)))
      .map((t) => t.data)
      .toList();

  testWidgets('a member sees only their own number at home', (tester) async {
    await start(tester);
    expect(homeTexts(tester), ['3', 'Vehicles registered by you']);
    expect(find.text('Add Vehicle'), findsOneWidget);
  });

  testWidgets('the administrator sees vehicles per mandal as a pie and per member as bars', (tester) async {
    await start(tester, admin: true);
    expect(homeTexts(tester), [
      '12', 'Vehicles registered', //
      '2', 'Mandals', 'Haldwani', '9', '75%', 'Ramnagar', '3', '25%', //
      '4', 'Mandal members', //
      'Sunita', '6', 'Haldwani', 'Ramesh', '3', 'Haldwani', 'Mohan', '3', 'Ramnagar', 'Kavita', '0', 'Ramnagar',
    ]);
    final pie = tester
        .widgetList<CustomPaint>(find.byType(CustomPaint))
        .map((p) => p.painter)
        .whereType<PiePainter>()
        .single;
    expect(pie.values, [9, 3]);
    final bars = tester.widgetList<FractionallySizedBox>(
      find.descendant(of: find.byType(ListView), matching: find.byType(FractionallySizedBox)),
    );
    expect(bars.map((b) => b.widthFactor), [1, 0.5, 0.5, 0]);
    expect(find.text('Add Vehicle'), findsNothing);
  });

  testWidgets('a mandal and its members can be added from the campaign form', (tester) async {
    final mandals = [mandalJson('m1', 'Haldwani', members: 1)];
    final server = await start(
      tester,
      admin: true,
      server: FakeServer((c) {
        if (c.path == '/mandals' && c.method == 'POST') {
          mandals.add(mandalJson('m2', (c.body! as Map)['name'] as String));
          return ok(mandals.last);
        }
        if (c.path == '/mandals') return page(mandals);
        if (c.method == 'POST' && !c.path.startsWith('/auth')) return ok(<String, Object?>{});
        return answer(c, admin: true);
      }),
    );
    Finder field(String label) => find.widgetWithText(TextFormField, label);
    Future<void> tap(Finder finder) async {
      await tester.ensureVisible(finder);
      await tester.pumpAndSettle();
      await tester.tap(finder);
      await tester.pumpAndSettle();
    }

    await tap(find.text('Campaigns'));
    await tap(find.text('New campaign'));
    await tester.enterText(field('Campaign name'), 'Rally');
    await tester.enterText(field('Venue'), 'Ground');
    await tap(find.text('Date'));
    await tap(find.text('OK'));

    await tap(find.text('New mandal'));
    await tester.enterText(field('Name in English'), 'Ramnagar');
    await tap(find.text('Save'));
    expect(find.text('1 selected'), findsOneWidget);

    await tap(find.text('New mandal member'));
    await tester.enterText(field('Full name'), 'Mohan');
    await tester.enterText(field('Username'), 'mohan');
    await tester.enterText(field('Password'), 'long enough');
    await tap(find.text('Save'));
    expect(server.to('/users').singleWhere((c) => c.method == 'POST').body, containsPair('mandalId', 'm2'));

    expect(find.text('Rally'), findsOneWidget, reason: 'what was typed stays');
    // The confirmation covers the button for a moment.
    await tester.pump(const Duration(seconds: 5));
    await tap(find.text('Save'));
    final sent = server.to('/campaigns').singleWhere((c) => c.method == 'POST').body! as Map;
    expect(sent['name'], 'Rally');
    expect(sent['mandalIds'], ['m2']);
  });

  testWidgets('home lets someone with several campaigns switch in the title', (tester) async {
    await start(
      tester,
      server: FakeServer(
        (c) => switch (c.path) {
          '/campaigns' => page([
            campaignJson,
            {...campaignJson, 'id': 'c2', 'name': 'Vikas Yatra'},
          ]),
          '/campaigns/c2/summary' => ok({'vehicles': 77, 'presidents': <Object>[]}),
          _ => answer(c),
        },
      ),
    );
    await tester.tap(find.text('Jan Sabha'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Vikas Yatra'));
    await tester.pumpAndSettle();
    expect(find.text('77'), findsOneWidget);
  });

  testWidgets('the form asks for what is missing and sends nothing', (tester) async {
    final server = await start(tester);
    await tester.tap(find.text('Add Vehicle'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Submit vehicle'));
    await tester.pumpAndSettle();
    expect(find.text('Take a photograph of the vehicle.'), findsOneWidget);
    await tester.drag(find.byType(ListView).last, const Offset(0, -400));
    await tester.pumpAndSettle();
    expect(find.textContaining('Enter a valid vehicle number'), findsOneWidget);
    expect(find.text('Choose the vehicle type.'), findsOneWidget);
    expect(server.to('/submissions'), isEmpty);
    expect(find.textContaining(RegExp('gallery', caseSensitive: false)), findsNothing);
  });

  testWidgets('a refused camera permission is explained', (tester) async {
    camera.problem = CameraProblem.denied;
    await start(tester);
    await tester.tap(find.text('Add Vehicle'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Take photograph'));
    await tester.pumpAndSettle();
    expect(find.textContaining('Camera permission is off'), findsOneWidget);
  });

  Future<void> takePhoto(WidgetTester tester) async {
    camera.path = 'camera.jpg';
    await tester.tap(find.byIcon(Icons.add_a_photo_rounded));
    await tester.pumpAndSettle();
    await tester.tap(find.byIcon(Icons.photo_camera_rounded));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 100));
  }

  /// The open page itself, not a text field or chip row inside it.
  Finder openPage() => find.descendant(of: find.byType(ListView).last, matching: find.byType(Scrollable)).first;

  Future<void> show(WidgetTester tester, Finder finder) async {
    await tester.scrollUntilVisible(finder, 120, scrollable: openPage());
    await tester.pumpAndSettle();
  }

  String number(WidgetTester tester) =>
      tester.widget<TextFormField>(find.byType(TextFormField, skipOffstage: false).first).controller!.text;
  final numberField = find.widgetWithText(TextFormField, 'Vehicle number');

  Future<void> retake(WidgetTester tester) async {
    await tester.scrollUntilVisible(find.text('Retake'), -120, scrollable: openPage());
    await tester.pump();
    await tester.tap(find.text('Retake'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 100));
  }

  testWidgets('the number is read from the photograph and can be corrected', (tester) async {
    final reading = Completer<String?>();
    plates.answers = [reading.future];
    await start(tester);
    await takePhoto(tester);
    await tester.scrollUntilVisible(numberField, 120, scrollable: openPage());
    final spinner = find.descendant(of: numberField, matching: find.byType(CircularProgressIndicator));
    expect(spinner, findsOneWidget);
    expect(find.text('Reading the number plate…'), findsOneWidget);
    reading.complete('UK04AB1234');
    await tester.pumpAndSettle();
    expect(number(tester), 'UK04AB1234');
    expect(spinner, findsNothing);
    expect(find.textContaining('Read from the photograph'), findsOneWidget);
    await tester.enterText(numberField, 'UK04AB1235');
    await tester.pumpAndSettle();
    expect(number(tester), 'UK04AB1235');
    expect(find.textContaining('Read from the photograph'), findsNothing);
  });

  testWidgets('an unreadable plate leaves the choice to type or retake', (tester) async {
    plates.answers = [null, 'UK04AB1234'];
    await start(tester);
    await takePhoto(tester);
    await show(tester, find.textContaining('The number could not be read'));
    expect(number(tester), '');
    await retake(tester);
    await tester.pumpAndSettle();
    expect(number(tester), 'UK04AB1234');
  });

  testWidgets('a typed number is never overwritten', (tester) async {
    final slow = Completer<String?>();
    plates.answers = [slow.future, 'UK04XX9999'];
    await start(tester);
    await takePhoto(tester);
    await tester.scrollUntilVisible(numberField, 120, scrollable: openPage());
    await tester.enterText(numberField, 'UK04AB1234');
    slow.complete('UK04ZZ0001');
    await tester.pumpAndSettle();
    expect(number(tester), 'UK04AB1234');
    await retake(tester);
    await tester.pumpAndSettle();
    expect(number(tester), 'UK04AB1234');
    expect(plates.photos, 1);
  });

  testWidgets('a new photograph drops the number read from the old one', (tester) async {
    final late = Completer<String?>();
    plates.answers = ['UK04AB1234', late.future, null];
    await start(tester);
    await takePhoto(tester);
    await tester.pumpAndSettle();
    expect(number(tester), 'UK04AB1234');
    await retake(tester);
    expect(number(tester), '');
    await retake(tester);
    late.complete('UK04CD5678');
    await tester.pumpAndSettle();
    expect(number(tester), '', reason: 'the answer belonged to a photograph that was replaced');
    expect(find.textContaining('The number could not be read', skipOffstage: false), findsOneWidget);
  });

  testWidgets('a photograph shows when and where it was taken, and neither can be edited', (tester) async {
    await start(tester);
    await takePhoto(tester);
    await show(tester, find.text('Address at 29.2183'));
    expect(locator.asked, 1);
    expect(find.textContaining(RegExp(r'\d+:\d\d:\d\d\s[AP]M IST')), findsOneWidget);
    expect(find.text('29.218300, 79.513000 · Within 9 m'), findsOneWidget);
    expect(find.widgetWithText(TextFormField, 'Address at 29.2183'), findsNothing);
    expect(find.text('Get location'), findsNothing);
  });

  testWidgets('a refused location is explained and can be tried again', (tester) async {
    locator.answers = [LocationProblem.denied, located()];
    await start(tester);
    await takePhoto(tester);
    await show(tester, find.text('Get location'));
    expect(find.textContaining('Location permission is off'), findsOneWidget);
    await tester.tap(find.text('Get location'));
    await tester.pumpAndSettle();
    expect(locator.asked, 2);
    expect(find.text('Address at 29.5'), findsOneWidget);
    expect(find.textContaining('Location permission is off'), findsNothing);
  });

  testWidgets('a rough or simulated location is pointed out', (tester) async {
    locator.answers = [located(accuracy: 1500), located(accuracy: 20, mocked: true)];
    await start(tester);
    await takePhoto(tester);
    await show(tester, find.text('Get location'));
    expect(find.textContaining('The location is not exact'), findsOneWidget);
    await tester.tap(find.text('Get location'));
    await tester.pumpAndSettle();
    expect(find.textContaining('an app is supplying its location'), findsOneWidget);
  });

  testWidgets('a retaken photograph gets its own location, not a late answer for the old one', (tester) async {
    final late = Completer<CapturedLocation>();
    locator.answers = [late.future, located(latitude: 30.1)];
    await start(tester);
    await takePhoto(tester);
    await tester.scrollUntilVisible(find.text('Retake'), 120, scrollable: openPage());
    expect(find.text('Getting location…'), findsOneWidget);
    // The spinner keeps moving, so this never "settles".
    await tester.pump(const Duration(milliseconds: 100));
    await tester.tap(find.text('Retake'));
    await tester.pumpAndSettle();
    late.complete(located(latitude: 11.1));
    await tester.pumpAndSettle();
    expect(find.text('Address at 30.1'), findsOneWidget);
    expect(find.textContaining('11.1'), findsNothing);
  });

  testWidgets('sending without a location needs a clear yes', (tester) async {
    locator.answers = [LocationProblem.unavailable];
    final server = await start(tester);
    await takePhoto(tester);
    await show(tester, find.text('Bolero'));
    await tester.enterText(find.byType(TextFormField).first, 'UK04AB1234');
    await tester.tap(find.text('Bolero'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Submit vehicle'));
    await tester.pump(const Duration(milliseconds: 500));
    expect(find.textContaining('is not recorded'), findsOneWidget);
    await tester.tap(find.widgetWithText(TextButton, 'Cancel'));
    await tester.pumpAndSettle();
    expect(server.calls.where((c) => c.method == 'POST' && c.path.contains('/images')), isEmpty);
    expect(find.text('Submit vehicle'), findsOneWidget);
  });

  testWidgets('an old photograph cannot be given a new location', (tester) async {
    final draft = Draft(userId: 'user-1', campaignId: 'c1')
      ..replacePhoto('p', capturedAt: DateTime.now().subtract(const Duration(hours: 1)));
    await start(tester, saved: {'vehicle_draft': jsonEncode(draft.toJson())});
    await tester.tap(find.text('Continue'));
    await tester.pumpAndSettle();
    await show(tester, find.textContaining('Too much time has passed'));
    expect(find.text('Get location'), findsNothing);
  });

  testWidgets('the administrator compares the times and opens the map', (tester) async {
    Object? opened;
    tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
      const MethodChannel('plugins.flutter.io/url_launcher'),
      (call) async {
        opened = (call.arguments as Map)['url'];
        return true;
      },
    );
    await start(
      tester,
      admin: true,
      server: FakeServer(
        (c) => c.path == '/submissions/s1'
            ? ok({...submissionJson(flags: const ['CAPTURE_TIME_GAP']), 'photo': photoJson()})
            : c.path == '/submissions'
            ? page([
                submissionJson(flags: const ['CAPTURE_TIME_GAP']),
              ])
            : answer(c, admin: true),
      ),
    );
    await tester.tap(find.text('Vehicles'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('UK04AB1234').last);
    await tester.pumpAndSettle();
    expect(find.textContaining('are far apart'), findsOneWidget);
    await show(tester, find.text('View on Map'));
    for (final text in [
      RegExp(r'28 Dec 2026|Dec 28, 2026.*10:30:00'),
      RegExp('12:05:00'),
      RegExp('1 h 35 min'),
      RegExp('Nainital Road, Haldwani'),
      RegExp('Within 9 m'),
    ]) {
      expect(find.textContaining(text), findsAtLeast(1), reason: '$text');
    }
    await tester.tap(find.text('View on Map'));
    await tester.pumpAndSettle();
    expect(opened, 'https://www.google.com/maps/search/?api=1&query=29.2183%2C79.513');
  });

  testWidgets('the administrator can list only entries with a place or time warning', (tester) async {
    final server = await start(tester, admin: true);
    await tester.tap(find.text('Vehicles'));
    await tester.pumpAndSettle();
    await tester.ensureVisible(find.widgetWithText(ChoiceChip, 'Check place or time'));
    await tester.pumpAndSettle();
    await tester.tap(find.widgetWithText(ChoiceChip, 'Check place or time'));
    await tester.pumpAndSettle();
    expect(server.to('/submissions').last.query, containsPair('photoWarning', true));
  });

  test('an address is built without repeating its parts', () {
    expect(
      Locator.describe(const Placemark(street: 'Nainital Rd, Haldwani, Uttarakhand 263139, India', locality: 'Haldwani')),
      'Nainital Rd, Haldwani, Uttarakhand 263139, India',
    );
    expect(
      Locator.describe(const Placemark(street: 'Nainital Rd', locality: 'Haldwani', postalCode: '263139')),
      'Nainital Rd, Haldwani, 263139',
    );
    expect(Locator.describe(const Placemark(street: ' ')), isNull);
  });

  testWidgets('the photograph details fit in Hindi with large text', (tester) async {
    locator.answers = [located(accuracy: 1500)];
    await start(tester, language: 'hi', textScale: 1.4);
    await takePhoto(tester);
    await show(tester, find.byIcon(Icons.my_location_rounded));
    expect(find.text('Address at 29.5'), findsOneWidget);
  });

  testWidgets('typed details survive leaving the form', (tester) async {
    await start(tester);
    await tester.tap(find.text('Add Vehicle'));
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextFormField).first, 'uk 04 ab 7777');
    await tester.pageBack();
    await tester.pumpAndSettle();
    expect(find.text('You have an unsent vehicle'), findsOneWidget);
    expect(find.text('UK04AB7777'), findsOneWidget);
    await tester.tap(find.text('Continue'));
    await tester.pumpAndSettle();
    expect(find.widgetWithText(TextFormField, 'UK04AB7777'), findsOneWidget);
  });

  testWidgets('an entry needs no approval and can be removed by the administrator', (tester) async {
    final server = await start(tester, admin: true);
    expect(find.byType(NavigationDestination), findsNWidgets(4));
    await tester.tap(find.text('Vehicles'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('UK04AB1234').last);
    await tester.pumpAndSettle();
    expect(find.text('Approve'), findsNothing);
    expect(find.textContaining('unusually high'), findsOneWidget);
    await tester.tap(find.text('Remove vehicle'));
    // The button keeps spinning behind the dialog, so this never "settles".
    await tester.pump(const Duration(milliseconds: 500));
    expect(server.calls.where((c) => c.method == 'DELETE'), isEmpty);
    await tester.tap(find.widgetWithText(FilledButton, 'Remove vehicle').last);
    await tester.pumpAndSettle();
    expect(server.calls.singleWhere((c) => c.method == 'DELETE').query, {'version': 1});
    expect(find.text('Vehicle details'), findsNothing);
  });

  testWidgets('a vehicle is registered at once, and a taken number is explained', (tester) async {
    var taken = true;
    await start(
      tester,
      server: FakeServer(
        (c) => switch (c.path) {
          '/campaigns/c1/images' => ok({'id': 'i1'}),
          '/submissions' when c.method == 'POST' =>
            taken ? refuse(409, 'VEHICLE_ALREADY_REGISTERED') : ok(submissionJson(flags: const ['MOCK_LOCATION'])),
          _ => answer(c),
        },
      ),
    );
    await takePhoto(tester);
    await show(tester, find.text('Bolero'));
    await tester.enterText(find.byType(TextFormField).first, 'UK04AB1234');
    await tester.tap(find.text('Bolero'));
    await tester.pumpAndSettle();
    // Reading the photograph file needs real time.
    Future<void> submit() async {
      await tester.runAsync(() async {
        await tester.tap(find.text('Submit vehicle'));
        for (var i = 0; i < 20; i++) {
          await tester.pump(const Duration(milliseconds: 50));
          await Future<void>.delayed(const Duration(milliseconds: 20));
        }
      });
      await tester.pumpAndSettle();
    }

    await submit();
    expect(find.textContaining('already registered in this campaign'), findsOneWidget);
    expect(find.textContaining('You can submit it again'), findsNothing);
    taken = false;
    await submit();
    expect(find.text('Vehicle registered'), findsOneWidget);
    expect(find.textContaining('false location'), findsNothing);
  });

  testWidgets('logging out returns to the login screen', (tester) async {
    await start(tester);
    await tester.tap(find.text('Profile'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Log out'));
    await tester.pumpAndSettle();
    await tester.tap(find.widgetWithText(FilledButton, 'Log out'));
    await tester.pumpAndSettle();
    expect(find.text('Username or mobile number'), findsOneWidget);
  });

  testWidgets('a lost connection offers to try again', (tester) async {
    var online = false;
    await start(
      tester,
      server: FakeServer((c) => online || c.path.startsWith('/auth') ? answer(c) : throw Offline()),
    );
    expect(find.textContaining('No connection'), findsOneWidget);
    online = true;
    await tester.tap(find.text('Try again'));
    await tester.pumpAndSettle();
    expect(find.text('Add Vehicle'), findsOneWidget);
  });

  testWidgets('a vehicle can be prepared offline, even if the app was opened offline', (tester) async {
    var online = false;
    await start(tester, server: FakeServer((c) => online || c.path.startsWith('/auth') ? answer(c) : throw Offline()));
    online = true;
    await tester.tap(find.text('Try again'));
    await tester.pumpAndSettle();
    online = false;
    await tester.fling(find.text('Vehicles registered by you'), const Offset(0, 400), 1000);
    await tester.pumpAndSettle();
    await tester.tap(find.text('Add Vehicle'));
    await tester.pumpAndSettle();
    await tester.drag(find.byType(ListView).last, const Offset(0, -300));
    await tester.pumpAndSettle();
    expect(find.text('Bolero'), findsOneWidget);
  });

  // Overflowing text fails a widget test, so walking the screens is the check.
  for (final admin in [false, true]) {
    testWidgets('every tab fits in Hindi with large text (admin: $admin)', (tester) async {
      await start(tester, admin: admin, language: 'hi', textScale: 1.4);
      final count = tester.widgetList(find.byType(NavigationDestination)).length;
      for (var i = 0; i < count; i++) {
        await tester.tap(find.byType(NavigationDestination).at(i));
        await tester.pumpAndSettle();
      }
      expect(find.textContaining(RegExp('[ऀ-ॿ]')), findsWidgets);
    });
  }

  test('Hindi and English have the same strings, and Hindi is translated', () {
    Map<String, dynamic> read(String code) =>
        jsonDecode(File('lib/l10n/app_$code.arb').readAsStringSync()) as Map<String, dynamic>;
    final (en, hi) = (read('en'), read('hi'));
    final keys = en.keys.where((k) => !k.startsWith('@')).toSet();
    expect(hi.keys.where((k) => !k.startsWith('@')).toSet(), keys);
    const same = {'appTitle', 'registrationHint', 'historyBy'};
    expect(keys.where((k) => en[k] == hi[k]).toSet(), same);
  });
}
