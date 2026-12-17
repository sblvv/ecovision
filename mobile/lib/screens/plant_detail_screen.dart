import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:url_launcher/url_launcher.dart';

import '../core/formatters.dart';
import '../database/plant_database.dart';
import '../models/plant_result.dart';
import '../models/saved_plant.dart';
import '../navigation/app_navigator.dart';
import '../theme/app_colors.dart';
import '../theme/app_theme.dart';
import '../widgets/ambient_background.dart';
import '../widgets/common.dart';
import '../widgets/glass.dart';

/// Карточка растения. Используется и для свежего результата, и для растения из коллекции.
class PlantDetailScreen extends StatefulWidget {
  const PlantDetailScreen._({required this.result, required this.imagePath, this.saved});

  factory PlantDetailScreen.fromResult({required IdentifyResult result, required String imagePath}) =>
      PlantDetailScreen._(result: result, imagePath: imagePath);

  factory PlantDetailScreen.fromSaved({required SavedPlant plant}) =>
      PlantDetailScreen._(result: plant.result, imagePath: plant.photoPath, saved: plant);

  final IdentifyResult result;
  final String imagePath;
  final SavedPlant? saved;

  @override
  State<PlantDetailScreen> createState() => _PlantDetailScreenState();
}

class _PlantDetailScreenState extends State<PlantDetailScreen> {
  late PlantMatch _shown = widget.result.bestMatch;
  bool _saving = false;
  bool _savedNow = false;

  bool get _isFromCollection => widget.saved != null;
  bool get _isBest => identical(_shown, widget.result.bestMatch);

