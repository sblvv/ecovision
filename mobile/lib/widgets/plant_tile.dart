import 'package:flutter/material.dart';

import '../core/formatters.dart';
import '../models/saved_plant.dart';
import '../theme/app_colors.dart';
import '../theme/app_theme.dart';
import 'common.dart';
import 'glass.dart';

/// Карточка растения в сетке коллекции.
class PlantTile extends StatelessWidget {
  const PlantTile({super.key, required this.plant, required this.onTap, this.onLongPress});

  final SavedPlant plant;
  final VoidCallback onTap;
  final VoidCallback? onLongPress;

  @override
  Widget build(BuildContext context) {
    final cacheW = (MediaQuery.sizeOf(context).width / 2 * MediaQuery.devicePixelRatioOf(context)).round();
    return Semantics(
      button: true,
      label: '${plant.displayName}, ${plant.scientificName}',
      child: Pressable(
        onTap: onTap,
        onLongPress: onLongPress,
        child: Glass(
          padding: const EdgeInsets.all(8),
          radius: AppTheme.radiusM,
          opacity: 0.75,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Expanded(
                child: Stack(
                  fit: StackFit.expand,
                  children: [
                    Hero(
                      tag: 'plant-photo-${plant.id}',
                      child: ClipRRect(
                        borderRadius: BorderRadius.circular(AppTheme.radiusS),
                        child: LocalPhoto(path: plant.photoPath, cacheWidth: cacheW),
                      ),
                    ),
                    Positioned(
                      top: 8,
                      right: 8,
                      child: Container(
                        padding: const EdgeInsets.all(5),
                        decoration: BoxDecoration(
                          color: Colors.white.o(0.85),
                          shape: BoxShape.circle,
                        ),
                        child: const Icon(Icons.eco_rounded, size: 14, color: AppColors.green),
                      ),
                    ),
                  ],
                ),
              ),
              Padding(
                padding: const EdgeInsets.fromLTRB(6, 10, 6, 4),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(plant.displayName,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 15, color: AppColors.text)),
                    const SizedBox(height: 2),
                    Text(plant.scientificName,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(fontStyle: FontStyle.italic, fontSize: 12.5, color: AppColors.grey)),
                    const SizedBox(height: 8),
                    Row(
                      children: [
                        Container(
                          width: 18,
                          height: 4,
                          decoration: BoxDecoration(
                              gradient: AppColors.scanGradient, borderRadius: BorderRadius.circular(4)),
                        ),
                        const SizedBox(width: 6),
                        Text(formatDateShort(plant.recognizedAt),
                            style: const TextStyle(fontSize: 11.5, color: AppColors.grey)),
                      ],
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
