import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../core/formatters.dart';
import '../core/nature_facts.dart';
import '../database/plant_database.dart';
import '../models/saved_plant.dart';
import '../navigation/app_navigator.dart';
import '../navigation/main_shell.dart';
import '../theme/app_colors.dart';
import '../theme/app_theme.dart';
import '../widgets/common.dart';
import '../widgets/connection_indicator.dart';
import '../widgets/glass.dart';

class HomeScreen extends StatefulWidget {
  const HomeScreen({super.key, required this.active});

  final bool active;

  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen> {
  final _db = PlantDatabase.instance;
  List<SavedPlant> _recent = const [];
  int _count = 0;
  late int _factIndex = math.Random().nextInt(natureFacts.length);

  @override
  void initState() {
    super.initState();
    _db.addListener(_load);
    _load();
  }

  @override
  void dispose() {
    _db.removeListener(_load);
    super.dispose();
  }

  Future<void> _load() async {
    final recent = await _db.all(limit: 6);
    final count = await _db.count();
    if (!mounted) return;
    setState(() {
      _recent = recent;
      _count = count;
    });
  }

  @override
  Widget build(BuildContext context) {
    final top = MediaQuery.paddingOf(context).top;
    return CustomScrollView(
      physics: const BouncingScrollPhysics(),
      slivers: [
        SliverPadding(
          padding: EdgeInsets.fromLTRB(20, top + 14, 20, 0),
          sliver: SliverList.list(children: [
            _header(context),
            const SizedBox(height: 26),
            _ScanCard(onTap: () => AppNavigator.openCamera(context)),
            const SizedBox(height: 14),
            Row(children: [
              Expanded(
                child: GlassButton(
                  label: 'Открыть камеру',
                  icon: Icons.photo_camera_outlined,
                  onTap: () => AppNavigator.openCamera(context),
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: GlassButton(
                  label: 'Из галереи',
                  icon: Icons.photo_library_outlined,
                  onTap: () => AppNavigator.pickFromGallery(context),
                ),
              ),
            ]),
            const SizedBox(height: 28),
            _statsRow(context),
            if (_recent.isNotEmpty) ...[
              const SizedBox(height: 28),
              SectionTitle('Недавно распознанные',
                  trailing: TextButton(
                    onPressed: () => AppNavigator.switchTab?.call(1),
                    child: const Text('Все', style: TextStyle(fontWeight: FontWeight.w700, color: AppColors.green)),
                  )),
            ],
          ]),
        ),
        if (_recent.isNotEmpty)
          SliverToBoxAdapter(
            child: SizedBox(
              height: 172,
              child: ListView.separated(
                padding: const EdgeInsets.symmetric(horizontal: 20),
                scrollDirection: Axis.horizontal,
                physics: const BouncingScrollPhysics(),
                itemCount: _recent.length,
                separatorBuilder: (_, __) => const SizedBox(width: 12),
                itemBuilder: (context, i) => _RecentCard(plant: _recent[i]),
              ),
            ),
          ),
        SliverPadding(
          padding: EdgeInsets.fromLTRB(20, 28, 20, navBarSpace(context)),
          sliver: SliverList.list(children: [_factCard(context)]),
        ),
      ],
    );
  }

  Widget _header(BuildContext context) {
    return Row(
      children: [
        const EcoLogo(),
        const SizedBox(width: 12),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text('EcoVision',
                  style: Theme.of(context).textTheme.titleLarge?.copyWith(color: AppColors.darkGreen, fontSize: 22)),
              const Text('Открой природу вокруг себя', style: TextStyle(color: AppColors.grey, fontSize: 13.5)),
            ],
          ),
        ),
        ConnectionChip(onTap: () => AppNavigator.switchTab?.call(2)),
      ],
    );
  }

  Widget _statsRow(BuildContext context) {
    return Pressable(
      onTap: () => AppNavigator.switchTab?.call(1),
      child: Glass(
        padding: const EdgeInsets.all(18),
        child: Row(
          children: [
            Container(
              width: 48,
              height: 48,
              decoration: BoxDecoration(color: AppColors.mint, borderRadius: BorderRadius.circular(16)),
              child: const Icon(Icons.local_florist_rounded, color: AppColors.green),
            ),
            const SizedBox(width: 14),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Text('Моя коллекция', style: TextStyle(color: AppColors.grey, fontSize: 13)),
                  const SizedBox(height: 2),
                  Text(_count == 0 ? 'Пока пусто' : plantsCountLabel(_count),
                      style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 17, color: AppColors.text)),
                ],
              ),
            ),
            const Icon(Icons.arrow_forward_ios_rounded, size: 16, color: AppColors.grey),
          ],
        ),
      ),
    );
  }

  Widget _factCard(BuildContext context) {
    return Glass(
      tint: AppColors.mint,
      opacity: 0.7,
      padding: const EdgeInsets.all(18),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(children: [
            const Icon(Icons.lightbulb_outline_rounded, color: AppColors.green, size: 20),
            const SizedBox(width: 8),
            const Expanded(
              child: Text('Интересный факт о природе',
                  style: TextStyle(fontWeight: FontWeight.w700, color: AppColors.darkGreen)),
            ),
            IconButton(
              visualDensity: VisualDensity.compact,
              tooltip: 'Другой факт',
              onPressed: () {
                HapticFeedback.selectionClick();
                setState(() => _factIndex = (_factIndex + 1) % natureFacts.length);
              },
              icon: const Icon(Icons.refresh_rounded, color: AppColors.green, size: 20),
            ),
          ]),
          const SizedBox(height: 4),
          AnimatedSwitcher(
            duration: const Duration(milliseconds: 300),
            child: Text(natureFacts[_factIndex],
                key: ValueKey(_factIndex), style: const TextStyle(height: 1.45, color: AppColors.text)),
          ),
        ],
      ),
    );
  }
}

