import 'package:dio/dio.dart';

import 'api_failure.dart';

typedef Json = Map<String, dynamic>;

/// Where the refresh token lives between launches.
abstract interface class RefreshTokenStore {
  Future<String?> read();
  Future<void> write(String token);
  Future<void> clear();
}

/// Sends requests with the current access token and renews it when needed.
/// Only the refresh token is ever written to storage.
class ApiClient {
  ApiClient(this._dio, this._tokens);

  final Dio _dio;
  final RefreshTokenStore _tokens;

  /// Called when the server no longer accepts the session.
  void Function()? onSessionEnded;

  String? _accessToken;
  DateTime _expiresAt = DateTime(0);
  Future<Json>? _refreshing;

  static Dio createDio(String baseUrl) => Dio(
    BaseOptions(
      baseUrl: baseUrl,
      connectTimeout: const Duration(seconds: 15),
      sendTimeout: const Duration(seconds: 120),
      receiveTimeout: const Duration(seconds: 40),
    ),
  );

  Future<Json> login(String identifier, String password) => _guard(() async {
    final res = await _dio.post<Json>('/auth/login', data: {'identifier': identifier, 'password': password});
    return _adopt(res.data!['data'] as Json);
  });

  /// Starts using a session returned by the server. Returns the signed-in user.
  Future<Json> _adopt(Json session) async {
    await _tokens.write(session['refreshToken'] as String);
    _accessToken = session['accessToken'] as String;
    _expiresAt = DateTime.now().add(Duration(seconds: session['expiresIn'] as int));
    return session['user'] as Json;
  }

  Future<Json> changePassword(String current, String next) async {
    final session = await post('/me/password', {'currentPassword': current, 'newPassword': next});
    return _adopt(session as Json);
  }

  Future<bool> get hasSession async => await _tokens.read() != null;

  /// Renews the session and returns the user. Requests that expire together share
  /// one renewal: a refresh token works only once.
  Future<Json> refresh() => _refreshing ??= _refresh().whenComplete(() => _refreshing = null);

  Future<Json> _refresh() => _guard(() async {
    final token = await _tokens.read();
    if (token == null) throw const ApiFailure(ApiFailure.sessionEnded);
    try {
      final res = await _dio.post<Json>('/auth/refresh', data: {'refreshToken': token});
      return await _adopt(res.data!['data'] as Json);
    } on DioException catch (e) {
      // Only a clear refusal ends the session; a bad connection never does.
      if (e.response?.statusCode != 401) rethrow;
      await forget();
      onSessionEnded?.call();
      throw const ApiFailure(ApiFailure.sessionEnded);
    }
  });

  Future<void> logout() async {
    final token = await _tokens.read();
    await forget();
    if (token == null) return;
    try {
      await _dio.post<Object>('/auth/logout', data: {'refreshToken': token});
    } on DioException {
      // Offline: the phone has already forgotten the session, which is what matters here.
    }
  }

  Future<void> forget() async {
    _accessToken = null;
    await _tokens.clear();
  }

  Future<T> _guard<T>(Future<T> Function() run) async {
    try {
      return await run();
    } catch (e) {
      throw ApiFailure.from(e);
    }
  }

  /// [run] may be called twice, so it must build its request body itself.
  Future<Response<T>> _send<T>(Future<Response<T>> Function(Options options) run, [Options? options]) =>
      _guard(() async {
        if (_accessToken == null || DateTime.now().isAfter(_expiresAt.subtract(const Duration(seconds: 30)))) {
          await refresh();
        }
        Options authorized() {
          final o = options ?? Options();
          return o.copyWith(headers: {...?o.headers, 'Authorization': 'Bearer $_accessToken'});
        }

        final used = _accessToken;
        try {
          return await run(authorized());
        } on DioException catch (e) {
          if (e.response?.statusCode != 401) rethrow;
          if (_accessToken == used) await refresh();
          return await run(authorized());
        }
      });

  Future<Object?> get(String path, [Json? query]) async =>
      (await _send<Json>((o) => _dio.get(path, queryParameters: _clean(query), options: o))).data!['data'];

  /// One page, with its total.
  Future<({List<Json> items, int total})> getPage(String path, Json query) async {
    final body = (await _send<Json>(
      (o) => _dio.get(path, queryParameters: _clean(query), options: o),
    )).data!;
    return (
      items: (body['data'] as List).cast<Json>(),
      total: (body['meta'] as Json)['total'] as int,
    );
  }

  Future<Object?> post(String path, Json body, {String? idempotencyKey}) async => (await _send<Json>(
    (o) => _dio.post(path, data: body, options: o),
    _idempotent(idempotencyKey),
  )).data!['data'];

  Future<Object?> patch(String path, Json body) async =>
      (await _send<Json>((o) => _dio.patch(path, data: body, options: o))).data!['data'];

  Future<void> delete(String path, [Json? query]) =>
      _send<Json>((o) => _dio.delete(path, queryParameters: query, options: o));

  Future<Json> uploadPhoto(
    String path,
    String filePath, {
    required String idempotencyKey,
    Map<String, String> fields = const {},
    void Function(int sent, int total)? onProgress,
  }) async => (await _send<Json>(
    (o) async => _dio.post(
      path,
      data: FormData.fromMap({
        ...fields,
        'photo': await MultipartFile.fromFile(
          filePath,
          filename: 'vehicle.jpg',
          contentType: DioMediaType('image', 'jpeg'),
        ),
      }),
      options: o,
      onSendProgress: onProgress,
    ),
    _idempotent(idempotencyKey),
  )).data!['data'] as Json;

  Future<List<int>> getBytes(String path, [Json? query]) async => (await _send<List<int>>(
    (o) => _dio.get(path, queryParameters: query, options: o),
    Options(responseType: ResponseType.bytes),
  )).data!;

  static Json? _clean(Json? query) => query == null ? null : ({...query}..removeWhere((_, v) => v == null || v == ''));

  static Options? _idempotent(String? key) => key == null ? null : Options(headers: {'Idempotency-Key': key});
}
