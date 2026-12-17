import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';

import '../navigation/app_navigator.dart';
import '../navigation/main_shell.dart';
import '../theme/app_theme.dart';

class EcoVisionApp extends StatelessWidget {
  const EcoVisionApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'EcoVision',
      debugShowCheckedModeBanner: false,
      theme: AppTheme.light(),
      navigatorKey: AppNavigator.navigatorKey,
      locale: const Locale('ru'),
      supportedLocales: const [Locale('ru'), Locale('en')],
      localizationsDelegates: const [
        GlobalMaterialLocalizations.delegate,
        GlobalWidgetsLocalizations.delegate,
        GlobalCupertinoLocalizations.delegate,
      ],
      builder: (context, child) {
        // Ограничиваем экстремальное масштабирование шрифта, чтобы вёрстка не ломалась.
        final mq = MediaQuery.of(context);
        return MediaQuery(
          data: mq.copyWith(textScaler: mq.textScaler.clamp(minScaleFactor: 0.85, maxScaleFactor: 1.3)),
          child: child!,
        );
      },
      home: const MainShell(),
    );
  }
}
