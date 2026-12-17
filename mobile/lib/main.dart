import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import 'app/ecovision_app.dart';
import 'core/app_config.dart';
import 'database/plant_database.dart';
import 'services/connection_service.dart';
import 'theme/app_theme.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await SystemChrome.setPreferredOrientations([DeviceOrientation.portraitUp]);
  await SystemChrome.setEnabledSystemUIMode(SystemUiMode.edgeToEdge);
  SystemChrome.setSystemUIOverlayStyle(AppTheme.overlayStyle);

  await AppConfig.load();
  await Future.wait([
    ConnectionService.instance.init(),
    PlantDatabase.instance.init(),
  ]);

  runApp(const EcoVisionApp());
}
