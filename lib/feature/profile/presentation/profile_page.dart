import 'dart:async';

import 'package:material_ui/material_ui.dart';

import '../../../core/auth/auth_controller.dart';
import '../../../core/auth/auth_scope.dart';
import '../../../core/designsystem/asfaloth_theme.dart';
import '../model/weight_plan.dart';
import 'profile_settings_page.dart';
import 'weight_setup_sheet.dart';

class ProfilePage extends StatefulWidget {
  const ProfilePage({super.key});

  static Route<void> route() {
    return MaterialPageRoute<void>(builder: (_) => const ProfilePage());
  }

  @override
  State<ProfilePage> createState() => _ProfilePageState();
}

class _ProfilePageState extends State<ProfilePage> {
  AuthController? _auth;

  @override
  void initState() {
    super.initState();
    unawaited(WeightPlanStore.instance.load());
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final auth = AuthScope.of(context);
    if (!identical(auth, _auth)) {
      _auth?.removeListener(_handleAuthChanged);
      _auth = auth..addListener(_handleAuthChanged);
    }
  }

  @override
  void dispose() {
    _auth?.removeListener(_handleAuthChanged);
    super.dispose();
  }

  /// 退出登录后自动离开「我的」页，回到未登录的首页状态。
  void _handleAuthChanged() {
    if (_auth?.isAuthenticated ?? true) {
      return;
    }
    final navigator = Navigator.of(context);
    if (mounted && navigator.canPop()) {
      navigator.pop();
    }
  }

  Future<void> _editPlan(WeightPlan? current) async {
    final next = await showWeightSetupSheet(context, initial: current);
    if (next == null) {
      return;
    }
    await WeightPlanStore.instance.save(next);
    if (current == null) {
      // 第一次设定目标，把起始体重作为趋势的起点。
      await WeightPlanStore.instance.recordWeight(next.currentKg);
    }
  }

  Future<void> _recordWeight(WeightPlan plan) async {
    final controller = TextEditingController(
      text: plan.currentKg.toStringAsFixed(1),
    );
    final value = await showDialog<double>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        backgroundColor: AsfalothColors.surface,
        title: const Text('记录今天的体重'),
        content: TextField(
          controller: controller,
          autofocus: true,
          keyboardType: const TextInputType.numberWithOptions(decimal: true),
          decoration: const InputDecoration(suffixText: '公斤'),
        ),
        actions: <Widget>[
          TextButton(
            onPressed: () => Navigator.of(dialogContext).pop(),
            child: const Text('取消'),
          ),
          TextButton(
            onPressed: () => Navigator.of(
              dialogContext,
            ).pop(double.tryParse(controller.text.trim())),
            child: const Text('保存'),
          ),
        ],
      ),
    );
    if (value == null || value <= 0) {
      return;
    }
    await WeightPlanStore.instance.recordWeight(value);
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      key: const Key('profile-page'),
      backgroundColor: AsfalothColors.background,
      body: SafeArea(
        child: ValueListenableBuilder<WeightPlan?>(
          valueListenable: WeightPlanStore.instance.plan,
          builder: (context, plan, _) {
            return ListView(
              padding: const EdgeInsets.fromLTRB(16, 12, 16, 32),
              children: <Widget>[
                _Header(
                  onSettings: () =>
                      Navigator.of(context).push(ProfileSettingsPage.route()),
                ),
                const SizedBox(height: 18),
                _WeightCard(
                  plan: plan,
                  onSetup: () => _editPlan(plan),
                  onRecord: plan == null ? null : () => _recordWeight(plan),
                ),
                const SizedBox(height: 14),
                _WeightTrendCard(plan: plan),
                const SizedBox(height: 14),
                _NutritionCard(plan: plan),
              ],
            );
          },
        ),
      ),
    );
  }
}

class _Header extends StatelessWidget {
  const _Header({required this.onSettings});

  final VoidCallback onSettings;