class _ScanCard extends StatefulWidget {
  const _ScanCard({required this.onTap});

  final VoidCallback onTap;

  @override
  State<_ScanCard> createState() => _ScanCardState();
}

class _ScanCardState extends State<_ScanCard> with SingleTickerProviderStateMixin {
  late final AnimationController _glow =
      AnimationController(vsync: this, duration: const Duration(seconds: 3))..repeat(reverse: true);

  @override
  void dispose() {
    _glow.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final h = (MediaQuery.sizeOf(context).height * 0.36).clamp(260.0, 340.0);
    return Semantics(
      button: true,
      label: 'Распознать растение',
      child: Pressable(
        scale: 0.975,
        onTap: () {
          HapticFeedback.lightImpact();
          widget.onTap();
        },
        child: Container(
          height: h,
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(AppTheme.radiusL + 4),
            gradient: AppColors.scanGradient,
            boxShadow: [BoxShadow(color: AppColors.green.o(0.35), blurRadius: 36, offset: const Offset(0, 18))],
          ),
          child: ClipRRect(
            borderRadius: BorderRadius.circular(AppTheme.radiusL + 4),
            child: Stack(
              children: [
                Positioned(right: -50, top: -40, child: _blob(190, 0.16)),
                Positioned(left: -40, bottom: -60, child: _blob(170, 0.10)),
                const Positioned(
                  right: 18,
                  bottom: 14,
                  child: Opacity(opacity: 0.12, child: Icon(Icons.eco_rounded, size: 130, color: Colors.white)),
                ),
                Padding(
                  padding: const EdgeInsets.all(24),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Container(
                        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
                        decoration: BoxDecoration(
                          color: Colors.white.o(0.18),
                          borderRadius: BorderRadius.circular(20),
                          border: Border.all(color: Colors.white.o(0.35)),
                        ),
                        child: const Row(mainAxisSize: MainAxisSize.min, children: [
                          Icon(Icons.auto_awesome_rounded, size: 14, color: Colors.white),
                          SizedBox(width: 6),
                          Text('ИИ-распознавание',
                              style: TextStyle(color: Colors.white, fontSize: 12.5, fontWeight: FontWeight.w600)),
                        ]),
                      ),
                      const Spacer(),
                      Center(
                        child: AnimatedBuilder(
                          animation: _glow,
                          builder: (context, child) => Container(
                            width: 104,
                            height: 104,
                            decoration: BoxDecoration(
                              shape: BoxShape.circle,
                              color: Colors.white.o(0.22),
                              border: Border.all(color: Colors.white.o(0.55), width: 1.4),
                              boxShadow: [
                                BoxShadow(
                                    color: Colors.white.o(0.12 + 0.18 * _glow.value),
                                    blurRadius: 20 + 18 * _glow.value,
                                    spreadRadius: 2 + 6 * _glow.value),
                              ],
                            ),
                            child: child,
                          ),
                          child: const Icon(Icons.photo_camera_rounded, color: Colors.white, size: 46),
                        ),
                      ),
                      const Spacer(),
                      const Text('Распознать растение',
                          style: TextStyle(
                              color: Colors.white, fontSize: 24, fontWeight: FontWeight.w800, letterSpacing: -0.4)),
                      const SizedBox(height: 6),
                      Text('Сфотографируй растение и узнай о нём больше',
                          style: TextStyle(color: Colors.white.o(0.88), fontSize: 14.5)),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _blob(double size, double o) => Container(
        width: size,
        height: size,
        decoration: BoxDecoration(
          shape: BoxShape.circle,
          gradient: RadialGradient(colors: [Colors.white.o(o), Colors.white.o(0)]),
        ),
      );
}

class _RecentCard extends StatelessWidget {
  const _RecentCard({required this.plant});

  final SavedPlant plant;

  @override
  Widget build(BuildContext context) {
    final cacheW = (130 * MediaQuery.devicePixelRatioOf(context)).round();
    return Pressable(
      onTap: () => AppNavigator.openSaved(context, plant),
      child: SizedBox(
        width: 130,
        child: Glass(
          padding: const EdgeInsets.all(6),
          opacity: 0.75,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Expanded(
                child: ClipRRect(
                  borderRadius: BorderRadius.circular(AppTheme.radiusS),
                  child: SizedBox.expand(child: LocalPhoto(path: plant.photoPath, cacheWidth: cacheW)),
                ),
              ),
              Padding(
                padding: const EdgeInsets.fromLTRB(4, 8, 4, 4),
                child: Text(plant.displayName,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 13.5)),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
