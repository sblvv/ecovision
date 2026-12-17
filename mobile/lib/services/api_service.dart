import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:http/http.dart' as http;

import '../core/app_config.dart';
import '../models/connection_settings.dart';
import '../models/plant_result.dart';
import 'connection_service.dart';

enum ApiErrorKind { network, timeout, notConfigured, notRecognized, server, badRequest, quota }

class ApiException implements Exception {
  ApiException(this.kind, this.message, {this.code});

  final ApiErrorKind kind;
  final String message;
  final String? code;

  /// Ошибка связана с доступностью сервера — имеет смысл предложить другой режим.
  bool get isConnectionProblem =>
      kind == ApiErrorKind.network || kind == ApiErrorKind.timeout || kind == ApiErrorKind.notConfigured;

  @override
  String toString() => message;
}

class ApiService {
  ApiService._();
  static final ApiService instance = ApiService._();

  final _client = http.Client();

  Future<IdentifyResult> identify(Uint8List jpegBytes, {String organ = 'auto'}) async {
    final conn = ConnectionService.instance;
    final base = conn.activeBaseUrl;
    if (base.isEmpty) {
      throw ApiException(
        ApiErrorKind.notConfigured,
        conn.mode == BackendMode.cloud
            ? 'Адрес облачного сервера ещё не указан. Добавьте его в настройках или переключитесь на локальный сервер.'
            : 'IP-адрес локального сервера не указан. Добавьте его в настройках.',
      );
    }

    final request = http.MultipartRequest('POST', Uri.parse('$base/api/v1/identify'))
      ..fields['organ'] = organ
      ..fields['project'] = AppConfig.instance.plantnetProject
      ..files.add(http.MultipartFile.fromBytes('image', jpegBytes, filename: 'plant.jpg'));

    final timeout = conn.mode == BackendMode.cloud ? AppConfig.instance.requestTimeout : const Duration(seconds: 60);

    http.Response response;
    try {
      final streamed = await _client.send(request).timeout(timeout);
      response = await http.Response.fromStream(streamed).timeout(timeout);
    } on TimeoutException {
      conn.markOffline();
      throw ApiException(ApiErrorKind.timeout,
          conn.mode == BackendMode.cloud
              ? 'Сервер не ответил вовремя. Возможно, он ещё просыпается после простоя — попробуйте повторить через несколько секунд.'
              : 'Локальный сервер не ответил вовремя. Проверьте, что он запущен на ноутбуке.');
    } on SocketException {
      conn.markOffline();
      throw ApiException(ApiErrorKind.network,
          conn.mode == BackendMode.cloud
              ? 'Не удалось подключиться к облачному серверу. Проверьте интернет.'
              : 'Не удалось подключиться к ноутбуку. Убедитесь, что телефон и ноутбук в одной Wi-Fi сети и сервер запущен.');
    } on http.ClientException {
      conn.markOffline();
      throw ApiException(ApiErrorKind.network, 'Соединение с сервером прервалось. Попробуйте ещё раз.');
    } on HandshakeException {
      conn.markOffline();
      throw ApiException(ApiErrorKind.network, 'Не удалось установить защищённое соединение с сервером.');
    }

    Map<String, dynamic>? body;
    try {
      body = jsonDecode(utf8.decode(response.bodyBytes)) as Map<String, dynamic>;
    } catch (_) {
      body = null;
    }

    if (response.statusCode == 200 && body != null && body['success'] == true) {
      conn.markOnline();
      return IdentifyResult.fromJson(body);
    }

    // Сервер ответил — значит, он доступен, даже если вернул ошибку.
    final error = body?['error'] as Map<String, dynamic>?;
    final code = error?['code'] as String?;
    final message = (error?['message'] as String?) ?? 'Сервер вернул ошибку (${response.statusCode}).';

    // Render может отдавать 502/503 от прокси, пока сервис просыпается.
    if (body == null && (response.statusCode == 502 || response.statusCode == 503)) {
      conn.markOffline();
      throw ApiException(ApiErrorKind.network, 'Сервер временно недоступен или ещё запускается. Повторите попытку.');
    }
    conn.markOnline();
    final kind = switch (response.statusCode) {
      404 => ApiErrorKind.notRecognized,
      429 => ApiErrorKind.quota,
      400 || 413 || 415 || 422 => ApiErrorKind.badRequest,
      _ => ApiErrorKind.server,
    };
    throw ApiException(kind, message, code: code);
  }
}
