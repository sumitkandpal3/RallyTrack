import 'dart:convert';
import 'dart:typed_data';
import 'dart:ui';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../data/draft_store.dart';
import '../data/models.dart';
import 'api_client.dart';
import 'api_failure.dart';
import 'config.dart';

/// Replaced in main() once preferences are loaded.
final preferencesProvider = Provider<SharedPreferences>((_) => throw UnimplementedError());

class SecureTokenStore implements RefreshTokenStore {
  const SecureTokenStore();

  static const _key = 'refresh_token';
  static const _storage = FlutterSecureStorage(
    iOptions: IOSOptions(accessibility: KeychainAccessibility.first_unlock_this_device),
  );

  @override
  Future<String?> read() => _storage.read(key: _key);
  @override
  Future<void> write(String token) => _storage.write(key: _key, value: token);
  @override
  Future<void> clear() => _storage.delete(key: _key);
}

final tokenStoreProvider = Provider<RefreshTokenStore>((_) => const SecureTokenStore());

final apiProvider = Provider<ApiClient>(
  (ref) => ApiClient(ApiClient.createDio(apiBaseUrl), ref.watch(tokenStoreProvider)),
);

final draftStoreProvider = Provider((ref) => DraftStore(ref.watch(preferencesProvider)));

// --- Language ----------------------------------------------------------------

final localeProvider = NotifierProvider<LocaleController, Locale>(LocaleController.new);

class LocaleController extends Notifier<Locale> {
  static const _key = 'language';

  @override
  Locale build() {
    final code = ref.watch(preferencesProvider).getString(_key) ?? PlatformDispatcher.instance.locale.languageCode;
    return Locale(code == 'hi' ? 'hi' : 'en');
  }

  void choose(String code) {
    state = Locale(code);
    ref.read(preferencesProvider).setString(_key, code);
  }
}

// --- Session -----------------------------------------------------------------

class SessionState {
  const SessionState(this.user, {this.ended = false});
  final AppUser? user;

  /// True when the server ended the session, so the login screen can say why.
  final bool ended;
}

final sessionProvider = AsyncNotifierProvider<SessionController, SessionState>(SessionController.new);

/// The signed-in user. Provided by [RallyTrackApp] to screens that exist only
/// while someone is signed in, so they never have to handle "nobody".
final userProvider = Provider<AppUser>((_) => throw StateError('Nobody is signed in'), dependencies: const []);

class SessionController extends AsyncNotifier<SessionState> {
  static const _userKey = 'user';
  static const _installedKey = 'installed';

  ApiClient get _api => ref.read(apiProvider);
  SharedPreferences get _prefs => ref.read(preferencesProvider);

  @override
  Future<SessionState> build() async {
    _api.onSessionEnded = () => _finish(ended: true);
    // iOS keeps the keychain after an app is deleted; a new install starts signed out.
    if (!_prefs.containsKey(_installedKey)) {
      await _api.forget();
      await _prefs.setBool(_installedKey, true);
    }
    if (!await _api.hasSession) return const SessionState(null);
    try {
      return SessionState(await _remember(await _api.refresh()));
    } on ApiFailure catch (e) {
      final saved = _prefs.getString(_userKey);
      // Offline at launch: open the app as the last user; requests retry later.
      if (e.code != ApiFailure.sessionEnded && saved != null) {
        return SessionState(AppUser.fromJson(jsonDecode(saved) as Json));
      }
      return const SessionState(null, ended: true);
    }
  }

  Future<AppUser> _remember(Json json) async {
    await _prefs.setString(_userKey, jsonEncode(json));
    return AppUser.fromJson(json);
  }

  Future<void> login(String identifier, String password) async {
    final user = await _remember(await _api.login(identifier.trim(), password));
    state = AsyncData(SessionState(user));
  }

  Future<void> changePassword(String current, String next) async {
    await _remember(await _api.changePassword(current, next));
  }

  Future<void> logout() async {
    await ref.read(draftStoreProvider).clear();
    await _api.logout();
    _finish(ended: false);
  }

  void _finish({required bool ended}) {
    for (final key in [_userKey, ..._savedLists]) {
      _prefs.remove(key);
    }
    ref.invalidate(photoCacheProvider);
    state = AsyncData(SessionState(null, ended: ended));
  }
}

// --- Server data ---------------------------------------------------------------

/// Bumped after every change, so all open screens load the new figures.
final revisionProvider = NotifierProvider<Revision, int>(Revision.new);

class Revision extends Notifier<int> {
  @override
  int build() => 0;
  void bump() => state++;
}

// Everything below is dropped as soon as no screen uses it. Logging out closes
// every screen, so nothing one person loaded can be shown to the next.

/// Reloads after any change.
ApiClient _live(Ref ref) {
  ref.watch(revisionProvider);
  return ref.watch(apiProvider);
}

const _savedLists = ['campaigns', 'vehicle_types'];

