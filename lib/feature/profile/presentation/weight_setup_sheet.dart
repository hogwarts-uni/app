import 'package:material_ui/material_ui.dart';

import '../../../core/designsystem/asfaloth_theme.dart';
import '../model/weight_plan.dart';

/// 首次设置 / 调整目标：三段输入，实时预览每天该吃多少。
Future<WeightPlan?> showWeightSetupSheet(
  BuildContext context, {
  WeightPlan? initial,
}) {
  return showModalBottomSheet<WeightPlan>(
    context: context,
    isScrollControlled: true,
    backgroundColor: AsfalothColors.surface,
    shape: const RoundedRectangleBorder(
      borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
    ),
    builder: (_) => _WeightSetupSheet(initial: initial),
  );
}

class _WeightSetupSheet extends StatefulWidget {
  const _WeightSetupSheet({this.initial});

  final WeightPlan? initial;

  @override
  State<_WeightSetupSheet> createState() => _WeightSetupSheetState();
}

class _WeightSetupSheetState extends State<_WeightSetupSheet> {
  late final TextEditingController _current;
  late final TextEditingController _target;
  late final TextEditingController _weeks;
  late final TextEditingController _height;

  @override
  void initState() {
    super.initState();
    final plan = widget.initial;
    _current = TextEditingController(
      text: plan == null ? '' : plan.currentKg.toStringAsFixed(1),
    );
    _target = TextEditingController(
      text: plan == null ? '' : plan.targetKg.toStringAsFixed(1),
    );
    _weeks = TextEditingController(
      text: plan == null ? '12' : '${(plan.days / 7).round()}',
    );
    _height = TextEditingController(
      text: plan == null ? '170' : plan.heightCm.toStringAsFixed(0),
    );
  }

  @override
  void dispose() {
    _current.dispose();
    _target.dispose();
    _weeks.dispose();
    _height.dispose();
    super.dispose();
  }

  double? get _currentKg => double.tryParse(_current.text.trim());

  double? get _heightCm => double.tryParse(_height.text.trim());
  double? get _targetKg => double.tryParse(_target.text.trim());
  int? get _days {
    final weeks = int.tryParse(_weeks.text.trim());
    if (weeks == null || weeks <= 0) {
      return null;
    }
    return weeks * 7;
  }

  WeightPlan? _buildPlan() {
    final current = _currentKg;
    final target = _targetKg;
    final days = _days;
    if (current == null || target == null || days == null) {
      return null;
    }
    if (current <= 0 || target <= 0 || target >= current) {
      return null;
    }
    final height = _heightCm;
    if (height == null || height < 120 || height > 220) {
      return null;
    }
    return WeightPlan(
      currentKg: current,
      targetKg: target,
      days: days,
      startKg: widget.initial?.startKg ?? current,
      updatedAt: DateTime.now(),
      heightCm: height,
    );
  }

  void _submit() {
    final plan = _buildPlan();
    if (plan == null) {
      return;
    }
    Navigator.of(context).pop(plan);
  }