  Future<void> _save() async {
    if (_saving || _savedNow) return;
    setState(() => _saving = true);
    try {
      await PlantDatabase.instance.insert(SavedPlant(
        russianName: widget.result.bestMatch.russianName,
        scientificName: widget.result.bestMatch.scientificName,
        photoPath: widget.imagePath,
        recognizedAt: DateTime.now(),
        score: widget.result.bestMatch.score,
        result: widget.result,
      ));
      HapticFeedback.mediumImpact();
      if (!mounted) return;
      setState(() => _savedNow = true);
      await showDialog<void>(context: context, barrierColor: Colors.black26, builder: (_) => const _SavedDialog());
    } catch (_) {
      if (mounted) showToast(context, 'Не удалось сохранить растение.', icon: Icons.error_outline_rounded);
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  Future<void> _delete() async {
    final plant = widget.saved;
    if (plant == null) return;
    final ok = await confirmDialog(context,
        title: 'Удалить растение?',
        message: '«${plant.displayName}» будет удалено из коллекции вместе с фотографией.',
        confirmLabel: 'Удалить',
        destructive: true);
    if (!ok) return;
    await PlantDatabase.instance.delete(plant);
    if (!mounted) return;
    Navigator.pop(context);
    showToast(AppNavigator.navigatorKey.currentContext ?? context, 'Растение удалено из коллекции');
  }

  void _openPhoto() {
    Navigator.of(context).push(PageRouteBuilder(
      opaque: false,
      barrierColor: Colors.black,
      pageBuilder: (_, __, ___) => _PhotoViewer(path: widget.imagePath, heroTag: _heroTag),
      transitionsBuilder: (_, a, __, child) => FadeTransition(opacity: a, child: child),
    ));
  }

  String get _heroTag => widget.saved != null ? 'plant-photo-${widget.saved!.id}' : 'plant-photo-new';

  Future<void> _open(String url) async {
    final uri = Uri.tryParse(url);
    if (uri == null) return;
    final ok = await launchUrl(uri, mode: LaunchMode.externalApplication);
    if (!ok && mounted) showToast(context, 'Не удалось открыть ссылку', icon: Icons.error_outline_rounded);
  }

  @override
  Widget build(BuildContext context) {
    final size = MediaQuery.sizeOf(context);
    final pad = MediaQuery.paddingOf(context);
    final r = widget.result;
    final photoH = (size.height * 0.44).clamp(300.0, 460.0);

    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: AppTheme.overlayStyle.copyWith(statusBarIconBrightness: Brightness.light),
      child: Scaffold(
        backgroundColor: AppColors.milk,
        body: AmbientBackground(
          child: Stack(
            children: [
              CustomScrollView(
                physics: const BouncingScrollPhysics(),
                slivers: [
                  SliverToBoxAdapter(
                    child: GestureDetector(
                      onTap: _openPhoto,
                      child: SizedBox(
                        height: photoH,
                        child: Stack(fit: StackFit.expand, children: [
                          Hero(
                            tag: _heroTag,
                            child: ClipRRect(
                              borderRadius: const BorderRadius.vertical(bottom: Radius.circular(36)),
                              child: LocalPhoto(path: widget.imagePath),
                            ),
                          ),
                          IgnorePointer(
                            child: DecoratedBox(
                              decoration: BoxDecoration(
                                borderRadius: const BorderRadius.vertical(bottom: Radius.circular(36)),
                                gradient: LinearGradient(
                                  begin: Alignment.topCenter,
                                  end: Alignment.bottomCenter,
                                  colors: [Colors.black.o(0.35), Colors.transparent, Colors.transparent, Colors.black.o(0.25)],
                                  stops: const [0, 0.25, 0.7, 1],
                                ),
                              ),
                            ),
                          ),
                          const Positioned(
                            right: 18,
                            bottom: 54,
                            child: _ZoomHint(),
                          ),
                        ]),
                      ),
                    ),
                  ),
                  SliverToBoxAdapter(
                    child: Transform.translate(
                      offset: const Offset(0, -34),
                      child: Padding(
                        padding: const EdgeInsets.symmetric(horizontal: 16),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          children: [
                            _mainCard(context),
                            if (!_isBest) ...[
                              const SizedBox(height: 10),
                              _notBestBanner(),
                            ],
                            for (final w in r.warnings) ...[
                              const SizedBox(height: 12),
                              _WarningCard(text: w),
                            ],
                            if (_isBest && r.description != null) ...[
                              const SizedBox(height: 14),
                              _descriptionCard(r.description!),
                            ],
                            if (_isBest && r.details.isNotEmpty) ...[
                              const SizedBox(height: 22),
                              const SectionTitle('Характеристики'),
                              _detailsGrid(r.details),
                            ],
                            if (!_isBest) ...[
                              const SizedBox(height: 22),
                              const SectionTitle('Характеристики'),
                              _detailsGrid(_altDetails(_shown)),
                            ],
                            if (_shown.images.isNotEmpty) ...[
                              const SizedBox(height: 22),
                              const SectionTitle('Похожие фото из базы Pl@ntNet'),
                              _referenceImages(_shown.images),
                            ],
                            if (r.alternatives.isNotEmpty) ...[
                              const SizedBox(height: 22),
                              const SectionTitle('Другие возможные варианты'),
                              ..._alternatives(r),
                            ],
                            if (r.links.isNotEmpty && _isBest) ...[
                              const SizedBox(height: 22),
                              const SectionTitle('Источники'),
                              Wrap(spacing: 8, runSpacing: 8, children: [
                                for (final l in r.links)
                                  ActionChip(
                                    avatar: const Icon(Icons.open_in_new_rounded, size: 16, color: AppColors.green),
                                    label: Text(l.title),
                                    backgroundColor: Colors.white.o(0.8),
                                    side: BorderSide(color: AppColors.softGreen.o(0.6)),
                                    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
                                    onPressed: () => _open(l.url),
                                  ),
                              ]),
                            ],
                            const SizedBox(height: 22),
                            Text(
                              r.disclaimer.isNotEmpty
                                  ? r.disclaimer
                                  : 'Распознавание выполняется нейросетью и может быть неточным.',
                              style: const TextStyle(color: AppColors.grey, fontSize: 12.5, height: 1.4),
                            ),
                            if (_isFromCollection) ...[
                              const SizedBox(height: 8),
                              Text('Добавлено ${formatDate(widget.saved!.recognizedAt)}',
                                  style: const TextStyle(color: AppColors.grey, fontSize: 12.5)),
                            ],
                            SizedBox(height: pad.bottom + 100),
                          ],
                        ),
                      ),
                    ),
                  ),
                ],
              ),
              Positioned(
                top: pad.top + 10,
                left: 16,
                right: 16,
                child: Row(children: [
                  GlassIconButton(
                      icon: Icons.arrow_back_rounded, tooltip: 'Назад', onTap: () => Navigator.maybePop(context)),
                  const Spacer(),
                  if (_isFromCollection)
                    GlassIconButton(icon: Icons.delete_outline_rounded, tooltip: 'Удалить', onTap: _delete),
                ]),
              ),
              if (!_isFromCollection)
                Positioned(
                  left: 20,
                  right: 20,
                  bottom: pad.bottom + 16,
                  child: _saveButton(),
                ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _saveButton() {
    return AnimatedSwitcher(
      duration: const Duration(milliseconds: 300),
      transitionBuilder: (c, a) => ScaleTransition(scale: a, child: c),
      child: _savedNow
          ? Row(key: const ValueKey('saved'), children: [
              Expanded(
                child: GlassButton(
                  blur: true,
                  label: 'В коллекции',
                  icon: Icons.check_circle_rounded,
                  onTap: () => AppNavigator.goHomeAndTab(context, 1),
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: PrimaryButton(
                  label: 'Ещё растение',
                  icon: Icons.photo_camera_rounded,
                  height: 56,
                  onTap: () {
                    AppNavigator.goHomeAndTab(context, 0);
                    final ctx = AppNavigator.navigatorKey.currentContext;
                    if (ctx != null) AppNavigator.openCamera(ctx);
                  },
                ),
              ),
            ])
          : PrimaryButton(
              key: const ValueKey('save'),
              label: 'Добавить в коллекцию',
              icon: Icons.bookmark_add_rounded,
              loading: _saving,
              onTap: _save,
            ),
    );
  }

  Widget _mainCard(BuildContext context) {
    final m = _shown;
    return Glass(
      blur: false,
      opacity: 0.86,
      radius: AppTheme.radiusL,
      padding: const EdgeInsets.fromLTRB(22, 22, 22, 20),
      child: AnimatedSize(
        duration: const Duration(milliseconds: 250),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(children: [
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
                decoration: BoxDecoration(color: AppColors.mint, borderRadius: BorderRadius.circular(20)),
                child: Row(mainAxisSize: MainAxisSize.min, children: [
                  const Icon(Icons.eco_rounded, size: 14, color: AppColors.green),
                  const SizedBox(width: 5),
                  Text(_isBest ? 'Наиболее вероятно' : 'Альтернативный вариант',
                      style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w700, color: AppColors.darkGreen)),
                ]),
              ),
              const Spacer(),
              if (m.family != null)
                Flexible(
                  child: Text(m.family!,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(color: AppColors.grey, fontSize: 12.5, fontWeight: FontWeight.w600)),
                ),
            ]),
            const SizedBox(height: 14),
            Text(m.russianName ?? m.scientificName,
                style: Theme.of(context).textTheme.headlineMedium?.copyWith(color: AppColors.darkGreen, height: 1.15)),
            const SizedBox(height: 6),
            Text(m.scientificNameFull ?? m.scientificName,
                style: const TextStyle(fontStyle: FontStyle.italic, color: AppColors.grey, fontSize: 15.5)),
            if (m.russianName == null && m.commonNames.isNotEmpty) ...[
              const SizedBox(height: 6),
              Text(m.commonNames.first, style: const TextStyle(color: AppColors.text, fontSize: 14)),
            ],
            const SizedBox(height: 18),
            Row(children: [
              Text(confidenceLabel(m.score),
                  style: const TextStyle(fontWeight: FontWeight.w600, fontSize: 13.5, color: AppColors.text)),
              const Spacer(),
              Text(formatPercent(m.score),
                  style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 15, color: AppColors.darkGreen)),
            ]),
            const SizedBox(height: 8),
            ConfidenceBar(key: ValueKey(m.scientificName), score: m.score),
            if (m.score < 0.3) ...[
              const SizedBox(height: 10),
              const Text(
                'Уверенность невысокая. Сравните с другими вариантами или сфотографируйте лист, цветок или плод крупнее.',
                style: TextStyle(color: AppColors.grey, fontSize: 12.5, height: 1.4),
              ),
            ],
          ],
        ),
      ),
    );
  }

  Widget _notBestBanner() => Pressable(
        onTap: () => setState(() => _shown = widget.result.bestMatch),
        child: Glass(
          tint: AppColors.mint,
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
          child: const Row(children: [
            Icon(Icons.undo_rounded, color: AppColors.green, size: 20),
            SizedBox(width: 10),
            Expanded(
                child: Text('Вернуться к наиболее вероятному варианту',
                    style: TextStyle(color: AppColors.darkGreen, fontWeight: FontWeight.w600))),
          ]),
        ),
      );

  Widget _descriptionCard(PlantDescription d) {
    return Glass(
      opacity: 0.75,
      padding: const EdgeInsets.all(20),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        const Row(children: [
          Icon(Icons.menu_book_rounded, color: AppColors.green, size: 19),
          SizedBox(width: 8),
          Text('Описание', style: TextStyle(fontWeight: FontWeight.w700, color: AppColors.darkGreen)),
        ]),
        const SizedBox(height: 10),
        Text(d.text, style: const TextStyle(height: 1.5, fontSize: 14.5)),
        const SizedBox(height: 10),
        GestureDetector(
          onTap: d.url == null ? null : () => _open(d.url!),
          child: Text('Источник: ${d.source}',
              style: TextStyle(
                  color: d.url == null ? AppColors.grey : AppColors.green,
                  fontSize: 12.5,
                  fontWeight: FontWeight.w600)),
        ),
      ]),
    );
  }

  List<PlantDetail> _altDetails(PlantMatch m) => [
        if (m.family != null) PlantDetail(key: 'family', title: 'Семейство', value: m.family!, source: 'Pl@ntNet'),
        if (m.genus != null) PlantDetail(key: 'genus', title: 'Род', value: m.genus!, source: 'Pl@ntNet'),
        if (m.commonNames.any((n) => n.toLowerCase() != (m.russianName ?? '').toLowerCase()))
          PlantDetail(
              key: 'other_names',
              title: 'Другие названия',
              value: m.commonNames.where((n) => n.toLowerCase() != (m.russianName ?? '').toLowerCase()).take(3).join(', '),
              source: 'Pl@ntNet'),
      ];

  static IconData _detailIcon(String key) => switch (key) {
        'family' => Icons.account_tree_outlined,
        'genus' => Icons.category_outlined,
        'conservation' => Icons.shield_outlined,
        'other_names' => Icons.translate_rounded,
        _ => Icons.info_outline_rounded,
      };

  Widget _detailsGrid(List<PlantDetail> details) {
    if (details.isEmpty) {
      return const Text('Подтверждённых сведений для этого варианта нет.',
          style: TextStyle(color: AppColors.grey, fontSize: 13.5));
    }
    return LayoutBuilder(builder: (context, c) {
      final w = (c.maxWidth - 12) / 2;
      return Wrap(
        spacing: 12,
        runSpacing: 12,
        children: [
          for (final d in details)
            SizedBox(
              width: d.value.length > 28 ? c.maxWidth : w,
              child: Glass(
                opacity: 0.72,
                padding: const EdgeInsets.all(16),
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Container(
                    width: 34,
                    height: 34,
                    decoration: BoxDecoration(color: AppColors.mint, borderRadius: BorderRadius.circular(11)),
                    child: Icon(_detailIcon(d.key), color: AppColors.green, size: 18),
                  ),
                  const SizedBox(height: 10),
                  Text(d.title, style: const TextStyle(color: AppColors.grey, fontSize: 12.5)),
                  const SizedBox(height: 3),
                  Text(d.value, style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 15, height: 1.3)),
                  const SizedBox(height: 6),
                  Text(d.source, style: TextStyle(color: AppColors.grey.o(0.8), fontSize: 10.5)),
                ]),
              ),
            ),
        ],
      );
    });
  }

  Widget _referenceImages(List<ReferenceImage> images) {
    final cacheW = (140 * MediaQuery.devicePixelRatioOf(context)).round();
    return SizedBox(
      height: 120,
      child: ListView.separated(
        scrollDirection: Axis.horizontal,
        physics: const BouncingScrollPhysics(),
        itemCount: images.length,
        separatorBuilder: (_, __) => const SizedBox(width: 10),
        itemBuilder: (context, i) => ClipRRect(
          borderRadius: BorderRadius.circular(AppTheme.radiusS),
          child: SizedBox(
            width: 120,
            child: Stack(fit: StackFit.expand, children: [
              NetPhoto(url: images[i].thumbnailUrl ?? images[i].url, cacheWidth: cacheW),
              if (images[i].author != null)
                Positioned(
                  left: 0,
                  right: 0,
                  bottom: 0,
                  child: Container(
                    padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 3),
                    color: Colors.black.o(0.35),
                    child: Text('© ${images[i].author}',
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(color: Colors.white, fontSize: 9.5)),
                  ),
                ),
            ]),
          ),
        ),
      ),
    );
  }

  List<Widget> _alternatives(IdentifyResult r) {
    final all = [r.bestMatch, ...r.alternatives];
    return [
      for (final m in all)
        if (!identical(m, _shown))
          Padding(
            padding: const EdgeInsets.only(bottom: 10),
            child: Pressable(
              scale: 0.98,
              onTap: () {
                HapticFeedback.selectionClick();
                setState(() => _shown = m);
              },
              child: Glass(
                opacity: 0.72,
                padding: const EdgeInsets.all(10),
                child: Row(children: [
                  ClipRRect(
                    borderRadius: BorderRadius.circular(12),
                    child: SizedBox(
                      width: 56,
                      height: 56,
                      child: m.images.isNotEmpty
                          ? NetPhoto(url: m.images.first.thumbnailUrl ?? m.images.first.url, cacheWidth: 170)
                          : const PhotoPlaceholder(),
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                      Text(m.russianName ?? m.scientificName,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 14.5)),
                      Text(m.scientificName,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(fontStyle: FontStyle.italic, color: AppColors.grey, fontSize: 12.5)),
                      const SizedBox(height: 6),
                      ConfidenceBar(score: m.score, compact: true),
                    ]),
                  ),
                  const SizedBox(width: 12),
                  Text(formatPercent(m.score),
                      style: const TextStyle(fontWeight: FontWeight.w800, color: AppColors.darkGreen)),
                  const SizedBox(width: 4),
                ]),
              ),
            ),
          ),
    ];
  }
}

