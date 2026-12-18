import 'package:material_ui/material_ui.dart';

import '../../../core/auth/auth_controller.dart';
import '../../../core/auth/auth_scope.dart';
import '../../../core/designsystem/asfaloth_theme.dart';
import '../../../core/designsystem/user_avatar.dart';
import '../model/health_profile.dart';

class ProfilePage extends StatefulWidget {
  const ProfilePage({super.key});

  static Route<void> route() {
    return MaterialPageRoute<void>(builder: (_) => const ProfilePage());
  }

  @override
  State<ProfilePage> createState() => _ProfilePageState();
}

class _ProfilePageState extends State<ProfilePage> {
  HealthProfile _profile = mockHealthProfile;

  Future<void> _openRecordWeight() async {
    final nextWeight = await showModalBottomSheet<double>(
      context: context,
      backgroundColor: AsfalothColors.surface,
      isScrollControlled: true,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (_) => _RecordWeightSheet(
        initialWeight: _profile.currentWeightKg,
        previousWeight: _profile.history.length > 1
            ? _profile.history[_profile.history.length - 2]
            : null,
      ),
    );
    if (nextWeight != null && mounted) {
      setState(() {
        _profile = _profile.recordWeight(nextWeight);
      });
      ScaffoldMessenger.of(context)
        ..hideCurrentSnackBar()
        ..showSnackBar(
          SnackBar(
            content: Text('已记录 ${nextWeight.toStringAsFixed(1)} 公斤'),
          ),
        );
    }
  }

  Future<void> _logout(AuthController auth) async {
    final navigator = Navigator.of(context);
    await auth.logout();
    if (mounted) {
      navigator.maybePop();
    }
  }

