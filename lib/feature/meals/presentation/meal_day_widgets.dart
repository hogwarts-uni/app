import 'package:material_ui/material_ui.dart';

import '../../../core/designsystem/asfaloth_theme.dart';
import '../../../core/posts/post_models.dart';
import '../../../core/posts/post_photo_image.dart';
import '../../capture/model/meal_slot.dart';
import '../model/meal_group.dart';

/// 某一天相对每日目标的状态：正常 / 略超 / 超得多。
enum DayStatus { light, slightlyOver, wayOver }

DayStatus dayStatusFor({required int calories, required int target}) {
  if (target <= 0) {
    return DayStatus.light;
  }
  final ratio = calories / target;
  if (ratio <= 1.0) {
    return DayStatus.light;
  }
  if (ratio < 1.3) {
    return DayStatus.slightlyOver;
  }
  return DayStatus.wayOver;
}

/// 日历与日期标题上共用的小标识：小花 / 火焰 / 炸弹。
class DayStatusBadge extends StatelessWidget {
  const DayStatusBadge({super.key, required this.status, this.size = 15});

  final DayStatus status;
  final double size;

  @override
  Widget build(BuildContext context) {
    return switch (status) {
      DayStatus.light => Icon(
        Icons.local_florist_rounded,
        size: size,
        color: const Color(0xFFFF8FB1),
      ),
      DayStatus.slightlyOver => Icon(
        Icons.local_fire_department_rounded,
        size: size,
        color: AsfalothColors.accent,
      ),
      DayStatus.wayOver => SizedBox(
        width: size,
        height: size,
        child: CustomPaint(painter: _BombPainter()),
      ),
    };
  }
}

class _BombPainter extends CustomPainter {
  @override
  void paint(Canvas canvas, Size size) {
    final body = Paint()..color = const Color(0xFFFF6B6B);
    final r = size.width * 0.34;
    final center = Offset(size.width * 0.48, size.height * 0.62);
    canvas.drawCircle(center, r, body);
    // 引线
    final fuse = Paint()
      ..color = const Color(0xFFFFC46B)
      ..strokeWidth = size.width * 0.11
      ..strokeCap = StrokeCap.round
      ..style = PaintingStyle.stroke;
    final path = Path()
      ..moveTo(center.dx + r * 0.75, center.dy - r * 0.75)
      ..quadraticBezierTo(
        center.dx + r * 1.5,
        center.dy - r * 1.5,
        center.dx + r * 0.9,
        center.dy - r * 2.1,
      );
    canvas.drawPath(path, fuse);
    // 火花
    canvas.drawCircle(
      Offset(center.dx + r * 0.9, center.dy - r * 2.15),
      size.width * 0.09,
      Paint()..color = const Color(0xFFFFE28A),
    );
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}

String dayCalorieDeltaLabel({required int calories, required int target}) {
  if (target <= 0) {
    return '$calories 千卡';
  }
  final diff = calories - target;
  if (diff.abs() <= (target * 0.02).round()) {
    return '刚好达标';
  }
  if (diff < 0) {
    return '比目标少 ${-diff} 千卡';
  }
  return '比目标多 $diff 千卡';
}

String formatFullDayLabel(DateTime date) {
  const weekdays = <String>['周一', '周二', '周三', '周四', '周五', '周六', '周日'];
  return '${date.year} 年 ${date.month} 月 ${date.day} 日 · ${weekdays[date.weekday - 1]}';
}

/// 一天的标题行：具体日期 + 当天热量 + 与目标的差距 + 状态标识。
class DayHeader extends StatelessWidget {
  const DayHeader({
    super.key,
    required this.date,
    required this.calories,
    required this.targetKcal,
  });

  final DateTime date;
  final int calories;
  final int targetKcal;

  @override
  Widget build(BuildContext context) {
    final status = dayStatusFor(calories: calories, target: targetKcal);
    return Padding(
      padding: const EdgeInsets.fromLTRB(2, 12, 2, 8),
      child: Row(
        children: <Widget>[
          DayStatusBadge(status: status, size: 16),
          const SizedBox(width: 6),
          Expanded(
            child: Text(
              formatFullDayLabel(date),
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: const TextStyle(fontSize: 13.5, fontWeight: FontWeight.w800),
            ),
          ),
          Text(
            '$calories 千卡',
            style: const TextStyle(
              color: AsfalothColors.accentSoft,
              fontSize: 12.5,
              fontWeight: FontWeight.w700,
            ),
          ),
          const SizedBox(width: 6),
          Text(
            dayCalorieDeltaLabel(calories: calories, target: targetKcal),
            style: const TextStyle(
              color: AsfalothColors.textSecondary,
              fontSize: 10.5,
            ),
          ),
        ],
      ),
    );
  }
}

/// 把一天的照片按 早餐 / 午餐 / 晚餐 / 加餐 顺序排成三列九宫格。
class MealPhotoGrid extends StatelessWidget {
  const MealPhotoGrid({
    super.key,
    required this.posts,
    required this.token,
    required this.onTapPost,
    this.targetKcal = 2000,
  });

