import 'package:material_ui/material_ui.dart';

import '../../../core/designsystem/asfaloth_theme.dart';
import '../../../core/posts/post_models.dart';
import '../../../core/posts/post_photo_image.dart';
import '../model/meal_group.dart';
import '../model/meal_nutrition.dart';

Future<void> showMealDetailSheet(
  BuildContext context, {
  required Post post,
  required String? token,
}) {
  return showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    backgroundColor: AsfalothColors.surface,
    shape: const RoundedRectangleBorder(
      borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
    ),
    builder: (_) => MealDetailSheet(post: post, token: token),
  );
}

String _formatMealTime(int epochSeconds) {
  final local = DateTime.fromMillisecondsSinceEpoch(
    epochSeconds * 1000,
  ).toLocal();
  final hour = local.hour.toString().padLeft(2, '0');
  final minute = local.minute.toString().padLeft(2, '0');
  return '${local.month} 月 ${local.day} 日 $hour:$minute';
}

class MealDetailSheet extends StatefulWidget {
  const MealDetailSheet({super.key, required this.post, required this.token});

  final Post post;
  final String? token;

  @override
  State<MealDetailSheet> createState() => _MealDetailSheetState();
}

class _MealDetailSheetState extends State<MealDetailSheet> {
  int _photoIndex = 0;

  PostPhoto? get _currentPhoto {
    final photos = widget.post.photos;
    if (photos.isEmpty) {
      return null;
    }
    final index = _photoIndex.clamp(0, photos.length - 1);
    return photos[index];
  }

  @override
  Widget build(BuildContext context) {
    final post = widget.post;
    final photos = post.photos;
    final currentPhoto = _currentPhoto;

    return SafeArea(
      top: false,
      child: ConstrainedBox(
        constraints: BoxConstraints(
          maxHeight: MediaQuery.of(context).size.height * 0.88,
        ),
        child: Padding(
          key: const Key('meal-detail-sheet'),
          padding: const EdgeInsets.fromLTRB(18, 12, 18, 18),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: <Widget>[
              Container(
                width: 38,
                height: 4,
                decoration: BoxDecoration(
                  color: AsfalothColors.border,
                  borderRadius: BorderRadius.circular(99),
                ),
              ),
              const SizedBox(height: 14),
              Row(
                children: <Widget>[
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: <Widget>[
                        Text(
                          mealTypeLabel(post.mealType),
                          style: const TextStyle(
                            fontSize: 19,
                            fontWeight: FontWeight.w800,
                          ),
                        ),
                        const SizedBox(height: 3),
                        Text(
                          '${_formatMealTime(post.createdAt)} · ${post.totalCalories} 千卡',
                          style: const TextStyle(
                            color: AsfalothColors.textSecondary,
                            fontSize: 11.5,
                          ),
                        ),
                      ],
                    ),
                  ),
                  if (photos.length > 1)
                    Text(
                      '${_photoIndex.clamp(0, photos.length - 1) + 1}/${photos.length}',
                      style: const TextStyle(
                        color: AsfalothColors.accentSoft,
                        fontSize: 12,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                ],
              ),
              const SizedBox(height: 12),
              Flexible(
                child: SingleChildScrollView(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: <Widget>[
                      if (photos.isEmpty)
                        Container(
                          height: 180,
                          width: double.infinity,
                          alignment: Alignment.center,
                          decoration: BoxDecoration(
                            color: AsfalothColors.surfaceHigh,
                            borderRadius: BorderRadius.circular(16),
                          ),
                          child: const Text(
                            '没有照片',
                            style: TextStyle(
                              color: AsfalothColors.textSecondary,
                            ),
                          ),
                        )
                      else
                        SizedBox(
                          height: 232,
                          child: PageView.builder(
                            key: const Key('meal-detail-photo-pager'),
                            itemCount: photos.length,
                            onPageChanged: (index) {
                              setState(() => _photoIndex = index);
                            },
                            itemBuilder: (context, index) {
                              return Padding(
                                padding: const EdgeInsets.only(right: 6),
                                child: ClipRRect(
                                  borderRadius: BorderRadius.circular(16),
                                  child: PostPhotoImage(
                                    photo: photos[index],
                                    token: widget.token,
                                  ),
                                ),
                              );
                            },
                          ),
                        ),
                      if (photos.length > 1)
                        const Padding(
                          padding: EdgeInsets.only(top: 8),
                          child: Text(
                            '左右滑动照片查看对应营养',
                            style: TextStyle(
                              color: AsfalothColors.textSecondary,
                              fontSize: 10.5,
                            ),
                          ),
                        ),
                      const SizedBox(height: 14),
                      if (currentPhoto != null)
                        _NutritionPanel(
                          key: ValueKey<String>(currentPhoto.id),
                          photo: currentPhoto,
                        ),
                    ],
                  ),
                ),
              ),
              const SizedBox(height: 12),
              SizedBox(
                width: double.infinity,
                child: FilledButton(
                  key: const Key('close-meal-sheet'),
                  onPressed: () => Navigator.of(context).pop(),
                  child: const Text('关闭'),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _NutritionPanel extends StatelessWidget {
  const _NutritionPanel({super.key, required this.photo});

  final PostPhoto photo;

  @override
  Widget build(BuildContext context) {
    final sample = sampleNutritionForPhoto(photo);
    return Column(
      key: const Key('meal-detail-nutrition'),
      crossAxisAlignment: CrossAxisAlignment.start,
      children: <Widget>[
        Row(
          children: <Widget>[
            Text(
              '本张照片 ${sample.calories} 千卡',
              style: const TextStyle(
                fontSize: 13,
                fontWeight: FontWeight.w700,
              ),
            ),
            const Spacer(),
            const Text(
              '占每日目标 · 示例数据',
              style: TextStyle(
                color: AsfalothColors.textSecondary,
                fontSize: 10.5,
              ),
            ),
          ],
        ),
        const SizedBox(height: 12),
        for (final metric in sample.metrics)
          Padding(
            padding: const EdgeInsets.only(bottom: 12),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                Row(
                  children: <Widget>[
                    Text(
                      metric.label,
                      style: const TextStyle(
                        color: AsfalothColors.textPrimary,
                        fontSize: 12.5,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                    const SizedBox(width: 8),
                    Text(
                      '${metric.grams.toStringAsFixed(1)} g / ${metric.dailyTargetGrams.toStringAsFixed(0)} g',
                      style: const TextStyle(
                        color: AsfalothColors.textSecondary,
                        fontSize: 10.5,
                      ),
                    ),
                    const Spacer(),
                    Text(
                      '${metric.percent}%',
                      key: Key('nutrition-${metric.id}-percent'),
                      style: const TextStyle(
                        color: AsfalothColors.accentSoft,
                        fontSize: 12.5,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 6),
                ClipRRect(
                  borderRadius: BorderRadius.circular(99),
                  child: LinearProgressIndicator(
                    key: Key('nutrition-${metric.id}-bar'),
                    value: (metric.percent / 100).clamp(0.0, 1.0).toDouble(),
                    minHeight: 5,
                    backgroundColor: AsfalothColors.border,
                    valueColor: const AlwaysStoppedAnimation<Color>(
                      AsfalothColors.accent,
                    ),
                  ),
                ),
              ],
            ),
          ),
      ],
    );
  }
}
