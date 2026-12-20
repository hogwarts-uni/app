import 'package:material_ui/material_ui.dart';

import '../../../core/designsystem/asfaloth_theme.dart';
import '../model/meal_group.dart';
import 'meal_day_widgets.dart';

/// 「查看全部日期」的返回值标记；返回 null 表示用户取消了选择。
final DateTime kAllDatesMarker = DateTime.utc(1970, 1, 1);

/// 从顶部往下滑出的日历。返回选中的某一天，或 [kAllDatesMarker]；null 表示取消。
Future<DateTime?> showDayCalendarSheet(
  BuildContext context, {
  required Map<DateTime, int> caloriesByDay,
  required int targetKcal,
  DateTime? initialMonth,
  DateTime? selectedDay,
  DateTime? today,
}) {
  return showGeneralDialog<DateTime?>(
    context: context,
    barrierDismissible: true,
    barrierLabel: '关闭日历',
    barrierColor: const Color(0xCC000000),
    transitionDuration: const Duration(milliseconds: 260),
    pageBuilder: (context, _, _) {
      return Align(
        alignment: Alignment.topCenter,
        child: _DayCalendarPanel(
          caloriesByDay: caloriesByDay,
          targetKcal: targetKcal,
          initialMonth: initialMonth,
          selectedDay: selectedDay,
          today: today ?? DateTime.now(),
        ),
      );
    },
    transitionBuilder: (context, animation, _, child) {
      final curved = CurvedAnimation(
        parent: animation,
        curve: Curves.easeOutCubic,
        reverseCurve: Curves.easeInCubic,
      );
      return SlideTransition(
        position: Tween<Offset>(
          begin: const Offset(0, -1),
          end: Offset.zero,
        ).animate(curved),
        child: child,
      );
    },
  );
}

class _DayCalendarPanel extends StatefulWidget {
  const _DayCalendarPanel({
    required this.caloriesByDay,
    required this.targetKcal,
    required this.today,
    this.initialMonth,
    this.selectedDay,
  });

  final Map<DateTime, int> caloriesByDay;
  final int targetKcal;
  final DateTime today;
  final DateTime? initialMonth;
  final DateTime? selectedDay;

  @override
  State<_DayCalendarPanel> createState() => _DayCalendarPanelState();
}

class _DayCalendarPanelState extends State<_DayCalendarPanel> {
  late DateTime _month;

  @override
  void initState() {
    super.initState();
    final base = widget.initialMonth ?? widget.today;
    _month = DateTime(base.year, base.month);
  }

  bool get _canGoNext {
    final next = DateTime(_month.year, _month.month + 1);
    final thisMonth = DateTime(widget.today.year, widget.today.month);
    return !next.isAfter(thisMonth);
  }

  void _shiftMonth(int delta) {
    setState(() {
      _month = DateTime(_month.year, _month.month + delta);
    });
  }

