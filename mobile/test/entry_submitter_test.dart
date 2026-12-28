import 'dart:io';

import 'package:dio/dio.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:rallytrack/core/api_failure.dart';
import 'package:rallytrack/data/draft_store.dart';
import 'package:rallytrack/data/models.dart';
import 'package:rallytrack/features/president/entry_submitter.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'support/fake_server.dart';

const _images = '/campaigns/c1/images';

void main() {
  late Directory dir;
  late DraftStore drafts;
  late Draft draft;

  setUp(() async {
    SharedPreferences.setMockInitialValues({});
    dir = Directory.systemTemp.createTempSync('rallytrack-test');
    drafts = DraftStore(await SharedPreferences.getInstance(), directory: () async => dir);
    final camera = File('${dir.path}/camera.jpg')..writeAsBytesSync([1, 2, 3]);
    draft = Draft(userId: 'user-1', campaignId: 'c1')
      ..replacePhoto(await drafts.keepPhoto(camera.path), capturedAt: DateTime.utc(2026, 12, 28, 5))
      ..registration = 'UK04AB1234'
      ..vehicleTypeId = 't1'
      ..passengers = '7';
    await drafts.save(draft);
  });
  tearDown(() => dir.deleteSync(recursive: true));

  EntrySubmitter submitter(FakeServer server) =>
      EntrySubmitter(server.client(MemoryTokens('refresh-0')), drafts);
  Reply basics(Call c, Reply Function() otherwise) =>
      c.path == '/auth/refresh' ? ok(sessionJson(1)) : otherwise();
  String? keyOf(Call c) => c.headers['Idempotency-Key'] as String?;

  test('sends the photograph, then the form, then forgets the draft', () async {
    final server = FakeServer(
      (c) => basics(c, () => c.path == _images ? ok({'id': 'i1'}) : ok(submissionJson())),
    );
    await submitter(server).create(draft, (_) {});
    expect(server.calls.map((c) => c.path), ['/auth/refresh', _images, '/submissions']);
    expect(server.to('/submissions').single.body, containsPair('reportedPassengers', 7));
    expect(drafts.read('user-1'), isNull);
    expect(dir.listSync(), isEmpty);
  });

  test('keeps the draft when the upload fails and repeats it with the same key', () async {
    var online = false;
    final server = FakeServer(
      (c) => basics(c, () {
        if (c.path != _images) return ok(submissionJson());
        return online ? ok({'id': 'i1'}) : throw Offline();
      }),
    );
    await expectLater(submitter(server).create(draft, (_) {}), throwsA(isA<ApiFailure>()));
    final saved = drafts.read('user-1')!;
    expect(saved.registration, 'UK04AB1234');
    online = true;
    // As after closing and reopening the app.
    await submitter(server).create(saved, (_) {});
    expect(server.to(_images).map(keyOf).toSet(), hasLength(1));
  });

  test('does not upload the photograph again when only the form failed', () async {
    var online = false;
    final server = FakeServer(
      (c) => basics(c, () {
        if (c.path == _images) return ok({'id': 'i1'});
        return online ? ok(submissionJson()) : throw Offline();
      }),
    );
    await expectLater(submitter(server).create(draft, (_) {}), throwsA(isA<ApiFailure>()));
    online = true;
    await submitter(server).create(drafts.read('user-1')!, (_) {});
    expect(server.to(_images), hasLength(1));
    expect(server.to('/submissions').map(keyOf).toSet(), hasLength(1));
  });

  test('uploads again when the server has already cleaned the photograph up', () async {
    draft.imageId = 'expired';
    final server = FakeServer(
      (c) => basics(c, () {
        if (c.path == _images) return ok({'id': 'i2'});
        final body = c.body! as Map;
        return body['imageId'] == 'i2' ? ok(submissionJson()) : refuse(409, 'PHOTO_NOT_AVAILABLE');
      }),
    );
    await submitter(server).create(draft, (_) {});
    expect(server.to(_images), hasLength(1));
    expect(server.to('/submissions'), hasLength(2));
  });

  test('a correction without a new photograph sends only the form', () async {
    final server = FakeServer((c) => basics(c, () => ok(submissionJson())));
    final original = Submission.fromJson(submissionJson());
    final edit = Draft(userId: 'user-1', campaignId: 'c1')..registration = 'UK04AB9999';
    await submitter(server).correct(original, edit, (_) {});
    final body = server.to('/submissions/s1').single.body! as Map;
    expect(body, containsPair('version', 1));
    expect(body.containsKey('imageId'), isFalse);
  });

  Map<String, String> fieldsOf(Call c) => Map.fromEntries((c.body! as FormData).fields);

  test('sends the capture time and location with the photograph', () async {
    final server = FakeServer((c) => basics(c, () => c.path == _images ? ok({'id': 'i1'}) : ok(submissionJson())));
    draft.location = CapturedLocation.fromJson(locationJson);
    await drafts.save(draft);
    // As after closing and reopening the app.
    await submitter(server).create(drafts.read('user-1')!, (_) {});
    expect(fieldsOf(server.to(_images).single), {
      'capturedAt': '2026-12-28T05:00:00.000Z',
      'latitude': '29.2183000',
      'longitude': '79.5130000',
      'accuracy': '8.4',
      'locatedAt': '2026-12-28T05:00:04.000Z',
      'mocked': 'false',
      'address': 'Nainital Road, Haldwani',
    });
  });

  test('sends only the time when there is no location', () async {
    final server = FakeServer((c) => basics(c, () => c.path == _images ? ok({'id': 'i1'}) : ok(submissionJson())));
    await submitter(server).create(draft, (_) {});
    expect(fieldsOf(server.to(_images).single).keys, ['capturedAt']);
  });

  test('a location found after a failed attempt is uploaded, not lost to the earlier upload', () async {
    var online = false;
    final server = FakeServer(
      (c) => basics(c, () {
        if (c.path == _images) return ok({'id': 'i1'});
        return online ? ok(submissionJson()) : throw Offline();
      }),
    );
    await expectLater(submitter(server).create(draft, (_) {}), throwsA(isA<ApiFailure>()));
    online = true;
    draft.location = CapturedLocation.fromJson(locationJson);
    await submitter(server).create(draft, (_) {});
    expect(server.to(_images).map(keyOf).toSet(), hasLength(2));
    expect(fieldsOf(server.to(_images).last), contains('latitude'));
  });

  test('a new photograph starts without the location of the old one', () {
    draft.location = CapturedLocation.fromJson(locationJson);
    draft.replacePhoto('new.jpg', capturedAt: DateTime.now());
    expect(draft.location, isNull);
    expect(draft.canStillLocate, isTrue);
    draft.capturedAt = DateTime.now().subtract(const Duration(minutes: 6));
    expect(draft.canStillLocate, isFalse);
  });

  test('a photograph handed over after a restart needs a recent camera session', () async {
    final file = File('${dir.path}/lost.jpg')..writeAsBytesSync([1]);
    expect(drafts.recoveredCaptureTime(file), isNull);
    await drafts.cameraOpened();
    expect(DateTime.now().difference(drafts.recoveredCaptureTime(file)!).inSeconds, lessThan(5));
    SharedPreferences.setMockInitialValues({
      'camera_opened': DateTime.now().subtract(const Duration(minutes: 11)).millisecondsSinceEpoch,
    });
    final later = DraftStore(await SharedPreferences.getInstance(), directory: () async => dir);
    expect(later.recoveredCaptureTime(file), isNull);
  });

  test('a draft is never shown to another person', () {
    expect(drafts.read('someone-else'), isNull);
  });
}