  @override
  Widget build(BuildContext context) {
    final plan = _buildPlan();
    final bottom = MediaQuery.viewInsetsOf(context).bottom;
    return Padding(
      padding: EdgeInsets.fromLTRB(18, 12, 18, 18 + bottom),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Center(
            child: Container(
              width: 38,
              height: 4,
              decoration: BoxDecoration(
                color: AsfalothColors.border,
                borderRadius: BorderRadius.circular(99),
              ),
            ),
          ),
          const SizedBox(height: 16),
          const Text(
            '先定一个小目标',
            style: TextStyle(fontSize: 18, fontWeight: FontWeight.w800),
          ),
          const SizedBox(height: 6),
          const Text(
            '填三个数，一口帮你算出每天该吃多少千卡。',
            style: TextStyle(
              color: AsfalothColors.textSecondary,
              fontSize: 11.5,
            ),
          ),
          const SizedBox(height: 18),
          _NumberField(
            label: '现在的体重',
            unit: '公斤',
            controller: _current,
            onChanged: (_) => setState(() {}),
          ),
          const SizedBox(height: 12),
          _NumberField(
            label: '想瘦到',
            unit: '公斤',
            controller: _target,
            onChanged: (_) => setState(() {}),
          ),
          const SizedBox(height: 12),
          _NumberField(
            label: '给自己多久',
            unit: '周',
            controller: _weeks,
            onChanged: (_) => setState(() {}),
          ),
          const SizedBox(height: 12),
          _NumberField(
            label: '身高',
            unit: '厘米',
            controller: _height,
            onChanged: (_) => setState(() {}),
          ),
          const SizedBox(height: 16),
          Container(
            width: double.infinity,
            padding: const EdgeInsets.all(14),
            decoration: BoxDecoration(
              color: AsfalothColors.surfaceHigh,
              borderRadius: BorderRadius.circular(16),
              border: Border.all(color: AsfalothColors.border),
            ),
            child: plan == null
                ? const Text(
                    '填完之后，这里会显示你每天的目标。',
                    style: TextStyle(
                      color: AsfalothColors.textSecondary,
                      fontSize: 11.5,
                    ),
                  )
                : Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: <Widget>[
                      Row(
                        crossAxisAlignment: CrossAxisAlignment.end,
                        children: <Widget>[
                          const Text(
                            '每天目标',
                            style: TextStyle(
                              color: AsfalothColors.textSecondary,
                              fontSize: 11.5,
                            ),
                          ),
                          const Spacer(),
                          Text(
                            '${plan.dailyTargetKcal}',
                            style: const TextStyle(
                              color: AsfalothColors.accentSoft,
                              fontSize: 22,
                              fontWeight: FontWeight.w800,
                            ),
                          ),
                          const SizedBox(width: 3),
                          const Text(
                            '千卡',
                            style: TextStyle(
                              color: AsfalothColors.textSecondary,
                              fontSize: 11,
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 6),
                      Text(
                        '要减 ${plan.remainingKg.toStringAsFixed(1)} 公斤，'
                        '按每周约 ${(plan.remainingKg * 7700 / plan.days * 7 / 7700).toStringAsFixed(2)} 公斤的节奏，'
                        '每天少摄入 ${plan.dailyDeficitKcal.round()} 千卡。',
                        style: const TextStyle(
                          color: AsfalothColors.textSecondary,
                          fontSize: 10.5,
                          height: 1.5,
                        ),
                      ),
                    ],
                  ),
          ),
          const SizedBox(height: 18),
          SizedBox(
            width: double.infinity,
            child: FilledButton(
              key: const Key('save-weight-plan'),
              onPressed: plan == null ? null : _submit,
              child: const Text('保存目标'),
            ),
          ),
        ],
      ),
    );
  }
}

class _NumberField extends StatelessWidget {
  const _NumberField({
    required this.label,
    required this.unit,
    required this.controller,
    required this.onChanged,
  });

  final String label;
  final String unit;
  final TextEditingController controller;
  final ValueChanged<String> onChanged;

  @override
  Widget build(BuildContext context) {
    return Row(
      children: <Widget>[
        Expanded(
          child: Text(
            label,
            style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w600),
          ),
        ),
        SizedBox(
          width: 108,
          child: TextField(
            key: Key('weight-field-$label'),
            controller: controller,
            keyboardType: const TextInputType.numberWithOptions(decimal: true),
            textAlign: TextAlign.right,
            onChanged: onChanged,
            style: const TextStyle(
              fontSize: 15,
              fontWeight: FontWeight.w700,
            ),
            decoration: InputDecoration(
              isDense: true,
              hintText: '0',
              suffixText: unit,
              suffixStyle: const TextStyle(
                color: AsfalothColors.textSecondary,
                fontSize: 11,
              ),
            ),
          ),
        ),
      ],
    );
  }
}
