import 'package:material_ui/material_ui.dart';

import '../../../core/designsystem/asfaloth_theme.dart';
import '../../../core/designsystem/user_avatar.dart';
import '../../../core/widgets/placeholder_sheet.dart';
import '../../ai/presentation/ai_page.dart';
import '../../capture/presentation/capture_page.dart';

/// Placeholder until the auth session is wired into the app.
const String kPlaceholderUserEmail = 'linyi@asfaloth.app';

class HomeShell extends StatefulWidget {
  const HomeShell({
    super.key,
    this.userEmail = kPlaceholderUserEmail,
    this.consumedKcal = 820,
    this.targetKcal = 2000,
  });

  final String userEmail;
  final int consumedKcal;
  final int targetKcal;

  @override
  State<HomeShell> createState() => _HomeShellState();
}

class _HomeShellState extends State<HomeShell> {
  int _index = 0;

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: SafeArea(
        bottom: false,
        child: Column(
          children: [
            _AsfalothHeader(userEmail: widget.userEmail),
            Expanded(
              child: IndexedStack(
                index: _index,
                children: [
                  CapturePage(
                    consumedKcal: widget.consumedKcal,
                    targetKcal: widget.targetKcal,
                  ),
                  const AiPage(),
                ],
              ),
            ),
          ],
        ),
      ),
      bottomNavigationBar: NavigationBar(
        selectedIndex: _index,
        onDestinationSelected: (value) => setState(() => _index = value),
        destinations: const [
          NavigationDestination(
            icon: _EmojiTabIcon('📷'),
            selectedIcon: _EmojiTabIcon('📷'),
            label: '拍摄',
          ),
          NavigationDestination(
            icon: _EmojiTabIcon('⭐'),
            selectedIcon: _EmojiTabIcon('⭐'),
            label: 'AI',
          ),
        ],
      ),
    );
  }
}

class _EmojiTabIcon extends StatelessWidget {
  const _EmojiTabIcon(this.emoji);

  final String emoji;

  @override
  Widget build(BuildContext context) {
    return Text(emoji, style: const TextStyle(fontSize: 20, height: 1));
  }
}

class _AsfalothHeader extends StatelessWidget {
  const _AsfalothHeader({required this.userEmail});

  final String userEmail;

  void _showTeams(BuildContext context) {
    showPlaceholderSheet(
      context,
      icon: Icons.groups_outlined,
      title: '我的团队',
      message: '已加入的团队将在这里展示（团队功能后补）。',
    );
  }

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 6, 16, 8),
      child: SizedBox(
        height: 44,
        child: Stack(
          alignment: Alignment.center,
          children: [
            Align(
              alignment: Alignment.centerLeft,
              child: Tooltip(
                message: '我的团队',
                child: Material(
                  color: AsfalothColors.surface,
                  shape: const CircleBorder(
                    side: BorderSide(color: AsfalothColors.border),
                  ),
                  child: InkWell(
                    key: const Key('team-button'),
                    customBorder: const CircleBorder(),
                    onTap: () => _showTeams(context),
                    child: const SizedBox(
                      width: 38,
                      height: 38,
                      child: Icon(
                        Icons.groups_outlined,
                        size: 21,
                        color: AsfalothColors.textPrimary,
                      ),
                    ),
                  ),
                ),
              ),
            ),
            const Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Text('🍜', style: TextStyle(fontSize: 22, height: 1)),
                SizedBox(width: 6),
                Text(
                  '吃法',
                  style: TextStyle(
                    fontSize: 22,
                    fontWeight: FontWeight.w900,
                    letterSpacing: -0.5,
                    height: 1,
                  ),
                ),
              ],
            ),
            Align(
              alignment: Alignment.centerRight,
              child: UserAvatar(email: userEmail),
            ),
          ],
        ),
      ),
    );
  }
}
