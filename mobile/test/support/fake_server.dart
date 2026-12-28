import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:dio/dio.dart';
import 'package:rallytrack/core/api_client.dart';

class MemoryTokens implements RefreshTokenStore {
  MemoryTokens([this.token]);
  String? token;
  @override
  Future<String?> read() async => token;
  @override
  Future<void> write(String token) async => this.token = token;
  @override
  Future<void> clear() async => token = null;
}

typedef Call = ({String method, String path, Object? body, Map<String, dynamic> headers, Map<String, dynamic> query});
typedef Reply = (int status, Object? body);

/// Thrown by a handler to act like a lost connection.
class Offline implements Exception {}

/// Answers requests in memory and records them.
class FakeServer implements HttpClientAdapter {
  FakeServer(this.handler);

  FutureOr<Reply> Function(Call call) handler;
  final calls = <Call>[];

  Iterable<Call> to(String path) => calls.where((c) => c.path == path);

  ApiClient client(RefreshTokenStore tokens) =>
      ApiClient(ApiClient.createDio('http://test')..httpClientAdapter = this, tokens);

  @override
  Future<ResponseBody> fetch(RequestOptions o, Stream<Uint8List>? stream, Future<void>? cancel) async {
    await stream?.drain<void>();
    final call = (
      method: o.method,
      path: o.path,
      body: o.data as Object?,
      headers: o.headers,
      query: o.queryParameters,
    );
    calls.add(call);
    final Reply reply;
    try {
      reply = await handler(call);
    } on Offline {
      throw const SocketException('offline');
    }
    return ResponseBody.fromString(
      jsonEncode(reply.$2),
      reply.$1,
      headers: {
        Headers.contentTypeHeader: [Headers.jsonContentType],
      },
    );
  }

  @override
  void close({bool force = false}) {}
}

Reply ok(Object? data) => (200, {'data': data});
Reply page(List<Object?> items) => (
  200,
  {
    'data': items,
    'meta': {'total': items.length, 'page': 1, 'pageSize': 25},
  },
);
Reply refuse(int status, String code, [Object? details]) => (
  status,
  {
    'error': {'code': code, 'message': code, 'details': details, 'requestId': 'r'},
  },
);

Map<String, Object?> userJson({bool admin = false}) => {
  'id': admin ? 'admin-1' : 'user-1',
  'name': admin ? 'Anita' : 'Ramesh',
  'username': admin ? 'admin' : 'ramesh',
  'mobile': null,
  'role': admin ? 'ADMIN' : 'MANDAL_PRESIDENT',
  'mandal': admin ? null : {'id': 'm1', 'name': 'Haldwani', 'nameHi': 'हल्द्वानी'},
};

Map<String, Object?> sessionJson(int n, {bool admin = false}) => {
  'accessToken': 'access-$n',
  'expiresIn': 900,
  'refreshToken': 'refresh-$n',
  'user': userJson(admin: admin),
};

Map<String, Object?> submissionJson({
  String id = 's1',
  List<String> flags = const [],
  String number = 'UK04AB1234',
}) => {
  'id': id,
  'registrationNumber': number,
  'status': 'APPROVED',
  'flags': flags,
  'reportedPassengers': 7,
  'expectedOccupancy': 6,
  'remarks': null,
  'version': 1,
  'createdAt': '2026-12-28T06:30:00.000Z',
  'updatedAt': '2026-12-28T06:30:00.000Z',
  'campaign': {'id': 'c1', 'name': 'Jan Sabha', 'status': 'ACTIVE'},
  'mandal': {'id': 'm1', 'name': 'Haldwani', 'nameHi': 'हल्द्वानी'},
  'vehicleType': {'id': 't1', 'nameEn': 'Bolero', 'nameHi': 'बोलेरो'},
  'submittedBy': {'id': 'user-1', 'name': 'Ramesh'},
  'photo': null,
};

const locationJson = {
  'latitude': 29.2183,
  'longitude': 79.513,
  'accuracyM': 8.4,
  'locatedAt': '2026-12-28T05:00:04.000Z',
  'mocked': false,
  'address': 'Nainital Road, Haldwani',
};

/// As returned for a single entry: taken at 10:30 and submitted at 12:05 in India.
Map<String, Object?> photoJson({Map<String, Object?>? location = locationJson}) => {
  'id': 'i1',
  'available': false,
  'capturedAt': '2026-12-28T05:00:00.000Z',
  'submittedAt': '2026-12-28T06:35:00.000Z',
  'location': location,
};

const _haldwani = {'id': 'm1', 'name': 'Haldwani', 'nameHi': 'हल्द्वानी'};
const _ramnagar = {'id': 'm2', 'name': 'Ramnagar', 'nameHi': 'रामनगर'};

/// As the server answers an administrator, and a member.
Map<String, Object?> summaryJson({bool admin = false}) => admin
    ? {
        'vehicles': 12,
        'mandals': [
          {..._haldwani, 'vehicles': 9},
          {..._ramnagar, 'vehicles': 3},
        ],
        'presidents': [
          {'name': 'Sunita', 'mandal': _haldwani, 'vehicles': 6},
          {'name': 'Ramesh', 'mandal': _haldwani, 'vehicles': 3},
          {'name': 'Mohan', 'mandal': _ramnagar, 'vehicles': 3},
          {'name': 'Kavita', 'mandal': _ramnagar, 'vehicles': 0},
        ],
      }
    : {
        'vehicles': 3,
        'presidents': [
          {'name': 'Ramesh', 'mandal': _haldwani, 'vehicles': 3},
        ],
      };
Map<String, Object?> mandalJson(String id, String name, {int members = 0}) => {
  'id': id,
  'name': name,
  'nameHi': null,
  'isActive': true,
  'memberCount': members,
};
const campaignJson = {
  'id': 'c1',
  'name': 'Jan Sabha',
  'date': '2027-01-10',
  'venue': 'Ramlila Ground',
  'description': null,
  'status': 'ACTIVE',
};
const vehicleTypeJson = {
  'id': 't1',
  'code': 'BOLERO',
  'nameEn': 'Bolero',
  'nameHi': 'बोलेरो',
  'expectedOccupancy': 6,
  'sortOrder': 10,
  'isActive': true,
};
