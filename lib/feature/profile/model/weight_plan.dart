import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// 体重管理计划：当前体重、目标体重和希望达成的时间，用来推算每天吃多少。
class WeightPlan {
  const WeightPlan({
    required this.currentKg,
    required this.targetKg,
    required this.days,
    required this.startKg,
    required this.updatedAt,
    this.heightCm = 170,
  });

  final double currentKg;
  final double targetKg;
  final int days;
  final double startKg;
  final DateTime updatedAt;

  /// 身高（厘米），用来算 BMI，没填就按 170 估。
  final double heightCm;

  /// 基础消耗的粗略估算：按体重 × 30 千卡，限制在合理区间。
  double get maintenanceKcal => (currentKg * 30).clamp(1400, 3200);

  double get remainingKg {
    final value = currentKg - targetKg;
    return value > 0 ? value : 0;
  }

  double get lostKg {
    final value = startKg - currentKg;
    return value > 0 ? value : 0;
  }

  double get progress {
    final total = startKg - targetKg;
    if (total <= 0) {
      return currentKg <= targetKg ? 1 : 0;
    }
    return (lostKg / total).clamp(0, 1);
  }

  /// 每天需要制造的热量缺口 = 体重差 × 7700 千卡 ÷ 天数。
  double get dailyDeficitKcal =>
      remainingKg <= 0 ? 0 : (remainingKg * 7700) / days;

  int get dailyTargetKcal {
    if (remainingKg <= 0) {
      return maintenanceKcal.round();
    }
    final target = maintenanceKcal - dailyDeficitKcal;
    return target.clamp(1200, maintenanceKcal).round();
  }

  /// 照这个节奏，多少天能看到目标体重。
  int get expectedDays => remainingKg <= 0
      ? 0
      : (remainingKg * 7700 / (maintenanceKcal - dailyTargetKcal)).ceil();

  /// 体重指数 BMI = 体重 / 身高²。
  double get bmi {
    final meters = heightCm / 100;
    if (meters <= 0) {
      return 0;
    }
    return currentKg / (meters * meters);
  }

  String get bmiLabel {
    final value = bmi;
    if (value <= 0) {
      return '未知';
    }
    if (value < 18.5) {
      return '偏轻';
    }
    if (value < 24) {
      return '正常范围';
    }
    if (value < 28) {
      return '偏重';
    }
    return '肥胖';
  }

  /// 蛋白质按每公斤体重 1.6 克估算。
  int get proteinTargetG => (currentKg * 1.6).round();

  /// 碳水按每日目标热量的 45% 估算，每克 4 千卡。
  int get carbTargetG => (dailyTargetKcal * 0.45 / 4).round();

  /// 日常活动下的总消耗粗估（基础消耗 × 1.3）。
  int get activeKcal => (maintenanceKcal * 1.3).round();

  WeightPlan copyWith({
    double? currentKg,
    double? targetKg,
    int? days,
    double? heightCm,
  }) {
    return WeightPlan(
      currentKg: currentKg ?? this.currentKg,
      targetKg: targetKg ?? this.targetKg,
      days: days ?? this.days,
      startKg: startKg,
      updatedAt: DateTime.now(),
      heightCm: heightCm ?? this.heightCm,
    );
  }

  Map<String, String> toPrefs() => <String, String>{
    'current': '$currentKg',
    'target': '$targetKg',
    'days': '$days',
    'start': '$startKg',
    'updatedAt': '${updatedAt.millisecondsSinceEpoch}',
    'height': '$heightCm',
  };

  static WeightPlan? fromPrefs(Map<String, String> raw) {
    final current = double.tryParse(raw['current'] ?? '');
    final target = double.tryParse(raw['target'] ?? '');
    final days = int.tryParse(raw['days'] ?? '');
    final start = double.tryParse(raw['start'] ?? '');
    final updatedAt = int.tryParse(raw['updatedAt'] ?? '');
    if (current == null || target == null || days == null || start == null) {
      return null;
    }
    return WeightPlan(
      currentKg: current,
      targetKg: target,
      days: days,
      startKg: start,
      updatedAt: DateTime.fromMillisecondsSinceEpoch(updatedAt ?? 0),
      heightCm: double.tryParse(raw['height'] ?? '') ?? 170,
    );
  }
}

