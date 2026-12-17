enum BackendMode { cloud, local }

extension BackendModeLabel on BackendMode {
  String get title => this == BackendMode.cloud ? 'Облачный сервер' : 'Локальный сервер';
  String get subtitle => this == BackendMode.cloud ? 'Основной режим' : 'Резервный режим';
}

enum ConnectionStatus { unknown, checking, online, waking, offline, notConfigured }

extension ConnectionStatusLabel on ConnectionStatus {
  String get label => switch (this) {
        ConnectionStatus.unknown => 'Не проверено',
        ConnectionStatus.checking => 'Проверяем…',
        ConnectionStatus.online => 'Подключено',
        ConnectionStatus.waking => 'Сервер просыпается…',
        ConnectionStatus.offline => 'Нет соединения',
        ConnectionStatus.notConfigured => 'Адрес не указан',
      };
}
