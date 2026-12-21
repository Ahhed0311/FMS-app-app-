import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../models/models.dart';
import 'api_client.dart';
import 'config.dart';
import 'fms_api.dart';
import 'format.dart';
import 'json.dart';

/// Who is signed in, to which portal, and what they may do.
class Session extends ChangeNotifier {
  Session() {
    client = ApiClient(baseUrl: AppConfig.defaultBaseUrl, onUnauthorized: _onUnauthorized);
    api = FmsApi(client);
  }

  static const _tokenKey = 'fms_api_token';
  static const _baseUrlKey = 'fms_base_url';
  static const _userKey = 'fms_user';
  static const _permissionsKey = 'fms_permissions';
  static const _abilitiesKey = 'fms_abilities';
  static const _lastEmailKey = 'fms_last_email';

  static const driverPermission = 'driver_attendances';
  static const vehiclePermission = 'vehicle_attendances';

  final FlutterSecureStorage _secure = const FlutterSecureStorage();

  late final ApiClient client;
  late final FmsApi api;

  AppUser? user;
  Map<String, bool> permissions = {};

  /// View / Add / Edit / Delete per module, as ticked on the portal (role or
  /// this user's own). Empty when the portal is older and does not send them.
  Map<String, Map<String, bool>> abilities = {};
  String? lastEmail;

  /// "Today" on the portal's server, which is what the portal checks dates
  /// against. Falls back to the phone's date until the server has answered.
  DateTime? _serverToday;

  /// Set when the session ended on its own (token expired, user deactivated).
  String? endedMessage;

  String get baseUrl => client.baseUrl;
  bool get isSignedIn => client.token != null && user != null;
  bool get canDrivers => permissions[driverPermission] == true;
  bool get canVehicles => permissions[vehiclePermission] == true;

  /// Can the user do [action] (view, add, edit, delete) in [module]?
  bool canDo(String module, String action) {
    final set = abilities[module];
    if (set == null) return permissions[module] == true;
    return set[action] == true;
  }

  bool get canAddDrivers => canDo(driverPermission, 'add');
  bool get canAddVehicles => canDo(vehiclePermission, 'add');

  /// Station Masters can't edit or delete; past days and changes go to the admin.
  bool get isStationMaster => user?.isStationMaster == true;
  DateTime get today => _serverToday ?? dateOnly(DateTime.now());

  void noteServerDate(String? value) {
    final parsed = parseApiDate(value);
    if (parsed != null) {
      _serverToday = parsed;
    }
  }

  /// Loads a saved sign-in, if any, when the app starts.
  Future<void> restore() async {
    final prefs = await SharedPreferences.getInstance();
    final savedBaseUrl = prefs.getString(_baseUrlKey);
    // The old USB address only works with a cable; use the Wi-Fi one instead.
    client.baseUrl = (savedBaseUrl == null || savedBaseUrl == AppConfig.oldUsbBaseUrl)
        ? AppConfig.defaultBaseUrl
        : savedBaseUrl;
    lastEmail = prefs.getString(_lastEmailKey);

    String? token;
    try {
      token = await _secure.read(key: _tokenKey);
    } catch (_) {
      token = null;
    }
    if (token == null) {
      return;
    }

    client.token = token;

    // Use what was saved, so the app opens even without a connection...
    final savedUser = prefs.getString(_userKey);
    final savedPermissions = prefs.getString(_permissionsKey);
    if (savedUser != null) {
      try {
        user = AppUser.fromJson(asMap(jsonDecode(savedUser)));
        permissions = _readPermissions(jsonDecode(savedPermissions ?? '{}'));
        abilities = _readAbilities(jsonDecode(prefs.getString(_abilitiesKey) ?? '{}'));
      } catch (_) {
        user = null;
      }
    }

    // ...then refresh it from the portal.
    try {
      final me = await api.me();
      await _apply(me, prefs);
    } on ApiException catch (e) {
      if (e.isUnauthorized || user == null) {
        await _clear(prefs);
      }
    }
  }

  Future<void> signIn({required String server, required String email, required String password}) async {
    final normalised = normaliseServer(server);
    client.baseUrl = normalised;
    client.token = null;

    final result = await api.login(email: email, password: password, deviceName: 'FMS Attendance app');

    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(_baseUrlKey, normalised);
    await prefs.setString(_lastEmailKey, email);
    lastEmail = email;

    final token = asStr(result['token']);
    if (token.isEmpty) {
      throw ApiException('The server did not return a sign-in token.');
    }
    client.token = token;
    await _secure.write(key: _tokenKey, value: token);
    endedMessage = null;
    await _apply(result, prefs);
  }

  Future<void> signOut() async {
    try {
      await api.logout();
    } catch (_) {
      // Signing out on the phone matters more than telling the server.
    }
    await _clear(await SharedPreferences.getInstance());
  }

  Future<void> _apply(Map<String, dynamic> data, SharedPreferences prefs) async {
    user = AppUser.fromJson(asMap(data['user']));
    permissions = _readPermissions(data['permissions']);
    abilities = _readAbilities(data['abilities']);
    noteServerDate(asStrOrNull(asMap(data['server'])['date']));
    await prefs.setString(_userKey, jsonEncode(user!.toJson()));
    await prefs.setString(_permissionsKey, jsonEncode(permissions));
    await prefs.setString(_abilitiesKey, jsonEncode(abilities));
    notifyListeners();
  }

  Future<void> _clear(SharedPreferences prefs) async {
    client.token = null;
    user = null;
    permissions = {};
    try {
      await _secure.delete(key: _tokenKey);
    } catch (_) {}
    await prefs.remove(_userKey);
    await prefs.remove(_permissionsKey);
    await prefs.remove(_abilitiesKey);
    abilities = {};
    notifyListeners();
  }

  void _onUnauthorized() {
    if (client.token == null) return;
    endedMessage = 'Your session has ended. Please sign in again.';
    SharedPreferences.getInstance().then(_clear);
  }

  static Map<String, Map<String, bool>> _readAbilities(Object? value) {
    return asMap(value).map((module, set) => MapEntry(module, _readPermissions(set)));
  }

  static Map<String, bool> _readPermissions(Object? value) {
    final map = asMap(value);
    return map.map((key, value) => MapEntry(key, asBool(value)));
  }

  /// "192.168.1.10:8001/" -> "http://192.168.1.10:8001"
  static String normaliseServer(String input) {
    var value = input.trim();
    if (value.isEmpty) return AppConfig.defaultBaseUrl;
    if (!value.startsWith('http://') && !value.startsWith('https://')) {
      value = 'http://$value';
    }
    while (value.endsWith('/')) {
      value = value.substring(0, value.length - 1);
    }
    return value;
  }
}
