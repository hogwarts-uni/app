import 'package:material_ui/material_ui.dart';

import '../../../core/designsystem/asfaloth_theme.dart';

/// Placeholder for the future AI nutrition assistant conversation.
class AiPage extends StatelessWidget {
  const AiPage({super.key});

  @override
  Widget build(BuildContext context) {
    return Center(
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
              child: const Text('⭐', style: TextStyle(fontSize: 32)),
            ),
            const SizedBox(height: 18),
            const Text(
              'AI 营养助手',
              style: TextStyle(fontSize: 18, fontWeight: FontWeight.w800),
            ),
            const SizedBox(height: 8),
            const Text(
              '通过与 AI 对话获取基于饮食记录的营养建议（待实现）。',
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
    );
  }
}
