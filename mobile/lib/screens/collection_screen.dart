import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../core/formatters.dart';
import '../database/plant_database.dart';
import '../models/saved_plant.dart';
import '../navigation/app_navigator.dart';
import '../navigation/main_shell.dart';
import '../theme/app_colors.dart';
import '../theme/app_theme.dart';
import '../widgets/common.dart';
import '../widgets/plant_tile.dart';

/// Личная коллекция растений. Работает офлайн, данные — в SQLite на телефоне.
class CollectionScreen extends StatefulWidget {
  const CollectionScreen({super.key, required this.active});

  final bool active;

  @override
  State<CollectionScreen> createState() => _CollectionScreenState();
}

class _CollectionScreenState extends State<CollectionScreen> {
  final _db = PlantDatabase.instance;
  final _search = TextEditingController();
  Timer? _debounce;
  List<SavedPlant> _plants = const [];
  int _total = 0;
  SortOrder _sort = SortOrder.newest;
  bool _loading = true;

  @override
  void initState() {
    super.initState();
    _db.addListener(_load);
    _load();
  }

  @override
  void didUpdateWidget(covariant CollectionScreen oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (!widget.active && oldWidget.active) FocusManager.instance.primaryFocus?.unfocus();
  }

  @override
  void dispose() {
    _db.removeListener(_load);
    _debounce?.cancel();
    _search.dispose();
    super.dispose();
  }

  Future<void> _load() async {
    final plants = await _db.all(query: _search.text, sort: _sort);
    final total = await _db.count();
    if (!mounted) return;
    setState(() {
      _plants = plants;
      _total = total;
      _loading = false;
    });
  }

  void _onSearch(String _) {
    _debounce?.cancel();
    _debounce = Timer(const Duration(milliseconds: 220), _load);
    setState(() {});
  }

  void _toggleSort() {
    HapticFeedback.selectionClick();
    setState(() => _sort = _sort == SortOrder.newest ? SortOrder.oldest : SortOrder.newest);
    _load();
  }

  Future<void> _delete(SavedPlant plant) async {
    final ok = await confirmDialog(context,
        title: 'Удалить растение?',
        message: '«${plant.displayName}» будет удалено из коллекции вместе с фотографией.',
        confirmLabel: 'Удалить',
        destructive: true);
    if (!ok) return;
    await _db.delete(plant);
    if (mounted) showToast(context, 'Растение удалено');
  }

  void _showActions(SavedPlant plant) {
    HapticFeedback.mediumImpact();
    showModalBottomSheet<void>(
      context: context,
      backgroundColor: AppColors.milk,
      shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(AppTheme.radiusL))),
      builder: (ctx) => SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(8, 12, 8, 8),
          child: Column(mainAxisSize: MainAxisSize.min, children: [
            Container(width: 40, height: 4, decoration: BoxDecoration(color: AppColors.grey.o(0.4), borderRadius: BorderRadius.circular(4))),
            const SizedBox(height: 12),
            ListTile(
              title: Text(plant.displayName, style: const TextStyle(fontWeight: FontWeight.w700)),
              subtitle: Text(plant.scientificName, style: const TextStyle(fontStyle: FontStyle.italic)),
            ),
            ListTile(
              leading: const Icon(Icons.open_in_full_rounded, color: AppColors.green),
              title: const Text('Открыть карточку'),
              onTap: () {
                Navigator.pop(ctx);
                AppNavigator.openSaved(context, plant);
              },
            ),
            ListTile(
              leading: const Icon(Icons.delete_outline_rounded, color: AppColors.danger),
              title: const Text('Удалить', style: TextStyle(color: AppColors.danger)),
              onTap: () {
                Navigator.pop(ctx);
                _delete(plant);
              },
            ),
          ]),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final top = MediaQuery.paddingOf(context).top;
    final hasQuery = _search.text.trim().isNotEmpty;