class _ZoomHint extends StatelessWidget {
  const _ZoomHint();

  @override
  Widget build(BuildContext context) => Container(
        padding: const EdgeInsets.all(8),
        decoration: BoxDecoration(color: Colors.black.o(0.3), shape: BoxShape.circle),
        child: const Icon(Icons.zoom_out_map_rounded, color: Colors.white, size: 18),
      );
}

class _WarningCard extends StatelessWidget {
  const _WarningCard({required this.text});

  final String text;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: const Color(0xFFFFF4E5),
        borderRadius: BorderRadius.circular(AppTheme.radiusM),
        border: Border.all(color: AppColors.warning.o(0.4)),
      ),
      child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
        const Icon(Icons.warning_amber_rounded, color: AppColors.warning),
        const SizedBox(width: 12),
        Expanded(child: Text(text, style: const TextStyle(height: 1.4, color: Color(0xFF6B4A12)))),
      ]),
    );
  }
}

class _SavedDialog extends StatefulWidget {
  const _SavedDialog();

  @override
  State<_SavedDialog> createState() => _SavedDialogState();
}

class _SavedDialogState extends State<_SavedDialog> with SingleTickerProviderStateMixin {
  late final AnimationController _c =
      AnimationController(vsync: this, duration: const Duration(milliseconds: 700))..forward();