  @override
  Widget build(BuildContext context) {
    final canPop = Navigator.of(context).canPop();
    return Row(
      children: <Widget>[
        if (canPop) ...<Widget>[
          IconButton(
            key: const Key('profile-back-button'),
            tooltip: '返回',
            padding: EdgeInsets.zero,
            constraints: const BoxConstraints(minWidth: 36, minHeight: 36),
            onPressed: () => Navigator.of(context).maybePop(),
            icon: const Icon(Icons.arrow_back_ios_new_rounded, size: 18),
            color: AsfalothColors.textPrimary,
          ),
          const SizedBox(width: 8),
        ],
        Container(
          width: 44,
          height: 44,
          decoration: BoxDecoration(
            gradient: const LinearGradient(
              begin: Alignment.topLeft,
              end: Alignment.bottomRight,
              colors: <Color>[
                AsfalothColors.accentSoft,
                AsfalothColors.accent,
              ],
            ),
            borderRadius: BorderRadius.circular(14),
          ),
          child: const Icon(
            Icons.restaurant_rounded,
            size: 22,
            color: AsfalothColors.onAccent,
          ),
        ),
        const SizedBox(width: 12),
        const Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: <Widget>[
            Text(
              '一口',
              style: TextStyle(fontSize: 19, fontWeight: FontWeight.w800),
            ),
            SizedBox(height: 2),
            Text(
              '把每天吃下的，好好记下来',
              style: TextStyle(
                color: AsfalothColors.textSecondary,
                fontSize: 11,
              ),
            ),
          ],
        ),
        const Spacer(),
        IconButton(
          key: const Key('profile-settings-entry'),
          tooltip: '设置',
          onPressed: onSettings,
          icon: const Icon(Icons.settings_outlined),
          color: AsfalothColors.textPrimary,
        ),
      ],
    );
  }
}

class _WeightCard extends StatelessWidget {
  const _WeightCard({
    required this.plan,
    required this.onSetup,
    required this.onRecord,
  });

  final WeightPlan? plan;
  final VoidCallback onSetup;
  final VoidCallback? onRecord;

