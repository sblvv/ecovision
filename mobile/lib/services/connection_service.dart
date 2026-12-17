import 'dart:async';
import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:http/http.dart' as http;
import 'package:shared_preferences/shared_preferences.dart';

import '../core/app_config.dart';
import '../models/connection_settings.dart';

/// Хранит настройки подключения и состояние сервера.
///
/// Режим никогда не меняется автоматически: переключение происходит только
/// по действию пользователя, чтобы он всегда понимал, какой сервер используется.
class ConnectionService extends ChangeNotifier {
  ConnectionService._();
  static final ConnectionService instance = ConnectionService._();

  static const _kMode = 'backend_mode';
  static const _kCloud = 'cloud_url';
  static const _kLocal = 'local_address';

  late SharedPreferences _prefs;

  BackendMode mode = BackendMode.cloud;
  String cloudUrl = '';
  String localAddress = '';
  ConnectionStatus status = ConnectionStatus.unknown;
  DateTime? lastChecked;
  String? lastServerVersion;
  bool? plantnetConfigured;

  Future<void> init() async {
    _prefs = await SharedPreferences.getInstance();
    mode = _prefs.getString(_kMode) == 'local' ? BackendMode.local : BackendMode.cloud;
    cloudUrl = _prefs.getString(_kCloud) ?? AppConfig.instance.cloudBackendUrl;
    localAddress = _prefs.getString(_kLocal) ?? '';
  }

  String get activeBaseUrl => baseUrlFor(mode, cloud: cloudUrl, local: localAddress);

  bool get isConfigured => activeBaseUrl.isNotEmpty;

  /// Приводит введённый адрес к виду http(s)://host[:port] без завершающего слеша.
  static String normalizeCloud(String raw) {
    var v = raw.trim();
    if (v.isEmpty) return '';
    if (!v.startsWith('http://') && !v.startsWith('https://')) v = 'https://$v';
    while (v.endsWith('/')) {
      v = v.substring(0, v.length - 1);
    }
    return v;
  }

  static String normalizeLocal(String raw) {
    var v = raw.trim();
    if (v.isEmpty) return '';
    if (!v.startsWith('http://') && !v.startsWith('https://')) v = 'http://$v';
    while (v.endsWith('/')) {
      v = v.substring(0, v.length - 1);
    }
    final uri = Uri.tryParse(v);
    if (uri != null && uri.host.isNotEmpty && !uri.hasPort) {
      v = '$v:${AppConfig.instance.defaultLocalPort}';
    }
    return v;
  }

  static String? validateLocal(String raw) {
    if (raw.trim().isEmpty) return 'Укажите IP-адрес ноутбука, например 192.168.1.105';
    final uri = Uri.tryParse(normalizeLocal(raw));
    if (uri == null || uri.host.isEmpty) return 'Некорректный адрес';
    return null;
  }

  static String? validateCloud(String raw) {
    if (raw.trim().isEmpty) return null;
    final uri = Uri.tryParse(normalizeCloud(raw));
    if (uri == null || uri.host.isEmpty || !uri.host.contains('.')) return 'Некорректный адрес сервера';
    return null;
  }

  static String baseUrlFor(BackendMode m, {required String cloud, required String local}) =>
      m == BackendMode.cloud ? normalizeCloud(cloud) : normalizeLocal(local);

  Future<void> save({required BackendMode mode, required String cloudUrl, required String localAddress}) async {
    final modeChanged = mode != this.mode;
    final urlChanged = baseUrlFor(mode, cloud: cloudUrl, local: localAddress) != activeBaseUrl;
    this.mode = mode;
    this.cloudUrl = normalizeCloud(cloudUrl);
    this.localAddress = localAddress.trim();
    await _prefs.setString(_kMode, mode == BackendMode.local ? 'local' : 'cloud');
    await _prefs.setString(_kCloud, this.cloudUrl);
    await _prefs.setString(_kLocal, this.localAddress);
    if (modeChanged || urlChanged) {
      status = ConnectionStatus.unknown;
      lastChecked = null;
    }
    notifyListeners();
  }

  Future<void> switchMode(BackendMode newMode) =>
      save(mode: newMode, cloudUrl: cloudUrl, localAddress: localAddress);

  /// Проверяет /health. Для облака учитывает «засыпание» Render:
  /// пока сервер просыпается, показывается статус «Сервер просыпается…».
  Future<ConnectionStatus> check({BackendMode? forMode, String? cloud, String? local, bool updateState = true}) async {
    final m = forMode ?? mode;
    final base = baseUrlFor(m, cloud: cloud ?? cloudUrl, local: local ?? localAddress);
    if (base.isEmpty) {
      if (updateState) _set(ConnectionStatus.notConfigured);
      return ConnectionStatus.notConfigured;
    }
    if (updateState) _set(ConnectionStatus.checking);

    Timer? wakeTimer;
    if (m == BackendMode.cloud && updateState) {
      wakeTimer = Timer(const Duration(seconds: 4), () {
        if (status == ConnectionStatus.checking) _set(ConnectionStatus.waking);
      });
    }
    final timeout = m == BackendMode.cloud ? const Duration(seconds: 75) : const Duration(seconds: 6);
    ConnectionStatus result;
    try {
      final response = await http.get(Uri.parse('$base/health')).timeout(timeout);
      if (response.statusCode == 200) {
        final body = jsonDecode(utf8.decode(response.bodyBytes)) as Map<String, dynamic>;
        if (updateState) {
          lastServerVersion = body['version'] as String?;
          plantnetConfigured = body['plantnet_configured'] as bool?;
        }
        result = ConnectionStatus.online;
      } else {
        result = ConnectionStatus.offline;
      }
    } catch (_) {
      result = ConnectionStatus.offline;
    } finally {
      wakeTimer?.cancel();
    }
    if (updateState) {
      lastChecked = DateTime.now();
      _set(result);
    }
    return result;
  }

  void markOnline() {
    lastChecked = DateTime.now();
    _set(ConnectionStatus.online);
  }

  void markOffline() {
    lastChecked = DateTime.now();
    _set(ConnectionStatus.offline);
  }

  void _set(ConnectionStatus s) {
    status = s;
    notifyListeners();
  }
}