    return GestureDetector(
      onTap: () => FocusManager.instance.primaryFocus?.unfocus(),
      child: CustomScrollView(
        physics: const BouncingScrollPhysics(),
        keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
        slivers: [
          SliverPadding(
            padding: EdgeInsets.fromLTRB(20, top + 18, 20, 0),
            sliver: SliverToBoxAdapter(
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text('Моя коллекция',
                    style: Theme.of(context).textTheme.headlineMedium?.copyWith(color: AppColors.darkGreen)),
                const SizedBox(height: 4),
                Text(_total == 0 ? 'Здесь будут твои растения' : plantsCountLabel(_total),
                    style: const TextStyle(color: AppColors.grey)),
                if (_total > 0) ...[
                  const SizedBox(height: 18),
                  Row(children: [
                    Expanded(
                      child: TextField(
                        controller: _search,
                        onChanged: _onSearch,
                        textInputAction: TextInputAction.search,
                        decoration: InputDecoration(
                          hintText: 'Поиск по названию',
                          prefixIcon: const Icon(Icons.search_rounded, color: AppColors.grey),
                          suffixIcon: hasQuery
                              ? IconButton(
                                  tooltip: 'Очистить',
                                  icon: const Icon(Icons.close_rounded, color: AppColors.grey),
                                  onPressed: () {
                                    _search.clear();
                                    _onSearch('');
                                  },
                                )
                              : null,
                        ),
                      ),
                    ),
                    const SizedBox(width: 10),
                    Tooltip(
                      message: _sort == SortOrder.newest ? 'Сначала новые' : 'Сначала старые',
                      child: InkWell(
                        borderRadius: BorderRadius.circular(AppTheme.radiusS),
                        onTap: _toggleSort,
                        child: Container(
                          height: 54,
                          padding: const EdgeInsets.symmetric(horizontal: 14),
                          decoration: BoxDecoration(
                            color: Colors.white.o(0.75),
                            borderRadius: BorderRadius.circular(AppTheme.radiusS),
                            border: Border.all(color: AppColors.softGreen.o(0.6)),
                          ),
                          child: Row(children: [
                            AnimatedRotation(
                              turns: _sort == SortOrder.newest ? 0 : 0.5,
                              duration: const Duration(milliseconds: 250),
                              child: const Icon(Icons.arrow_downward_rounded, color: AppColors.green, size: 20),
                            ),
                            const SizedBox(width: 4),
                            Text(_sort == SortOrder.newest ? 'Новые' : 'Старые',
                                style: const TextStyle(fontWeight: FontWeight.w600, color: AppColors.darkGreen)),
                          ]),
                        ),
                      ),
                    ),
                  ]),
                ],
                const SizedBox(height: 18),
              ]),
            ),
          ),
          if (_loading)
            const SliverFillRemaining(
                hasScrollBody: false, child: Center(child: CircularProgressIndicator(color: AppColors.green)))
          else if (_total == 0)
            SliverFillRemaining(
              hasScrollBody: false,
              child: Padding(
                padding: EdgeInsets.only(bottom: navBarSpace(context)),
                child: Center(
                  child: EmptyState(
                    title: 'Твоя коллекция пока пуста',
                    message: 'Самое время открыть для себя первое растение!',
                    actionLabel: 'Распознать растение',
                    onAction: () => AppNavigator.openCamera(context),
                  ),
                ),
              ),
            )
          else if (_plants.isEmpty)
            SliverFillRemaining(
              hasScrollBody: false,
              child: Padding(
                padding: EdgeInsets.only(bottom: navBarSpace(context)),
                child: const Center(
                  child: EmptyState(
                    icon: Icons.search_off_rounded,
                    title: 'Ничего не найдено',
                    message: 'Попробуйте изменить запрос — поиск работает по русскому и научному названию.',
                  ),
                ),
              ),
            )
          else
            SliverPadding(
              padding: EdgeInsets.fromLTRB(20, 0, 20, navBarSpace(context)),
              sliver: SliverGrid.builder(
                gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
                  crossAxisCount: 2,
                  mainAxisSpacing: 14,
                  crossAxisSpacing: 14,
                  childAspectRatio: 0.72,
                ),
                itemCount: _plants.length,
                itemBuilder: (context, i) {
                  final plant = _plants[i];
                  return TweenAnimationBuilder<double>(
                    key: ValueKey(plant.id),
                    tween: Tween(begin: 0, end: 1),
                    duration: Duration(milliseconds: 260 + (i % 6) * 40),
                    curve: Curves.easeOutCubic,
                    builder: (context, v, child) => Opacity(
                      opacity: v,
                      child: Transform.translate(offset: Offset(0, 16 * (1 - v)), child: child),
                    ),
                    child: PlantTile(
                      plant: plant,
                      onTap: () => AppNavigator.openSaved(context, plant),
                      onLongPress: () => _showActions(plant),
                    ),
                  );
                },
              ),
            ),
        ],
      ),
    );
  }
}