  @override
  Widget build(BuildContext context) {
    final current = plan;
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: AsfalothColors.surface,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: AsfalothColors.border),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Row(
            children: <Widget>[
              const Text(
                '体重管理',
                style: TextStyle(fontSize: 15, fontWeight: FontWeight.w800),
              ),
              const Spacer(),
              TextButton(
                key: const Key('weight-plan-edit'),
                onPressed: onSetup,
                child: Text(current == null ? '去设置' : '调整目标'),
              ),
            ],
          ),
          if (current == null) ...<Widget>[
            const SizedBox(height: 4),
            const Text(
              '还没有设置目标',
              style: TextStyle(fontSize: 13, fontWeight: FontWeight.w600),
            ),
            const SizedBox(height: 6),
            const Text(
              '告诉一口你现在多重、想瘦到多少、给自己多久，\n它会算出每天该吃多少千卡。',
              style: TextStyle(
                color: AsfalothColors.textSecondary,
                fontSize: 11.5,
                height: 1.6,
              ),
            ),
            const SizedBox(height: 14),
            SizedBox(
              width: double.infinity,
              child: FilledButton(
                key: const Key('weight-plan-start'),
                onPressed: onSetup,
                child: const Text('设置体重目标'),
              ),
            ),
          ] else ...<Widget>[
            const SizedBox(height: 10),
            Row(
              crossAxisAlignment: CrossAxisAlignment.end,
              children: <Widget>[
                Text(
                  current.currentKg.toStringAsFixed(1),
                  style: const TextStyle(
                    fontSize: 32,
                    fontWeight: FontWeight.w800,
                    height: 1,
                  ),
                ),
                const SizedBox(width: 4),
                const Padding(
                  padding: EdgeInsets.only(bottom: 3),
                  child: Text(
                    '公斤',
                    style: TextStyle(
                      color: AsfalothColors.textSecondary,
                      fontSize: 11.5,
                    ),
                  ),
                ),
                const Spacer(),
                Column(
                  crossAxisAlignment: CrossAxisAlignment.end,
                  children: <Widget>[
                    Text(
                      '目标 ${current.targetKg.toStringAsFixed(1)} 公斤',
                      style: const TextStyle(
                        color: AsfalothColors.textSecondary,
                        fontSize: 11.5,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      '还差 ${current.remainingKg.toStringAsFixed(1)} 公斤',
                      style: const TextStyle(
                        color: AsfalothColors.accentSoft,
                        fontSize: 11.5,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ],
                ),
              ],
            ),
            const SizedBox(height: 14),
            ClipRRect(
              borderRadius: BorderRadius.circular(99),
              child: LinearProgressIndicator(
                value: current.progress.toDouble(),
                minHeight: 7,
                backgroundColor: AsfalothColors.surfaceHigh,
                valueColor: const AlwaysStoppedAnimation<Color>(
                  AsfalothColors.accent,
                ),
              ),
            ),
            const SizedBox(height: 14),
            Row(
              children: <Widget>[
                Expanded(
                  child: Container(
                    padding: const EdgeInsets.symmetric(vertical: 10),
                    decoration: BoxDecoration(
                      color: AsfalothColors.surfaceHigh,
                      borderRadius: BorderRadius.circular(12),
                    ),
                    child: Column(
                      children: <Widget>[
                        Text(
                          '${current.dailyTargetKcal}',
                          style: const TextStyle(
                            color: AsfalothColors.accentSoft,
                            fontSize: 17,
                            fontWeight: FontWeight.w800,
                          ),
                        ),
                        const SizedBox(height: 2),
                        const Text(
                          '每日目标 · 千卡',
                          style: TextStyle(
                            color: AsfalothColors.textSecondary,
                            fontSize: 9.5,
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: Container(
                    padding: const EdgeInsets.symmetric(vertical: 10),
                    decoration: BoxDecoration(
                      color: AsfalothColors.surfaceHigh,
                      borderRadius: BorderRadius.circular(12),
                    ),
                    child: Column(
                      children: <Widget>[
                        Text(
                          '${(current.days / 7).round()} 周',
                          style: const TextStyle(
                            color: AsfalothColors.textPrimary,
                            fontSize: 17,
                            fontWeight: FontWeight.w800,
                          ),
                        ),
                        const SizedBox(height: 2),
                        const Text(
                          '目标周期',
                          style: TextStyle(
                            color: AsfalothColors.textSecondary,
                            fontSize: 9.5,
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 12),
            SizedBox(
              width: double.infinity,
              child: OutlinedButton(
                key: const Key('weight-plan-record'),
                onPressed: onRecord,
                child: const Text('记录今天体重'),
              ),
            ),
          ],
        ],
      ),
    );
  }
}

/// 体重趋势：把本地记录画成一条折线，带目标线。
class _WeightTrendCard extends StatelessWidget {
  const _WeightTrendCard({required this.plan});

  final WeightPlan? plan;

  @override
  Widget build(BuildContext context) {
    return ValueListenableBuilder<List<WeightEntry>>(
      valueListenable: WeightPlanStore.instance.history,
      builder: (context, entries, _) {
        final target = plan?.targetKg;
        final values = entries.map((entry) => entry.kg).toList();
        final change = values.length >= 2
            ? values.first - values.last
            : 0.0;
        final changeText = values.length < 2
            ? '再记几次就有对比了'
            : change > 0
            ? '下降 ${change.toStringAsFixed(1)} 公斤'
            : change < 0
            ? '上升 ${(-change).toStringAsFixed(1)} 公斤'
            : '持平';
        return _ProfileCard(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: <Widget>[
              Row(
                children: <Widget>[
                  const Expanded(
                    child: Text(
                      '体重下降趋势',
                      style: TextStyle(
                        fontSize: 13,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ),
                  Text(
                    values.isEmpty ? '还没有记录' : '近 ${values.length} 次 · $changeText',
                    style: const TextStyle(
                      color: AsfalothColors.textSecondary,
                      fontSize: 11,
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 12),
              SizedBox(
                key: const Key('weight-trend-chart'),
                width: double.infinity,
                height: 150,
                child: values.isEmpty
                    ? const Center(
                        child: Text(
                          '记录一次体重，这里会出现趋势线',
                          style: TextStyle(
                            color: AsfalothColors.textSecondary,
                            fontSize: 11.5,
                          ),
                        ),
                      )
                    : CustomPaint(
                        painter: WeightTrendPainter(
                          history: values,
                          targetWeight: target ?? values.last,
                        ),
                        child: const SizedBox.expand(),
                      ),
              ),
            ],
          ),
        );
      },
    );
  }
}

class WeightTrendPainter extends CustomPainter {
  WeightTrendPainter({required this.history, required this.targetWeight});

  final List<double> history;
  final double targetWeight;

  @override
  void paint(Canvas canvas, Size size) {
    if (history.isEmpty) {
      return;
    }
    const left = 34.0;
    const right = 12.0;
    const top = 10.0;
    const bottom = 22.0;
    final chart = Rect.fromLTRB(
      left,
      top,
      size.width - right,
      size.height - bottom,
    );
    if (chart.width <= 0 || chart.height <= 0) {
      return;
    }

    var minValue = history.reduce((a, b) => a < b ? a : b);
    var maxValue = history.reduce((a, b) => a > b ? a : b);
    if (targetWeight < minValue) minValue = targetWeight;
    if (targetWeight > maxValue) maxValue = targetWeight;
    final range = maxValue - minValue;
    final pad = range == 0 ? 1.0 : range * 0.15;
    final yMin = minValue - pad;
    final yMax = maxValue + pad;

    double yFor(double value) {
      return chart.bottom - (value - yMin) / (yMax - yMin) * chart.height;
    }

    const labelStyle = TextStyle(
      color: AsfalothColors.textSecondary,
      fontSize: 10,
    );

    void drawLabel(String text, Offset offset) {
      final painter = TextPainter(
        text: TextSpan(text: text, style: labelStyle),
        textDirection: TextDirection.ltr,
      )..layout();
      painter.paint(canvas, offset);
    }

    final gridPaint = Paint()
      ..color = AsfalothColors.border
      ..strokeWidth = 1;
    for (final value in <double>[yMax, (yMax + yMin) / 2, yMin]) {
      final y = yFor(value);
      canvas.drawLine(Offset(chart.left, y), Offset(chart.right, y), gridPaint);
      drawLabel(value.toStringAsFixed(1), Offset(0, y - 6));
    }

    final targetY = yFor(targetWeight);
    final targetPaint = Paint()
      ..color = AsfalothColors.accentSoft.withValues(alpha: 0.7)
      ..strokeWidth = 1.2;
    for (double x = chart.left; x < chart.right; x += 7) {
      final endX = x + 4 > chart.right ? chart.right : x + 4;
      canvas.drawLine(Offset(x, targetY), Offset(endX, targetY), targetPaint);
    }
    drawLabel('目标', Offset(chart.right - 24, targetY - 13));

    final points = <Offset>[];
    for (var i = 0; i < history.length; i++) {
      final x = history.length == 1
          ? chart.center.dx
          : chart.left + i * chart.width / (history.length - 1);
      points.add(Offset(x, yFor(history[i])));
    }

    final path = Path()..moveTo(points.first.dx, points.first.dy);
    for (var i = 1; i < points.length; i++) {
      final previous = points[i - 1];
      final current = points[i];
      final midX = (previous.dx + current.dx) / 2;
      path.cubicTo(midX, previous.dy, midX, current.dy, current.dx, current.dy);
    }

    final areaPath = Path.from(path)
      ..lineTo(points.last.dx, chart.bottom)
      ..lineTo(points.first.dx, chart.bottom)
      ..close();
    final areaPaint = Paint()
      ..shader = LinearGradient(
        begin: Alignment.topCenter,
        end: Alignment.bottomCenter,
        colors: <Color>[
          AsfalothColors.accent.withValues(alpha: 0.22),
          AsfalothColors.accent.withValues(alpha: 0.0),
        ],
      ).createShader(chart);
    canvas.drawPath(areaPath, areaPaint);

    final linePaint = Paint()
      ..color = AsfalothColors.accent
      ..style = PaintingStyle.stroke
      ..strokeWidth = 2.6
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round;
    canvas.drawPath(path, linePaint);

    for (var i = 0; i < points.length - 1; i++) {
      canvas.drawCircle(points[i], 3, Paint()..color = AsfalothColors.surface);
      canvas.drawCircle(
        points[i],
        3,
        Paint()
          ..color = AsfalothColors.accent
          ..style = PaintingStyle.stroke
          ..strokeWidth = 1.6,
      );
    }
    final last = points.last;
    canvas.drawCircle(
      last,
      8,
      Paint()..color = AsfalothColors.accent.withValues(alpha: 0.2),
    );
    canvas.drawCircle(last, 5, Paint()..color = AsfalothColors.accent);

    drawLabel('较早', Offset(chart.left, chart.bottom + 6));
    final nowPainter = TextPainter(
      text: const TextSpan(text: '现在', style: labelStyle),
      textDirection: TextDirection.ltr,
    )..layout();
    nowPainter.paint(
      canvas,
      Offset(chart.right - nowPainter.width, chart.bottom + 6),
    );
  }

  @override
  bool shouldRepaint(covariant WeightTrendPainter oldDelegate) {
    return oldDelegate.history != history ||
        oldDelegate.targetWeight != targetWeight;
  }
}

/// 体重与营养矩阵：BMI、基础代谢、每日预算、蛋白与碳水目标。
class _NutritionCard extends StatelessWidget {
  const _NutritionCard({required this.plan});

  final WeightPlan? plan;

  @override
  Widget build(BuildContext context) {
    final current = plan;
    final rows = current == null
        ? const <List<_MatrixValue>>[]
        : <List<_MatrixValue>>[
            <_MatrixValue>[
              _MatrixValue(
                label: '体重指数 BMI',
                value: current.bmi.toStringAsFixed(1),
                unit: current.bmiLabel,
              ),
              _MatrixValue(
                label: '基础代谢',
                value: '${current.maintenanceKcal.round()}',
                unit: '千卡/天',
              ),
            ],
            <_MatrixValue>[
              _MatrixValue(
                label: '每日消耗',
                value: '${current.activeKcal}',
                unit: '千卡/天',
              ),
              _MatrixValue(
                label: '每日能量预算',
                value: '${current.dailyTargetKcal}',
                unit: '千卡/天',
              ),
            ],
            <_MatrixValue>[
              _MatrixValue(
                label: '蛋白质目标',
                value: '${current.proteinTargetG}',
                unit: '克/天',
              ),
              _MatrixValue(
                label: '碳水目标',
                value: '${current.carbTargetG}',
                unit: '克/天',
              ),
            ],
          ];
    return _ProfileCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          const Text(
            '体重与营养矩阵',
            style: TextStyle(fontSize: 13, fontWeight: FontWeight.w700),
          ),
          const SizedBox(height: 4),
          Text(
            current == null
                ? '设置体重目标后自动生成'
                : '当前体重 ${current.currentKg.toStringAsFixed(1)} 公斤 · '
                      '目标 ${current.targetKg.toStringAsFixed(1)} 公斤',
            style: const TextStyle(
              color: AsfalothColors.textSecondary,
              fontSize: 11,
            ),
          ),
          const SizedBox(height: 12),
          if (current == null)
            const Text(
              '还没有数据，先去上面设一下体重目标。',
              style: TextStyle(
                color: AsfalothColors.textSecondary,
                fontSize: 11.5,
              ),
            )
          else
            for (var i = 0; i < rows.length; i++) ...<Widget>[
              if (i > 0) const SizedBox(height: 10),
              Row(
                children: <Widget>[
                  Expanded(child: _MatrixCell(item: rows[i][0])),
                  const SizedBox(width: 10),
                  Expanded(child: _MatrixCell(item: rows[i][1])),
                ],
              ),
            ],
        ],
      ),
    );
  }
}

class _MatrixValue {
  const _MatrixValue({
    required this.label,
    required this.value,
    required this.unit,
  });

  final String label;
  final String value;
  final String unit;
}

class _MatrixCell extends StatelessWidget {
  const _MatrixCell({required this.item});

  final _MatrixValue item;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
      decoration: BoxDecoration(
        color: AsfalothColors.surfaceHigh,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: AsfalothColors.border),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Text(
            item.label,
            style: const TextStyle(
              color: AsfalothColors.textSecondary,
              fontSize: 10.5,
            ),
          ),
          const SizedBox(height: 4),
          Row(
            crossAxisAlignment: CrossAxisAlignment.end,
            children: <Widget>[
              Text(
                item.value,
                style: const TextStyle(
                  fontSize: 18,
                  fontWeight: FontWeight.w800,
                  height: 1,
                ),
              ),
              const SizedBox(width: 4),
              Flexible(
                child: Text(
                  item.unit,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    color: AsfalothColors.textSecondary,
                    fontSize: 10,
                  ),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

/// 通用卡片容器。
class _ProfileCard extends StatelessWidget {
  const _ProfileCard({required this.child});

  final Widget child;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: AsfalothColors.surface,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: AsfalothColors.border),
      ),
      child: child,
    );
  }
}