  @override
  void initState() {
    super.initState();
    Future.delayed(const Duration(milliseconds: 1500), () {
      if (mounted) Navigator.of(context).maybePop();
    });
  }

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Center(
      child: ScaleTransition(
        scale: CurvedAnimation(parent: _c, curve: Curves.elasticOut),
        child: Material(
          color: Colors.transparent,
          child: Glass(
            blur: true,
            opacity: 0.85,
            radius: 32,
            padding: const EdgeInsets.fromLTRB(36, 32, 36, 28),
            child: Column(mainAxisSize: MainAxisSize.min, children: [
              Container(
                width: 78,
                height: 78,
                decoration: const BoxDecoration(shape: BoxShape.circle, gradient: AppColors.scanGradient),
                child: const Icon(Icons.check_rounded, color: Colors.white, size: 44),
              ),
              const SizedBox(height: 16),
              const Text('Сохранено!',
                  style: TextStyle(fontSize: 20, fontWeight: FontWeight.w800, color: AppColors.darkGreen)),
              const SizedBox(height: 4),
              const Text('Растение добавлено в коллекцию', style: TextStyle(color: AppColors.grey)),
            ]),
          ),
        ),
      ),
    );
  }
}

class _PhotoViewer extends StatelessWidget {
  const _PhotoViewer({required this.path, required this.heroTag});

  final String path;
  final String heroTag;

  @override
  Widget build(BuildContext context) {
    final pad = MediaQuery.paddingOf(context);
    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: SystemUiOverlayStyle.light,
      child: Scaffold(
        backgroundColor: Colors.black,
        body: Stack(children: [
          Positioned.fill(
            child: InteractiveViewer(
              minScale: 1,
              maxScale: 5,
              child: Center(child: Hero(tag: heroTag, child: LocalPhoto(path: path, fit: BoxFit.contain))),
            ),
          ),
          Positioned(
            top: pad.top + 12,
            left: 16,
            child: GlassIconButton(
                icon: Icons.close_rounded, dark: true, tooltip: 'Закрыть', onTap: () => Navigator.pop(context)),
          ),
        ]),
      ),
    );
  }
}
