import 'dart:convert';

import 'package:flutter/services.dart';

/// Конфигурация, встроенная в APK (assets/config/app_config.json).
///
/// Адрес облачного сервера также можно передать при сборке:
///   flutter build apk --dart-define=CLOUD_BACKEND_URL=https://...
/// и изменить в любой момент в настройках приложения — без пересборки.
class AppConfig {
  AppConfig({
    required this.cloudBackendUrl,
    required this.defaultLocalPort,
    required this.plantnetProject,
    required this.requestTimeout,
    required this.privacyPolicyUrl,
  });

  final String cloudBackendUrl;
  final int defaultLocalPort;
  final String plantnetProject;
  final Duration requestTimeout;
  final String privacyPolicyUrl;

  static const appVersion = '1.0.0';
  static const _defineCloudUrl = String.fromEnvironment('CLOUD_BACKEND_URL');

  static late AppConfig instance;

  static Future<void> load() async {
    Map<String, dynamic> json = {};
    try {
      json = jsonDecode(await rootBundle.loadString('assets/config/app_config.json')) as Map<String, dynamic>;
    } catch (_) {}
    final fromFile = (json['cloud_backend_url'] as String? ?? '').trim();
    instance = AppConfig(
      cloudBackendUrl: _defineCloudUrl.isNotEmpty ? _defineCloudUrl : fromFile,
      defaultLocalPort: (json['default_local_port'] as num?)?.toInt() ?? 8000,
      plantnetProject: (json['plantnet_project'] as String?) ?? 'all',
      requestTimeout: Duration(seconds: (json['request_timeout_seconds'] as num?)?.toInt() ?? 90),
      privacyPolicyUrl: (json['privacy_policy_url'] as String? ?? '').trim(),
    );
  }
}
