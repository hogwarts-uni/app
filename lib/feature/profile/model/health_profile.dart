/// Local placeholder health profile until profile/health APIs exist.
class HealthProfile {
  const HealthProfile({
    required this.name,
    required this.age,
    required this.heightCm,
    required this.startWeightKg,
    required this.targetWeightKg,
    required this.currentWeightKg,
    required this.history,
  });

  final String name;
  final int age;
  final double heightCm;
  final double startWeightKg;
  final double targetWeightKg;
  final double currentWeightKg;
  final List<double> history;

  double get lostKg {
    final value = startWeightKg - currentWeightKg;
    return value > 0 ? value : 0;
  }

  double get remainingKg {
    final value = currentWeightKg - targetWeightKg;
    return value > 0 ? value : 0;
  }

  double get progress {
    final total = startWeightKg - targetWeightKg;
    if (total <= 0) {
      return currentWeightKg <= targetWeightKg ? 1 : 0;
    }
    final value = lostKg / total;
    if (value < 0) return 0;
    if (value > 1) return 1;
    return value;
  }

  double get bmi {
    final heightMeters = heightCm / 100;
    return currentWeightKg / (heightMeters * heightMeters);
  }

  String get bmiLabel {
    final value = bmi;
    if (value < 18.5) return '偏低';
    if (value < 24) return '正常范围';
    return '偏高';
  }

  HealthProfile recordWeight(double weightKg) {
    final nextHistory = <double>[...history, weightKg];
    final trimmed = nextHistory.length > 12
        ? nextHistory.sublist(nextHistory.length - 12)
        : nextHistory;
    return HealthProfile(
      name: name,
      age: age,
      heightCm: heightCm,
      startWeightKg: startWeightKg,
      targetWeightKg: targetWeightKg,
      currentWeightKg: weightKg,
      history: trimmed,
    );
  }
}

const HealthProfile mockHealthProfile = HealthProfile(
  name: '林一',
  age: 28,
  heightCm: 172,
  startWeightKg: 72.0,
  targetWeightKg: 64.0,
  currentWeightKg: 68.4,
  history: <double>[
    72.0,
    71.3,
    70.8,
    70.2,
    69.7,
    69.3,
    69.0,
    68.7,
    68.4,
  ],
);
