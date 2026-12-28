import 'package:flutter_test/flutter_test.dart';
import 'package:rallytrack/core/api_failure.dart';

import 'support/fake_server.dart';

void main() {
  late MemoryTokens tokens;
  late int sessions;
  setUp(() {
    tokens = MemoryTokens('refresh-0');
    sessions = 0;
  });
  Reply renew() => ok(sessionJson(++sessions));

  Matcher failsWith(String code) => throwsA(isA<ApiFailure>().having((f) => f.code, 'code', code));

  test('requests that start together share one renewal', () async {
    final server = FakeServer((c) async {
      await Future<void>.delayed(const Duration(milliseconds: 5));
      return c.path == '/auth/refresh' ? renew() : ok([]);
    });
    final api = server.client(tokens);
    await Future.wait([api.get('/a'), api.get('/b'), api.get('/c')]);
    expect(server.to('/auth/refresh'), hasLength(1));
    expect(tokens.token, 'refresh-1');
    expect(server.to('/a').single.headers['Authorization'], 'Bearer access-1');
  });

  test('a refused access token is renewed and the request repeated once', () async {
    final server = FakeServer((c) {
      if (c.path == '/auth/refresh') return renew();
      return c.headers['Authorization'] == 'Bearer access-1' ? refuse(401, 'UNAUTHENTICATED') : ok('fine');
    });
    expect(await server.client(tokens).get('/a'), 'fine');
    expect(server.to('/a'), hasLength(2));
  });

  test('a refused refresh token ends the session', () async {
    var ended = 0;
    final server = FakeServer((_) => refuse(401, 'SESSION_EXPIRED'));
    final api = server.client(tokens)..onSessionEnded = () => ended++;
    await expectLater(api.get('/a'), failsWith(ApiFailure.sessionEnded));
    expect(ended, 1);
    expect(tokens.token, isNull);
  });

  test('a lost connection never ends the session', () async {
    var ended = 0;
    final server = FakeServer((_) => throw Offline());
    final api = server.client(tokens)..onSessionEnded = () => ended++;
    await expectLater(api.get('/a'), failsWith(ApiFailure.network));
    expect(ended, 0);
    expect(tokens.token, 'refresh-0');
  });

  test('error codes, fields and ids are read from the reply', () async {
    final server = FakeServer(
      (c) => c.path == '/auth/refresh'
          ? renew()
          : refuse(409, 'ALREADY_SUBMITTED', {'submissionId': 's9'}),
    );
    await expectLater(
      server.client(tokens).post('/submissions', {}),
      throwsA(isA<ApiFailure>().having((f) => f.submissionId, 'submissionId', 's9')),
    );
  });
}
