import 'package:material_ui/material_ui.dart';

import '../../../core/designsystem/asfaloth_theme.dart';

/// Placeholder destination for the team photo stream.
///
/// The real feed will show all members' photos ordered by time.
class FeedPage extends StatelessWidget {
  const FeedPage({super.key});

  static Route<void> route() {
    return MaterialPageRoute<void>(builder: (_) => const FeedPage());
  }

  @override
  Widget build(BuildContext context) {
    double dragDistance = 0;
    return Scaffold(
      backgroundColor: AsfalothColors.background,
      body: SafeArea(
        child: GestureDetector(
          behavior: HitTestBehavior.opaque,
          onVerticalDragStart: (_) => dragDistance = 0,
          onVerticalDragUpdate: (details) => dragDistance += details.delta.dy,
          onVerticalDragEnd: (details) {
            final velocity = details.primaryVelocity ?? 0;
            if (dragDistance > 60 || velocity > 300) {
              Navigator.of(context).maybePop();
            }
          },
          child: Column(
            children: [
              Padding(
                padding: const EdgeInsets.fromLTRB(12, 8, 12, 8),
                child: Row(
                  children: [
                    IconButton(
                      key: const Key('feed-close'),
                      tooltip: '返回拍摄',
                      onPressed: () => Navigator.of(context).maybePop(),
                      icon: const Icon(Icons.keyboard_arrow_down),
                      color: AsfalothColors.textPrimary,
                    ),
                    const Expanded(
                      child: Text(
                        '照片流',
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
                child: Center(
                  child: Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 32),
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Container(
                          width: 72,
                          height: 72,
                          alignment: Alignment.center,
                          decoration: BoxDecoration(
                            color: AsfalothColors.surface,
                            shape: BoxShape.circle,
                            border: Border.all(color: AsfalothColors.border),
                          ),
                          child: const Icon(
                            Icons.groups_outlined,
                            size: 34,
                            color: AsfalothColors.accentSoft,
                          ),
                        ),
                        const SizedBox(height: 18),
                        const Text(
                          '团队照片流',
                          style: TextStyle(
                            fontSize: 18,
                            fontWeight: FontWeight.w800,
                          ),
                        ),
                        const SizedBox(height: 8),
                        const Text(
                          '团队成员拍摄的食物照片将按时间排序展示在这里（待实现）。',
                          textAlign: TextAlign.center,
                          style: TextStyle(
                            color: AsfalothColors.textSecondary,
                            fontSize: 12.5,
                            height: 1.5,
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