  final List<Post> posts;
  final String? token;
  final void Function(Post post) onTapPost;
  final int targetKcal;

  List<Post> _postsForSlot(MealSlot slot) {
    final list = posts.where((post) {
      if (post.mealType != null) {
        return post.mealType == slot.apiValue;
      }
      final hour = DateTime.fromMillisecondsSinceEpoch(
        post.createdAt * 1000,
      ).toLocal().hour;
      return _slotForHour(hour) == slot;
    }).toList()..sort((a, b) => a.createdAt.compareTo(b.createdAt));
    return list;
  }

  static MealSlot _slotForHour(int hour) {
    if (hour < 10) {
      return MealSlot.breakfast;
    }
    if (hour < 15) {
      return MealSlot.lunch;
    }
    if (hour < 21) {
      return MealSlot.dinner;
    }
    return MealSlot.snack;
  }

  @override
  Widget build(BuildContext context) {
    final slots = <MealSlot, List<Post>>{
      for (final slot in MealSlot.values) slot: _postsForSlot(slot),
    };
    final blocks = <Widget>[];
    for (final slot in MealSlot.values) {
      final slotPosts = slots[slot]!;
      if (slotPosts.isEmpty) {
        continue;
      }
      final calories = slotPosts.fold<int>(
        0,
        (total, post) => total + post.totalCalories,
      );
      blocks.add(
        Padding(
          padding: const EdgeInsets.only(top: 6, bottom: 6),
          child: Row(
            children: <Widget>[
              Text(
                slot.label,
                style: const TextStyle(
                  fontSize: 12,
                  fontWeight: FontWeight.w700,
                  color: AsfalothColors.textPrimary,
                ),
              ),
              const SizedBox(width: 6),
              Text(
                '$calories 千卡',
                style: const TextStyle(
                  color: AsfalothColors.textSecondary,
                  fontSize: 10.5,
                ),
              ),
            ],
          ),
        ),
      );
      final items = <Widget>[];
      for (final post in slotPosts) {
        for (final photo in post.photos) {
          items.add(
            _GridPhoto(
              key: ValueKey<String>('grid-photo-${photo.id}'),
              photo: photo,
              token: token,
              onTap: () => onTapPost(post),
            ),
          );
        }
      }
      blocks.add(
        LayoutBuilder(
          builder: (context, constraints) {
            final size = (constraints.maxWidth - 12) / 3;
            return Wrap(
              spacing: 6,
              runSpacing: 6,
              children: <Widget>[
                for (final item in items) SizedBox(width: size, child: item),
              ],
            );
          },
        ),
      );
    }
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: blocks,
    );
  }
}

class _GridPhoto extends StatelessWidget {
  const _GridPhoto({
    super.key,
    required this.photo,
    required this.token,
    required this.onTap,
  });

  final PostPhoto photo;
  final String? token;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: onTap,
      child: AspectRatio(
        aspectRatio: 1,
        child: ClipRRect(
          borderRadius: BorderRadius.circular(10),
          child: Stack(
            fit: StackFit.expand,
            children: <Widget>[
              PostPhotoImage(photo: photo, token: token),
              Positioned(
                right: 4,
                bottom: 4,
                child: Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 5,
                    vertical: 2,
                  ),
                  decoration: BoxDecoration(
                    color: const Color(0xB3000000),
                    borderRadius: BorderRadius.circular(6),
                  ),
                  child: Text(
                    '${sampleCaloriesForPhoto(photo)} 千卡',
                    style: const TextStyle(
                      color: Colors.white,
                      fontSize: 9,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

int sampleCaloriesForPhoto(PostPhoto photo) {
  final base = photo.totalCalories > 0 ? photo.totalCalories : 0;
  if (base > 0) {
    return base;
  }
  return 320;
}

Map<DateTime, MealDayGroup> groupPostsByDayMap(List<Post> posts) {
  final groups = groupPostsByDay(posts);
  return <DateTime, MealDayGroup>{
    for (final group in groups) localDateOnly(group.date): group,
  };
}
