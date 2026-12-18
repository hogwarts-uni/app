import 'package:material_ui/material_ui.dart';

import '../../../core/designsystem/asfaloth_theme.dart';
import '../../../core/widgets/placeholder_sheet.dart';
import '../../feed/presentation/feed_page.dart';

enum MealSlot {
  breakfast('早餐'),
  lunch('午餐'),
  dinner('晚餐'),
  snack('加餐');

  const MealSlot(this.label);

  final String label;
}

/// Capture tab: energy budget, camera viewfinder, meal picker, shutter, album.
class CapturePage extends StatefulWidget {
  const CapturePage({
    super.key,
    this.consumedKcal = 820,
    this.targetKcal = 2000,
  });

  final int consumedKcal;
  final int targetKcal;

  @override
  State<CapturePage> createState() => _CapturePageState();
}

class _CapturePageState extends State<CapturePage> {
  double _verticalDrag = 0;

  void _openFeed() {
    Navigator.of(context).push(FeedPage.route());
  }

  void _showRecords() {
    showPlaceholderSheet(
      context,
      icon: Icons.receipt_long_outlined,
      title: '我的饮食记录',
      message: '自己的饮食记录列表与详情将在这里展示（待实现）。',
    );
  }

  void _onShutter() {
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(
        const SnackBar(content: Text('拍摄与营养分析功能待接入')),
      );
  }

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      key: const Key('capture-page'),
      behavior: HitTestBehavior.opaque,
      onVerticalDragStart: (_) => _verticalDrag = 0,
      onVerticalDragUpdate: (details) => _verticalDrag += details.delta.dy,
      onVerticalDragEnd: (details) {
        final velocity = details.primaryVelocity ?? 0;
        if (_verticalDrag < -60 || velocity < -300) {
          _verticalDrag = 0;
          _openFeed();
        }
      },
      child: Column(
        children: [
          EnergyBudgetBar(
            consumedKcal: widget.consumedKcal,
            targetKcal: widget.targetKcal,
          ),
          Expanded(
            child: Padding(
              padding: const EdgeInsets.fromLTRB(16, 8, 16, 0),
              child: Center(
                child: AspectRatio(
                  key: const Key('camera-viewfinder'),
                  aspectRatio: 3 / 4,
                  child: const _CameraViewfinder(),
                ),
              ),
            ),
          ),
          const SizedBox(height: 8),
          const MealSelector(initialMeal: MealSlot.lunch),
          const SizedBox(height: 6),
          SizedBox(
            height: 92,
            child: Row(
              children: [
                Expanded(
                  child: Align(
                    alignment: Alignment.centerLeft,
                    child: Padding(
                      padding: const EdgeInsets.only(left: 24),
                      child: _PhotoStack(onTap: _showRecords),
                    ),
                  ),
                ),
                _ShutterButton(onTap: _onShutter),
                const Expanded(child: SizedBox.shrink()),
              ],
            ),
          ),
          const Padding(
            padding: EdgeInsets.only(bottom: 8),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Icon(
                  Icons.keyboard_arrow_up,
                  size: 16,
                  color: AsfalothColors.textSecondary,
                ),
                SizedBox(width: 2),
                Text(
                  '上滑查看团队照片流',
                  style: TextStyle(
                    color: AsfalothColors.textSecondary,
                    fontSize: 11,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class EnergyBudgetBar extends StatelessWidget {
  const EnergyBudgetBar({
    super.key,
    required this.consumedKcal,
    required this.targetKcal,
  });

  final int consumedKcal;
  final int targetKcal;

  @override
  Widget build(BuildContext context) {
    final remaining = targetKcal - consumedKcal;
    final isOver = remaining < 0;
    final ratio = targetKcal <= 0
        ? 0.0
        : (consumedKcal / targetKcal).clamp(0.0, 1.0).toDouble();
    final accent = isOver ? AsfalothColors.danger : AsfalothColors.accent;
    final remainingText = isOver
        ? '已超 ${-remaining} 千卡'
        : '还剩 $remaining 千卡';

    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 4, 16, 0),
      child: Container(
        padding: const EdgeInsets.fromLTRB(14, 12, 14, 12),
        decoration: BoxDecoration(
          color: AsfalothColors.surface,
          borderRadius: BorderRadius.circular(14),
          border: Border.all(color: AsfalothColors.border),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Expanded(
                  child: Text.rich(
                    TextSpan(
                      children: [
                        const TextSpan(
                          text: '🔥 今日摄入 ',
                          style: TextStyle(
                            color: AsfalothColors.textSecondary,
                            fontSize: 11.5,
                            fontWeight: FontWeight.w500,
                          ),
                        ),
                        TextSpan(
                          text: '$consumedKcal',
                          style: const TextStyle(
                            color: AsfalothColors.textPrimary,
                            fontSize: 17,
                            fontWeight: FontWeight.w800,
                          ),
                        ),
                        TextSpan(
                          text: ' / $targetKcal 千卡',
                          style: const TextStyle(
                            color: AsfalothColors.textSecondary,
                            fontSize: 11.5,
                            fontWeight: FontWeight.w500,
                          ),
                        ),
                      ],
                    ),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
                ),
                const SizedBox(width: 8),
                Text(
                  remainingText,
                  style: TextStyle(
                    color: accent,
                    fontSize: 11.5,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ],
            ),
            const SizedBox(height: 10),
            LayoutBuilder(
              builder: (context, constraints) {
                return Container(
                  height: 6,
                  decoration: BoxDecoration(
                    color: AsfalothColors.border,
                    borderRadius: BorderRadius.circular(99),
                  ),
                  alignment: Alignment.centerLeft,
                  child: Container(
                    width: constraints.maxWidth * ratio,
                    decoration: BoxDecoration(
                      color: accent,
                      borderRadius: BorderRadius.circular(99),
                    ),
                  ),
                );
              },
            ),
          ],
        ),
      ),
    );
  }
}

class _CameraViewfinder extends StatelessWidget {
  const _CameraViewfinder();

  @override
  Widget build(BuildContext context) {
    return Container(
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(24),
        border: Border.all(color: AsfalothColors.border),
        gradient: const LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [Color(0xFF24222B), Color(0xFF131317), Color(0xFF0A0A0D)],
        ),
      ),
      child: Stack(
        children: [
          const Positioned.fill(
            child: Padding(
              padding: EdgeInsets.all(16),
              child: CustomPaint(painter: _ViewfinderFramePainter()),
            ),
          ),
          Center(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: const [
                Icon(
                  Icons.camera_alt_outlined,
                  size: 42,
                  color: AsfalothColors.textSecondary,
                ),
                SizedBox(height: 10),
                Text(
                  '相机实时画面',
                  style: TextStyle(
                    color: AsfalothColors.textPrimary,
                    fontSize: 13,
                    fontWeight: FontWeight.w600,
                  ),
                ),
                SizedBox(height: 4),
                Text(
                  '3 : 4 · 相机预览待接入',
                  style: TextStyle(
                    color: AsfalothColors.textSecondary,
                    fontSize: 11,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _ViewfinderFramePainter extends CustomPainter {
  const _ViewfinderFramePainter();

  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()
      ..color = AsfalothColors.textPrimary.withValues(alpha: 0.55)
      ..strokeWidth = 2
      ..style = PaintingStyle.stroke
      ..strokeCap = StrokeCap.round;
    const corner = 20.0;
    final path = Path()
      ..moveTo(0, corner)
      ..lineTo(0, 0)
      ..lineTo(corner, 0)
      ..moveTo(size.width - corner, 0)
      ..lineTo(size.width, 0)
      ..lineTo(size.width, corner)
      ..moveTo(size.width, size.height - corner)
      ..lineTo(size.width, size.height)
      ..lineTo(size.width - corner, size.height)
      ..moveTo(corner, size.height)
      ..lineTo(0, size.height)
      ..lineTo(0, size.height - corner);
    canvas.drawPath(path, paint);
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}

class MealSelector extends StatefulWidget {
  const MealSelector({
    super.key,
    this.initialMeal = MealSlot.lunch,
    this.onChanged,
  });

  final MealSlot initialMeal;
  final ValueChanged<MealSlot>? onChanged;

  @override
  State<MealSelector> createState() => _MealSelectorState();
}

class _MealSelectorState extends State<MealSelector> {
  late final PageController _controller;
  late int _index;

  @override
  void initState() {
    super.initState();
    _index = widget.initialMeal.index;
    _controller = PageController(
      viewportFraction: 0.34,
      initialPage: _index,
    );
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  void _select(int index) {
    if (index == _index) {
      return;
    }
    setState(() => _index = index);
    widget.onChanged?.call(MealSlot.values[index]);
  }

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      height: 42,
      child: PageView.builder(
        controller: _controller,
        itemCount: MealSlot.values.length,
        onPageChanged: _select,
        itemBuilder: (context, index) {
          final meal = MealSlot.values[index];
          final selected = index == _index;
          return Center(
            child: Semantics(
              selected: selected,
              button: true,
              label: meal.label,
              child: GestureDetector(
                onTap: () {
                  _controller.animateToPage(
                    index,
                    duration: const Duration(milliseconds: 220),
                    curve: Curves.easeOutCubic,
                  );
                },
                child: AnimatedContainer(
                  duration: const Duration(milliseconds: 180),
                  padding: const EdgeInsets.symmetric(
                    horizontal: 18,
                    vertical: 8,
                  ),
                  decoration: BoxDecoration(
                    color: selected
                        ? AsfalothColors.accent.withValues(alpha: 0.14)
                        : const Color(0x00000000),
                    borderRadius: BorderRadius.circular(999),
                    border: Border.all(
                      color: selected
                          ? AsfalothColors.accent.withValues(alpha: 0.45)
                          : const Color(0x00000000),
                    ),
                  ),
                  child: Text(
                    meal.label,
                    style: TextStyle(
                      color: selected
                          ? AsfalothColors.accentSoft
                          : AsfalothColors.textSecondary,
                      fontSize: selected ? 14 : 13,
                      fontWeight: selected ? FontWeight.w700 : FontWeight.w500,
                    ),
                  ),
                ),
              ),
            ),
          );
        },
      ),
    );
  }
}

class _PhotoStack extends StatelessWidget {
  const _PhotoStack({required this.onTap});

  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      button: true,
      label: '我的饮食记录',
      child: GestureDetector(
        key: const Key('photo-stack'),
        onTap: onTap,
        behavior: HitTestBehavior.opaque,
        child: SizedBox(
          width: 62,
          height: 62,
          child: Stack(
            alignment: Alignment.center,
            children: [
              Transform.rotate(
                angle: -0.16,
                child: Container(
                  width: 52,
                  height: 52,
                  decoration: BoxDecoration(
                    color: AsfalothColors.surfaceHigh,
                    borderRadius: BorderRadius.circular(12),
                    border: Border.all(color: AsfalothColors.border),
                  ),
                ),
              ),
              Transform.rotate(
                angle: 0.1,
                child: Container(
                  width: 52,
                  height: 52,
                  decoration: BoxDecoration(
                    color: AsfalothColors.surface,
                    borderRadius: BorderRadius.circular(12),
                    border: Border.all(color: AsfalothColors.border),
                  ),
                ),
              ),
              Container(
                width: 54,
                height: 54,
                alignment: Alignment.center,
                decoration: BoxDecoration(
                  borderRadius: BorderRadius.circular(12),
                  gradient: const LinearGradient(
                    begin: Alignment.topLeft,
                    end: Alignment.bottomRight,
                    colors: [Color(0xFF3A2A22), Color(0xFF1C1C24)],
                  ),
                  border: Border.all(
                    color: AsfalothColors.textPrimary.withValues(alpha: 0.25),
                  ),
                ),
                child: const Icon(
                  Icons.restaurant,
                  size: 22,
                  color: AsfalothColors.accentSoft,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _ShutterButton extends StatelessWidget {
  const _ShutterButton({required this.onTap});

  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      button: true,
      label: '拍摄',
      child: GestureDetector(
        key: const Key('shutter-button'),
        onTap: onTap,
        child: Container(
          width: 78,
          height: 78,
          padding: const EdgeInsets.all(5),
          decoration: BoxDecoration(
            shape: BoxShape.circle,
            gradient: const LinearGradient(
              begin: Alignment.topLeft,
              end: Alignment.bottomRight,
              colors: [AsfalothColors.accentSoft, AsfalothColors.accent],
            ),
            boxShadow: [
              BoxShadow(
                color: AsfalothColors.accent.withValues(alpha: 0.3),
                blurRadius: 22,
                spreadRadius: 1,
              ),
            ],
          ),
          child: Container(
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              color: AsfalothColors.textPrimary,
              border: Border.all(color: AsfalothColors.background, width: 3),
            ),
          ),
        ),
      ),
    );
  }
}