/// The lists needed to fill in a vehicle form are saved, so that work can go on
/// without a connection. The server still checks everything when it is sent.
Future<List<Json>> _savedForOffline(Ref ref, String name, Future<List<Json>> Function() load) async {
  final preferences = ref.read(preferencesProvider);
  try {
    final list = await load();
    await preferences.setString(name, jsonEncode(list));
    return list;
  } on ApiFailure catch (e) {
    final saved = preferences.getString(name);
    if (!e.isNetwork || saved == null) rethrow;
    return (jsonDecode(saved) as List).cast<Json>();
  }
}

/// Newest first. For mandal presidents the server returns only open campaigns.
final campaignsProvider = FutureProvider.autoDispose<List<Campaign>>((ref) async {
  final api = _live(ref);
  final list = await _savedForOffline(
    ref,
    _savedLists[0],
    () async => (await api.getPage('/campaigns', {'pageSize': 100})).items,
  );
  return list.map(Campaign.fromJson).toList();
});

final chosenCampaignProvider = NotifierProvider<ChosenCampaign, String?>(ChosenCampaign.new);

class ChosenCampaign extends Notifier<String?> {
  static const _key = 'campaign';
  @override
  String? build() => ref.watch(preferencesProvider).getString(_key);

  void choose(String id) {
    state = id;
    ref.read(preferencesProvider).setString(_key, id);
  }
}

/// The campaign shown at the top: the chosen one, else the first active one.
final currentCampaignProvider = Provider.autoDispose<AsyncValue<Campaign?>>((ref) {
  final chosen = ref.watch(chosenCampaignProvider);
  return ref.watch(campaignsProvider).whenData((all) {
    if (all.isEmpty) return null;
    return all.where((c) => c.id == chosen).firstOrNull ??
        all.where((c) => c.status == CampaignStatus.active).firstOrNull ??
        all.first;
  });
});

final vehicleTypesProvider = FutureProvider.autoDispose<List<VehicleType>>((ref) async {
  final api = _live(ref);
  final list = await _savedForOffline(
    ref,
    _savedLists[1],
    () async => (await api.get('/vehicle-types') as List).cast<Json>(),
  );
  return list.map(VehicleType.fromJson).toList();
});

final homeSummaryProvider = FutureProvider.autoDispose.family<HomeSummary, String>(
  (ref, campaignId) async =>
      HomeSummary.fromJson(await _live(ref).get('/campaigns/$campaignId/my-summary') as Json),
);

final dashboardProvider = FutureProvider.autoDispose.family<Dashboard, String>(
  (ref, campaignId) async =>
      Dashboard.fromJson(await _live(ref).get('/campaigns/$campaignId/dashboard') as Json),
);

final campaignDetailProvider = FutureProvider.autoDispose.family<Campaign, String>(
  (ref, id) async => Campaign.fromJson(await _live(ref).get('/campaigns/$id') as Json),
);

final submissionProvider = FutureProvider.autoDispose.family<Submission, String>(
  (ref, id) async => Submission.fromJson(await _live(ref).get('/submissions/$id') as Json),
);

final mandalsProvider = FutureProvider.autoDispose<List<Mandal>>((ref) async {
  final page = await _live(ref).getPage('/mandals', {'pageSize': 500});
  return page.items.map(Mandal.fromJson).toList();
});

final presidentsProvider = FutureProvider.autoDispose<List<President>>((ref) async {
  final api = _live(ref);
  final all = <Json>[];
  for (var page = 1; ; page++) {
    final result = await api.getPage('/users', {'page': page, 'pageSize': 200});
    all.addAll(result.items);
    if (result.items.isEmpty || all.length >= result.total) break;
  }
  return all.map(President.fromJson).toList();
});

// --- Photographs ---------------------------------------------------------------

typedef PhotoRequest = ({String id, bool thumb});

final photoCacheProvider = Provider((_) => PhotoCache());

/// Downloaded photographs stay in memory; they are never written to the phone.
class PhotoCache {
  static const _limit = 150;
  // Dart maps keep insertion order, which makes the first key the least recently used.
  final _items = <String, Uint8List>{};

  Uint8List? operator [](String id) {
    final item = _items.remove(id);
    if (item != null) _items[id] = item;
    return item;
  }

  void operator []=(String id, Uint8List bytes) {
    _items[id] = bytes;
    if (_items.length > _limit) _items.remove(_items.keys.first);
  }
}

final photoProvider = FutureProvider.autoDispose.family<Uint8List, PhotoRequest>((ref, request) async {
  final cache = ref.watch(photoCacheProvider);
  final cached = request.thumb ? cache[request.id] : null;
  if (cached != null) return cached;
  final bytes = Uint8List.fromList(
    await ref.watch(apiProvider).getBytes('/images/${request.id}', {'size': request.thumb ? 'thumb' : 'full'}),
  );
  if (request.thumb) cache[request.id] = bytes;
  return bytes;
});