/// 一条体重记录。
class WeightEntry {
  const WeightEntry({required this.date, required this.kg});

  final DateTime date;
  final double kg;

  Map<String, String> toPrefs() => <String, String>{
    'date': '${date.millisecondsSinceEpoch}',
    'kg': '$kg',
  };

  static WeightEntry? fromPrefs(Map<String, String> raw) {
    final date = int.tryParse(raw['date'] ?? '');
    final kg = double.tryParse(raw['kg'] ?? '');
    if (date == null || kg == null) {
      return null;
    }
    return WeightEntry(
      date: DateTime.fromMillisecondsSinceEpoch(date),
      kg: kg,
    );
  }

  String get label => '${date.month} 月 ${date.day} 日';
}

/// 本地保存 + 全局通知，首页的每日预算会跟着变。
class WeightPlanStore {
  WeightPlanStore._();

  static final WeightPlanStore instance = WeightPlanStore._();

  static const String _key = 'yikou.weightPlan';
  static const String _historyKey = 'yikou.weightHistory';

  final ValueNotifier<WeightPlan?> plan = ValueNotifier<WeightPlan?>(null);

  /// 体重历史，按时间正序，最新一条在最后。
  final ValueNotifier<List<WeightEntry>> history =
      ValueNotifier<List<WeightEntry>>(<WeightEntry>[]);
  bool _loaded = false;

  Future<void> load() async {
    if (_loaded) {
      return;
    }
    _loaded = true;
    try {
      final prefs = await SharedPreferences.getInstance();
      final raw = prefs.getString(_key);
      if (raw == null) {
        return;
      }
      plan.value = WeightPlan.fromPrefs(_decode(raw));
      final rawHistory = prefs.getStringList(_historyKey) ?? <String>[];
      final entries = <WeightEntry>[];
      for (final item in rawHistory) {
        final entry = WeightEntry.fromPrefs(_decode(item));
        if (entry != null) {
          entries.add(entry);
        }
      }
      entries.sort((a, b) => a.date.compareTo(b.date));
      history.value = entries;
    } on Object {
      // 读不出来就当没设置过。
    }
  }

  Future<void> save(WeightPlan next) async {
    plan.value = next;
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setString(_key, _encode(next.toPrefs()));
    } on Object {
      // 存储失败不影响当前会话使用。
    }
  }

  /// 记一条今天的体重（同一天只留最后一次）。
  Future<void> recordWeight(double kg, {DateTime? at}) async {
    final now = at ?? DateTime.now();
    final day = DateTime(now.year, now.month, now.day);
    final entries = <WeightEntry>[
      for (final entry in history.value)
        if (DateTime(entry.date.year, entry.date.month, entry.date.day) != day)
          entry,
      WeightEntry(date: day, kg: kg),
    ]..sort((a, b) => a.date.compareTo(b.date));
    history.value = entries;
    final current = plan.value;
    if (current != null) {
      await save(current.copyWith(currentKg: kg));
    }
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setStringList(
        _historyKey,
        entries.map((entry) => _encode(entry.toPrefs())).toList(),
      );
    } on Object {
      // 存不下来不影响本次会话。
    }
  }

  Future<void> clear() async {
    plan.value = null;
    history.value = <WeightEntry>[];
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.remove(_key);
      await prefs.remove(_historyKey);
    } on Object {
      // ignore
    }
  }

  static String _encode(Map<String, String> map) =>
      map.entries.map((e) => '${e.key}=${e.value}').join('&');

  static Map<String, String> _decode(String raw) {
    final result = <String, String>{};
    for (final pair in raw.split('&')) {
      final index = pair.indexOf('=');
      if (index <= 0) {
        continue;
      }
      result[pair.substring(0, index)] = pair.substring(index + 1);
    }
    return result;
  }
}
