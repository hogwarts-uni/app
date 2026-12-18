import '../../../core/posts/post_models.dart';

class NutrientMetric {
  const NutrientMetric({
    required this.id,
    required this.label,
    required this.grams,
    required this.dailyTargetGrams,
    required this.percent,
  });

  final String id;
  final String label;
  final double grams;
  final double dailyTargetGrams;
  final int percent;
}

class MealNutritionSample {
  const MealNutritionSample({
    required this.calories,
    required this.metrics,
  });

  final int calories;
  final List<NutrientMetric> metrics;
}

int _stableHash(String value) {
  var hash = 0;
  for (final code in value.codeUnits) {
    hash = (hash * 31 + code) & 0x7fffffff;
  }
  return hash;
}

int _percentOf(double grams, double target) {
  return ((grams / target) * 100).round().clamp(0, 999);
}

List<String> feedNutritionTags(PostPhoto photo) {
  final foodNames = photo.llmResults
      .map((result) => result.name.trim())
      .where((name) => name.isNotEmpty)
      .map((name) => name.length > 8 ? '${name.substring(0, 8)}…' : name)
      .toList();
  final sample = sampleNutritionForPhoto(photo);
  final tags = <String>[];
  for (final metric in sample.metrics) {
    final threshold = switch (metric.id) {
      'protein' => 25,
      'carbs' => 20,
      'fat' => 15,
      'fiber' => 8,
      _ => 100,
    };
    if (metric.percent >= threshold) {
      final label = switch (metric.id) {
        'protein' => '高蛋白',
        'carbs' => '碳水',
        'fat' => '脂肪',
        'fiber' => '膳食纤维',
        _ => metric.label,
      };
      if (!tags.contains(label)) {
        tags.add(label);
      }
    }
  }
  if (tags.isEmpty) {
    tags.add('均衡');
  }
  return <String>[...foodNames, ...tags].take(4).toList();
}

/// Deterministic placeholder nutrition until LLM results are available.
MealNutritionSample sampleNutritionForPhoto(PostPhoto photo) {
  final baseCalories = photo.totalCalories > 0 ? photo.totalCalories : 320;
  final hash = _stableHash(photo.id);
  final variance = (hash % 11) / 100;

  final proteinGrams =
      (baseCalories * (0.055 + variance * 0.4)).clamp(5, 80).toDouble();
  final carbsGrams =
      (baseCalories * (0.12 + variance * 0.5)).clamp(8, 300).toDouble();
  final fatGrams =
      (baseCalories * (0.032 + variance * 0.3)).clamp(2, 120).toDouble();
  final fiberGrams =
      (baseCalories * 0.004 + (hash % 5) * 0.6).clamp(1, 40).toDouble();

  const proteinTarget = 60.0;
  const carbsTarget = 250.0;
  const fatTarget = 60.0;
  const fiberTarget = 25.0;

  return MealNutritionSample(
    calories: baseCalories,
    metrics: <NutrientMetric>[
      NutrientMetric(
        id: 'protein',
        label: '蛋白质',
        grams: proteinGrams,
        dailyTargetGrams: proteinTarget,
        percent: _percentOf(proteinGrams, proteinTarget),
      ),
      NutrientMetric(
        id: 'carbs',
        label: '碳水化合物',
        grams: carbsGrams,
        dailyTargetGrams: carbsTarget,
        percent: _percentOf(carbsGrams, carbsTarget),
      ),
      NutrientMetric(
        id: 'fat',
        label: '脂肪',
        grams: fatGrams,
        dailyTargetGrams: fatTarget,
        percent: _percentOf(fatGrams, fatTarget),
      ),
      NutrientMetric(
        id: 'fiber',
        label: '膳食纤维',
        grams: fiberGrams,
        dailyTargetGrams: fiberTarget,
        percent: _percentOf(fiberGrams, fiberTarget),
      ),
    ],
  );
}
