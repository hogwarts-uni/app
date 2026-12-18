import '../../../core/posts/post_models.dart';
import '../../capture/model/meal_slot.dart';

class MealDayGroup {
  const MealDayGroup({required this.date, required this.posts});

  final DateTime date;
  final List<Post> posts;

  int get totalCalories =>
      posts.fold<int>(0, (total, post) => total + post.totalCalories);
}

DateTime localDateOnly(DateTime value) =>
    DateTime(value.year, value.month, value.day);

int _utcDayNumber(DateTime value) =>
    DateTime.utc(value.year, value.month, value.day).millisecondsSinceEpoch ~/
    Duration.millisecondsPerDay;

String formatMealDayLabel(DateTime date, {DateTime? now}) {
  final today = now ?? DateTime.now();
  final diff = _utcDayNumber(today) - _utcDayNumber(date);
  if (diff == 0) {
    return '今天';
  }
  if (diff == 1) {
    return '昨天';
  }
  const weekdays = <String>['周一', '周二', '周三', '周四', '周五', '周六', '周日'];
  return '${date.month} 月 ${date.day} 日 ${weekdays[date.weekday - 1]}';
}

String mealTypeLabel(String? mealType) {
  for (final slot in MealSlot.values) {
    if (slot.apiValue == mealType) {
      return slot.label;
    }
  }
  return '餐食';
}

List<MealDayGroup> groupPostsByDay(List<Post> posts) {
  final sorted = <Post>[...posts]..sort((a, b) {
    final byTime = b.createdAt.compareTo(a.createdAt);
    if (byTime != 0) {
      return byTime;
    }
    return b.id.compareTo(a.id);
  });

  final groups = <String, MealDayGroup>{};
  for (final post in sorted) {
    final local = DateTime.fromMillisecondsSinceEpoch(
      post.createdAt * 1000,
    ).toLocal();
    final day = localDateOnly(local);
    final key = '${day.year}-${day.month}-${day.day}';
    final existing = groups[key];
    if (existing != null) {
      existing.posts.add(post);
    } else {
      groups[key] = MealDayGroup(date: day, posts: <Post>[post]);
    }
  }

  return groups.values.toList()
    ..sort((a, b) => b.date.compareTo(a.date));
}