  @override
  Widget build(BuildContext context) {
    final firstDay = DateTime(_month.year, _month.month, 1);
    final daysInMonth = DateTime(_month.year, _month.month + 1, 0).day;
    final leading = (firstDay.weekday - 1) % 7;
    final cells = <Widget>[];
    for (var i = 0; i < leading; i += 1) {
      cells.add(const SizedBox.shrink());
    }
    for (var day = 1; day <= daysInMonth; day += 1) {
      final date = DateTime(_month.year, _month.month, day);
      final calories = widget.caloriesByDay[date];
      final isFuture = date.isAfter(localDateOnly(widget.today));
      cells.add(
        _DayCell(
          day: day,
          calories: calories,
          targetKcal: widget.targetKcal,
          selected: widget.selectedDay != null &&
              widget.selectedDay!.year == date.year &&
              widget.selectedDay!.month == date.month &&
              widget.selectedDay!.day == date.day,
          disabled: isFuture,
          onTap: isFuture ? null : () => Navigator.of(context).pop(date),
        ),
      );
    }

    return Material(
      color: AsfalothColors.surface,
      borderRadius: const BorderRadius.vertical(bottom: Radius.circular(24)),
      child: SafeArea(
        bottom: false,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(16, 12, 16, 12),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: <Widget>[
              Container(
                width: 36,
                height: 4,
                decoration: BoxDecoration(
                  color: AsfalothColors.border,
                  borderRadius: BorderRadius.circular(2),
                ),
              ),
              const SizedBox(height: 10),
              Row(
                children: <Widget>[
                  IconButton(
                    key: const Key('calendar-prev-month'),
                    onPressed: () => _shiftMonth(-1),
                    icon: const Icon(Icons.chevron_left_rounded),
                    color: AsfalothColors.textPrimary,
                  ),
                  Expanded(
                    child: Text(
                      '${_month.year} 年 ${_month.month} 月',
                      textAlign: TextAlign.center,
                      style: const TextStyle(
                        fontSize: 15,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                  ),
                  IconButton(
                    key: const Key('calendar-next-month'),
                    onPressed: _canGoNext ? () => _shiftMonth(1) : null,
                    icon: const Icon(Icons.chevron_right_rounded),
                    color: AsfalothColors.textPrimary,
                  ),
                ],
              ),
              const SizedBox(height: 2),
              Row(
                children: <Widget>[
                  for (final label in <String>['一', '二', '三', '四', '五', '六', '日'])
                    Expanded(
                      child: Center(
                        child: Text(
                          label,
                          style: const TextStyle(
                            color: AsfalothColors.textSecondary,
                            fontSize: 10.5,
                          ),
                        ),
                      ),
                    ),
                ],
              ),
              const SizedBox(height: 6),
              GridView.count(
                shrinkWrap: true,
                physics: const NeverScrollableScrollPhysics(),
                crossAxisCount: 7,
                childAspectRatio: 0.82,
                children: cells,
              ),
              const SizedBox(height: 6),
              Row(
                children: <Widget>[
                  const _Legend(),
                  const Spacer(),
                  TextButton(
                    key: const Key('calendar-show-all'),
                    onPressed: () =>
                        Navigator.of(context).pop(kAllDatesMarker),
                    child: const Text('查看全部日期'),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _DayCell extends StatelessWidget {
  const _DayCell({
    required this.day,
    required this.calories,
    required this.targetKcal,
    required this.selected,
    required this.disabled,
    required this.onTap,
  });

  final int day;
  final int? calories;
  final int targetKcal;
  final bool selected;
  final bool disabled;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final status = calories == null
        ? null
        : dayStatusFor(calories: calories!, target: targetKcal);
    return GestureDetector(
      onTap: onTap,
      behavior: HitTestBehavior.opaque,
      child: Padding(
        padding: const EdgeInsets.all(2),
        child: Container(
          decoration: BoxDecoration(
            color: selected
                ? AsfalothColors.accent.withValues(alpha: 0.16)
                : Colors.transparent,
            borderRadius: BorderRadius.circular(10),
            border: Border.all(
              color: selected
                  ? AsfalothColors.accent.withValues(alpha: 0.55)
                  : Colors.transparent,
            ),
          ),
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: <Widget>[
              Text(
                '$day',
                style: TextStyle(
                  fontSize: 12,
                  fontWeight: selected ? FontWeight.w800 : FontWeight.w500,
                  color: disabled
                      ? AsfalothColors.textSecondary.withValues(alpha: 0.35)
                      : AsfalothColors.textPrimary,
                ),
              ),
              const SizedBox(height: 2),
              SizedBox(
                height: 12,
                child: status == null
                    ? null
                    : DayStatusBadge(status: status, size: 11),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _Legend extends StatelessWidget {
  const _Legend();

  @override
  Widget build(BuildContext context) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: <Widget>[
        const DayStatusBadge(status: DayStatus.light, size: 12),
        const SizedBox(width: 3),
        const Text(
          '正常',
          style: TextStyle(color: AsfalothColors.textSecondary, fontSize: 9.5),
        ),
        const SizedBox(width: 8),
        const DayStatusBadge(status: DayStatus.slightlyOver, size: 12),
        const SizedBox(width: 3),
        const Text(
          '略超',
          style: TextStyle(color: AsfalothColors.textSecondary, fontSize: 9.5),
        ),
        const SizedBox(width: 8),
        const DayStatusBadge(status: DayStatus.wayOver, size: 12),
        const SizedBox(width: 3),
        const Text(
          '超太多',
          style: TextStyle(color: AsfalothColors.textSecondary, fontSize: 9.5),
        ),
      ],
    );
  }
}