  @override
  Widget build(BuildContext context) {
    final auth = AuthScope.of(context);
    final email = auth.user?.email ?? 'preview@asfaloth.app';
    return Scaffold(
      key: const Key('profile-page'),
      backgroundColor: AsfalothColors.background,
      body: SafeArea(
        child: Column(
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(8, 8, 8, 4),
              child: Row(
                children: [
                  IconButton(
                    key: const Key('profile-back'),
                    tooltip: '返回',
                    onPressed: () => Navigator.of(context).maybePop(),
                    icon: const Icon(Icons.arrow_back),
                    color: AsfalothColors.textPrimary,
                  ),
                  const Expanded(
                    child: Text(
                      '我的',
                      textAlign: TextAlign.center,
                      style: TextStyle(
                        fontSize: 17,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                  ),
                  const SizedBox(width: 48),
                ],
              ),
            ),
            Expanded(
              child: ListView(
                key: const Key('profile-scroll'),
                padding: const EdgeInsets.fromLTRB(16, 8, 16, 28),
                children: [
                  _PersonalOverviewCard(
                    profile: _profile,
                    email: email,
                    busy: auth.busy,
                    onLogout: () => _logout(auth),
                  ),
                  const SizedBox(height: 14),
                  _WeightStatusCard(
                    profile: _profile,
                    onRecordWeight: _openRecordWeight,
                  ),
                  const SizedBox(height: 14),
                  _WeightTrendCard(profile: _profile),
                  const SizedBox(height: 14),
                  _WeightNutritionMatrixCard(profile: _profile),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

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

String _formatWeight(double value) => value.toStringAsFixed(1);

class _PersonalOverviewCard extends StatelessWidget {
  const _PersonalOverviewCard({
    required this.profile,
    required this.email,
    required this.busy,
    required this.onLogout,
  });

  final HealthProfile profile;
  final String email;
  final bool busy;
  final VoidCallback onLogout;

  @override
  Widget build(BuildContext context) {
    return _ProfileCard(
      child: Row(
        children: [
          UserAvatar(email: email, size: 54),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  profile.name,
                  style: const TextStyle(
                    fontSize: 18,
                    fontWeight: FontWeight.w800,
                  ),
                ),
                const SizedBox(height: 4),
                Text(
                  '${profile.age} 岁 · ${_formatWeight(profile.currentWeightKg)} 公斤',
                  style: const TextStyle(
                    color: AsfalothColors.textSecondary,
                    fontSize: 12,
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  email,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    color: AsfalothColors.textSecondary,
                    fontSize: 11,
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(width: 8),
          OutlinedButton.icon(
            key: const Key('logout-button'),
            onPressed: busy ? null : onLogout,
            icon: const Icon(Icons.logout, size: 15),
            label: Text(busy ? '注销中...' : '注销'),
            style: OutlinedButton.styleFrom(
              minimumSize: const Size(0, 36),
              padding: const EdgeInsets.symmetric(horizontal: 10),
              foregroundColor: AsfalothColors.danger,
              side: BorderSide(
                color: AsfalothColors.danger.withValues(alpha: 0.4),
              ),
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(10),
              ),
              textStyle: const TextStyle(
                fontSize: 12,
                fontWeight: FontWeight.w600,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _WeightStatusCard extends StatelessWidget {
  const _WeightStatusCard({
    required this.profile,
    required this.onRecordWeight,
  });

  final HealthProfile profile;
  final VoidCallback onRecordWeight;

  @override
  Widget build(BuildContext context) {
    final targetMet = profile.remainingKg <= 0;
    final remainingText = targetMet
        ? '已达标'
        : '还差 ${_formatWeight(profile.remainingKg)} 公斤';
    final percent = (profile.progress * 100).round();
    return _ProfileCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Text(
            '体重管理',
            style: TextStyle(fontSize: 13, fontWeight: FontWeight.w700),
          ),
          const SizedBox(height: 10),
          Row(
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      crossAxisAlignment: CrossAxisAlignment.end,
                      children: [
                        Text(
                          _formatWeight(profile.currentWeightKg),
                          style: const TextStyle(
                            fontSize: 30,
                            fontWeight: FontWeight.w800,
                            height: 1,
                          ),
                        ),
                        const SizedBox(width: 4),
                        const Padding(
                          padding: EdgeInsets.only(bottom: 2),
                          child: Text(
                            '公斤',
                            style: TextStyle(
                              color: AsfalothColors.textSecondary,
                              fontSize: 12,
                            ),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 8),
                    Text(
                      '目标 ${_formatWeight(profile.targetWeightKg)} 公斤 · $remainingText',
                      style: const TextStyle(
                        color: AsfalothColors.textSecondary,
                        fontSize: 12,
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 12),
              SizedBox(
                width: 78,
                height: 78,
                child: Stack(
                  alignment: Alignment.center,
                  children: [
                    SizedBox(
                      width: 78,
                      height: 78,
                      child: CircularProgressIndicator(
                        value: profile.progress,
                        strokeWidth: 7,
                        backgroundColor: AsfalothColors.border,
                        valueColor: const AlwaysStoppedAnimation<Color>(
                          AsfalothColors.accent,
                        ),
                      ),
                    ),
                    Text(
                      '$percent%',
                      style: const TextStyle(
                        fontSize: 16,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 14),
          Row(
            children: [
              Expanded(
                child: Text(
                  '已减 ${_formatWeight(profile.lostKg)} 公斤',
                  style: const TextStyle(
                    color: AsfalothColors.textSecondary,
                    fontSize: 12,
                  ),
                ),
              ),
              OutlinedButton.icon(
                key: const Key('record-weight-button'),
                onPressed: onRecordWeight,
                icon: const Icon(Icons.edit_outlined, size: 15),
                label: const Text('记录体重'),
                style: OutlinedButton.styleFrom(
                  minimumSize: const Size(0, 36),
                  padding: const EdgeInsets.symmetric(horizontal: 12),
                  textStyle: const TextStyle(
                    fontSize: 12,
                    fontWeight: FontWeight.w600,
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

class _WeightTrendCard extends StatelessWidget {
  const _WeightTrendCard({required this.profile});

  final HealthProfile profile;

  @override
  Widget build(BuildContext context) {
    final history = profile.history;
    final change = history.length >= 2
        ? history.first - profile.currentWeightKg
        : 0.0;
    final changeText = change > 0
        ? '下降 ${_formatWeight(change)} 公斤'
        : change < 0
            ? '上升 ${_formatWeight(-change)} 公斤'
            : '持平';
    return _ProfileCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              const Expanded(
                child: Text(
                  '体重下降趋势',
                  style: TextStyle(fontSize: 13, fontWeight: FontWeight.w700),
                ),
              ),
              Text(
                '近 ${history.length} 次 · $changeText',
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
            child: CustomPaint(
              painter: WeightTrendPainter(
                history: history,
                targetWeight: profile.targetWeightKg,
              ),
              child: const SizedBox.expand(),
            ),
          ),
        ],
      ),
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
      return chart.bottom -
          (value - yMin) / (yMax - yMin) * chart.height;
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
        colors: [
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
    canvas.drawCircle(
      last,
      5,
      Paint()
        ..color = AsfalothColors.surface
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.5,
    );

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

class _WeightNutritionMatrixCard extends StatelessWidget {
  const _WeightNutritionMatrixCard({required this.profile});

  final HealthProfile profile;

  @override
  Widget build(BuildContext context) {
    final rows = <List<_MatrixValue>>[
      <_MatrixValue>[
        _MatrixValue(
          label: '体重指数 BMI',
          value: profile.bmi.toStringAsFixed(1),
          unit: profile.bmiLabel,
        ),
        const _MatrixValue(label: '基础代谢', value: '1540', unit: '千卡/天'),
      ],
      const <_MatrixValue>[
        _MatrixValue(label: '每日消耗', value: '2100', unit: '千卡/天'),
        _MatrixValue(label: '每日能量预算', value: '1700', unit: '千卡/天'),
      ],
      const <_MatrixValue>[
        _MatrixValue(label: '蛋白质目标', value: '100', unit: '克/天'),
        _MatrixValue(label: '碳水目标', value: '190', unit: '克/天'),
      ],
    ];
    return _ProfileCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            '体重与营养矩阵',
            style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w700),
          ),
          const SizedBox(height: 4),
          Text(
            '当前体重 ${_formatWeight(profile.currentWeightKg)} 公斤',
            style: const TextStyle(
              color: AsfalothColors.textSecondary,
              fontSize: 11,
            ),
          ),
          const SizedBox(height: 12),
          for (var i = 0; i < rows.length; i++) ...[
            if (i > 0) const SizedBox(height: 10),
            Row(
              children: [
                Expanded(child: _MatrixCell(item: rows[i][0])),
                const SizedBox(width: 10),
                Expanded(child: _MatrixCell(item: rows[i][1])),
              ],
            ),
          ],
          const SizedBox(height: 10),
          const Text(
            '非 BMI 数值为示例数据，待健康接口接入。',
            style: TextStyle(
              color: AsfalothColors.textSecondary,
              fontSize: 10.5,
            ),
          ),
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
        children: [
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
            children: [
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

class _RecordWeightSheet extends StatefulWidget {
  const _RecordWeightSheet({
    required this.initialWeight,
    this.previousWeight,
  });

  final double initialWeight;
  final double? previousWeight;

  @override
  State<_RecordWeightSheet> createState() => _RecordWeightSheetState();
}

class _RecordWeightSheetState extends State<_RecordWeightSheet> {
  late double _weight;

  @override
  void initState() {
    super.initState();
    _weight = widget.initialWeight.clamp(50.0, 120.0).toDouble();
  }

  @override
  Widget build(BuildContext context) {
    return SafeArea(
      child: Padding(
        padding: const EdgeInsets.fromLTRB(20, 20, 20, 24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              children: [
                const Expanded(
                  child: Text(
                    '记录体重',
                    style: TextStyle(
                      fontSize: 17,
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                ),
                IconButton(
                  tooltip: '关闭',
                  onPressed: () => Navigator.of(context).pop(),
                  icon: const Icon(Icons.close, size: 20),
                  color: AsfalothColors.textSecondary,
                ),
              ],
            ),
            const SizedBox(height: 8),
            Center(
              child: Row(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.end,
                children: [
                  Text(
                    _weight.toStringAsFixed(1),
                    style: const TextStyle(
                      fontSize: 36,
                      fontWeight: FontWeight.w800,
                      height: 1,
                    ),
                  ),
                  const SizedBox(width: 6),
                  const Padding(
                    padding: EdgeInsets.only(bottom: 3),
                    child: Text(
                      '公斤',
                      style: TextStyle(
                        color: AsfalothColors.textSecondary,
                        fontSize: 13,
                      ),
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 12),
            Slider(
              key: const Key('weight-slider'),
              value: _weight,
              min: 50,
              max: 120,
              divisions: 700,
              label: _weight.toStringAsFixed(1),
              onChanged: (value) {
                setState(() {
                  _weight = (value * 10).round() / 10;
                });
              },
            ),
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                const Text(
                  '50',
                  style: TextStyle(
                    color: AsfalothColors.textSecondary,
                    fontSize: 11,
                  ),
                ),
                Text(
                  widget.previousWeight == null
                      ? '上次：—'
                      : '上次：${widget.previousWeight!.toStringAsFixed(1)} 公斤',
                  style: const TextStyle(
                    color: AsfalothColors.textSecondary,
                    fontSize: 11,
                  ),
                ),
                const Text(
                  '120',
                  style: TextStyle(
                    color: AsfalothColors.textSecondary,
                    fontSize: 11,
                  ),
                ),
              ],
            ),
            const SizedBox(height: 16),
            FilledButton(
              key: const Key('save-weight-button'),
              onPressed: () => Navigator.of(context).pop(_weight),
              child: const Text('保存'),
            ),
          ],
        ),
      ),
    );
  }
}
