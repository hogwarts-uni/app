import 'package:asfaloth/feature/profile/model/health_profile.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('mock profile derives progress, remaining gap, and BMI', () {
    const profile = mockHealthProfile;
    expect(profile.lostKg, closeTo(3.6, 0.001));
    expect(profile.remainingKg, closeTo(4.4, 0.001));
    expect(profile.progress, closeTo(0.45, 0.001));
    expect(profile.bmi, closeTo(23.12, 0.01));
    expect(profile.bmiLabel, '正常范围');
  });

  test('recordWeight updates current weight and appends history', () {
    const profile = mockHealthProfile;
    final updated = profile.recordWeight(68.0);
    expect(updated.currentWeightKg, 68.0);
    expect(updated.history.last, 68.0);
    expect(updated.history.length, profile.history.length + 1);
    expect(updated.lostKg, closeTo(4.0, 0.001));
    expect(updated.progress, closeTo(0.5, 0.001));
  });
}
