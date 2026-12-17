import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../screens/collection_screen.dart';
import '../screens/home_screen.dart';
import '../screens/settings_screen.dart';
import '../services/connection_service.dart';
import '../theme/app_colors.dart';
import '../widgets/ambient_background.dart';
import '../widgets/glass.dart';
import 'app_navigator.dart';

/// Основной каркас: три раздела и плавающая стеклянная навигация.
class MainShell extends StatefulWidget {
  const MainShell({super.key});

  @override
  State<MainShell> createState() => _MainShellState();
}

class _MainShellState extends State<MainShell> {
  int _index = 0;

  static const _items = [
    (Icons.home_rounded, Icons.home_outlined, 'Главная'),
    (Icons.local_florist_rounded, Icons.local_florist_outlined, 'Коллекция'),
    (Icons.tune_rounded, Icons.tune_rounded, 'Настройки'),
  ];

  @override
  void initState() {
    super.initState();
    AppNavigator.switchTab = _select;
    // Тихая проверка сервера при запуске — режим при этом не меняется.
    WidgetsBinding.instance.addPostFrameCallback((_) => ConnectionService.instance.check());
  }

  @override
  void dispose() {
    if (AppNavigator.switchTab == _select) AppNavigator.switchTab = null;
    super.dispose();
  }

  void _select(int i) {
    if (i == _index) return;
    HapticFeedback.selectionClick();
    setState(() => _index = i);
  }

  @override
  Widget build(BuildContext context) {
    return PopScope(
      canPop: _index == 0,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop) _select(0); // «Назад» из других разделов ведёт на главную
      },
      child: AnnotatedRegion<SystemUiOverlayStyle>(
        value: const SystemUiOverlayStyle(
          statusBarColor: Colors.transparent,
          statusBarIconBrightness: Brightness.dark,
          systemNavigationBarColor: Colors.transparent,
          systemNavigationBarIconBrightness: Brightness.dark,
        ),
        child: Scaffold(
          extendBody: true,
          backgroundColor: AppColors.milk,
          body: AmbientBackground(
            child: IndexedStack(
              index: _index,
              children: [
                HomeScreen(active: _index == 0),
                CollectionScreen(active: _index == 1),
                const SettingsScreen(),
              ],
            ),
          ),
          bottomNavigationBar: _FloatingNav(index: _index, onSelect: _select, items: _items),
        ),
      ),
    );
  }
}

class _FloatingNav extends StatelessWidget {
  const _FloatingNav({required this.index, required this.onSelect, required this.items});

  final int index;
  final ValueChanged<int> onSelect;
  final List<(IconData, IconData, String)> items;

  @override
  Widget build(BuildContext context) {
    final bottom = MediaQuery.paddingOf(context).bottom;
    return Padding(
      padding: EdgeInsets.fromLTRB(20, 0, 20, bottom + 14),
      child: Glass(
        blur: true,
        sigma: 22,
        radius: 30,
        opacity: 0.7,
        padding: const EdgeInsets.all(6),
        child: SizedBox(
          height: 60,
          child: LayoutBuilder(builder: (context, c) {
            final w = c.maxWidth / items.length;
            return Stack(
              children: [
                AnimatedPositioned(
                  duration: const Duration(milliseconds: 380),
                  curve: Curves.easeOutBack,
                  left: w * index,
                  top: 0,
                  bottom: 0,
                  width: w,
                  child: Container(
                    decoration: BoxDecoration(
                      gradient: LinearGradient(colors: [AppColors.mint, AppColors.softGreen.o(0.6)]),
                      borderRadius: BorderRadius.circular(24),
                      border: Border.all(color: Colors.white.o(0.9)),
                    ),
                  ),
                ),
                Row(
                  children: [
                    for (var i = 0; i < items.length; i++)
                      Expanded(
                        child: Semantics(
                          selected: i == index,
                          button: true,
                          label: items[i].$3,
                          child: GestureDetector(
                            behavior: HitTestBehavior.opaque,
                            onTap: () => onSelect(i),
                            child: Column(
                              mainAxisAlignment: MainAxisAlignment.center,
                              children: [
                                AnimatedScale(
                                  scale: i == index ? 1.1 : 1,
                                  duration: const Duration(milliseconds: 250),
                                  child: Icon(i == index ? items[i].$1 : items[i].$2,
                                      color: i == index ? AppColors.darkGreen : AppColors.grey, size: 24),
                                ),
                                const SizedBox(height: 3),
                                AnimatedDefaultTextStyle(
                                  duration: const Duration(milliseconds: 250),
                                  style: TextStyle(
                                    fontSize: 11.5,
                                    fontWeight: i == index ? FontWeight.w700 : FontWeight.w500,
                                    color: i == index ? AppColors.darkGreen : AppColors.grey,
                                  ),
                                  child: Text(items[i].$3),
                                ),
                              ],
                            ),
                          ),
                        ),
                      ),
                  ],
                ),
              ],
            );
          }),
        ),
      ),
    );
  }
}

/// Высота, которую нужно оставить внизу прокручиваемых экранов под навигацию.
double navBarSpace(BuildContext context) => MediaQuery.paddingOf(context).bottom + 100;
