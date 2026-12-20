import 'dart:async';

import 'package:material_ui/material_ui.dart';

import '../../../core/auth/auth_scope.dart';
import '../../../core/config/app_config.dart';
import '../../../core/designsystem/asfaloth_theme.dart';
import '../../../core/designsystem/user_avatar.dart';
import '../../../core/posts/post_api.dart';
import '../../../core/teams/team_api.dart';
import '../../capture/media/capture_media_source.dart';
import '../../ai/presentation/ai_page.dart';
import '../../auth/presentation/auth_page.dart';
import '../../capture/presentation/capture_page.dart';
import '../../feed/presentation/feed_page.dart';
import '../../profile/model/weight_plan.dart';
import '../../profile/presentation/profile_page.dart';
import '../../teams/presentation/team_page.dart';

class HomeShell extends StatefulWidget {
  const HomeShell({
    super.key,
    this.consumedKcal = 820,
    this.targetKcal = 2000,
    this.captureMediaSource,
    this.postApi,
    this.teamApi,
  });

  final int consumedKcal;
  final int targetKcal;
  final CaptureMediaSource? captureMediaSource;
  final PostApi? postApi;
  final TeamApi? teamApi;

  @override
  State<HomeShell> createState() => _HomeShellState();
}

class _HomeShellState extends State<HomeShell> {
  int _index = 0;

  @override
  void initState() {
    super.initState();
    WeightPlanStore.instance.plan.addListener(_handlePlanChanged);
    unawaited(WeightPlanStore.instance.load());
  }

  @override
  void dispose() {
    WeightPlanStore.instance.plan.removeListener(_handlePlanChanged);
    super.dispose();
  }

  void _handlePlanChanged() {
    if (mounted) {
      setState(() {});
    }
  }

  int get _effectiveTargetKcal =>
      WeightPlanStore.instance.plan.value?.dailyTargetKcal ?? widget.targetKcal;

  int _brandTapCount = 0;
  DateTime? _lastBrandTap;
  bool _showFeed = false;

  void _handleBrandTap() {
    final now = DateTime.now();
    final last = _lastBrandTap;
    if (last != null && now.difference(last) > const Duration(seconds: 2)) {
      _brandTapCount = 0;
    }
    _lastBrandTap = now;
    _brandTapCount += 1;
    if (_brandTapCount >= 5) {
      _brandTapCount = 0;
      _openDeveloperMode();
    }
  }

  Future<void> _openDeveloperMode() async {
    final auth = AuthScope.of(context);
    final messenger = ScaffoldMessenger.of(context);
    await showModalBottomSheet<void>(
      context: context,
      backgroundColor: AsfalothColors.surface,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (sheetContext) {
        return SafeArea(
          child: Padding(
            padding: const EdgeInsets.fromLTRB(20, 20, 20, 24),
            child: ValueListenableBuilder<ApiEnvironment>(
              valueListenable: AppConfig.environment,
              builder: (context, current, _) {
                return Column(
                  key: const Key('developer-sheet'),
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Container(
                          width: 36,
                          height: 36,
                          alignment: Alignment.center,
                          decoration: BoxDecoration(
                            color: AsfalothColors.accent.withValues(alpha: 0.14),
                            borderRadius: BorderRadius.circular(10),
                          ),
                          child: const Icon(
                            Icons.build_outlined,
                            color: AsfalothColors.accentSoft,
                            size: 20,
                          ),
                        ),
                        const SizedBox(width: 12),
                        const Expanded(
                          child: Text(
                            '开发者模式',
                            style: TextStyle(
                              fontSize: 17,
                              fontWeight: FontWeight.w800,
                            ),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 12),
                    const Text(
                      '选择 App 使用的 API Base URL',
                      style: TextStyle(
                        color: AsfalothColors.textSecondary,
                        fontSize: 12,
                      ),
                    ),
                    const SizedBox(height: 12),
                    for (final option in ApiEnvironment.values)
                      Padding(
                        padding: const EdgeInsets.only(bottom: 10),
                        child: _EnvironmentOption(
                          key: Key('env-${option.name}'),
                          option: option,
                          selected: option == current,
                          onTap: () {
                            final navigator = Navigator.of(sheetContext);
                            if (option != current) {
                              AppConfig.setEnvironment(option);
                              auth.clearSession();
                            }
                            navigator.pop();
                            messenger
                              ..hideCurrentSnackBar()
                              ..showSnackBar(
                                SnackBar(
                                  content: Text(
                                    'API 已切换为 ${option.label}: ${option.baseUrl}',
                                  ),
                                ),
                              );
                          },
                        ),
                      ),
                    const SizedBox(height: 2),
                    const Text(
                      '默认使用 Remote。切换环境会清空当前本地登录状态。',
                      style: TextStyle(
                        color: AsfalothColors.textSecondary,
                        fontSize: 11,
                        height: 1.4,
                      ),
                    ),
                  ],
                );
              },
            ),
          ),
        );
      },
    );
  }

  void _openTeams() {
    Navigator.of(context).push(TeamPage.route(teamApi: widget.teamApi));
  }

  void _openFeed() {
    if (_showFeed) {
      return;
    }
    setState(() => _showFeed = true);
  }

  void _closeFeed() {
    if (!_showFeed) {
      return;
    }
    setState(() => _showFeed = false);
  }

  @override
  Widget build(BuildContext context) {
    final auth = AuthScope.of(context);
    return Scaffold(
      body: SafeArea(
        bottom: false,
        child: Stack(
          fit: StackFit.expand,
          children: [
            Column(
              children: [
                _AsfalothHeader(
                  userEmail: auth.user?.email,
                  onBrandTap: _handleBrandTap,
                  onTeamTap: _openTeams,
                  onAccountTap: () {
                    Navigator.of(context).push(
                      auth.isAuthenticated
                          ? ProfilePage.route()
                          : AuthPage.route(),
                    );
                  },
                ),
                Expanded(
                  child: IndexedStack(
                    index: _index,
                    children: [
                      CapturePage(
                        consumedKcal: widget.consumedKcal,
                        targetKcal: _effectiveTargetKcal,
                        mediaSource: widget.captureMediaSource,
                        postApi: widget.postApi,
                        onOpenFeed: _openFeed,
                      ),
                      const AiPage(),
                    ],
                  ),
                ),
              ],
            ),
            Positioned.fill(
              child: ClipRect(
                child: AnimatedSwitcher(
                  duration: const Duration(milliseconds: 280),
                  switchInCurve: Curves.easeOutCubic,
                  switchOutCurve: Curves.easeInCubic,
                  transitionBuilder: (child, animation) {
                    return SlideTransition(
                      position: Tween<Offset>(
                        begin: const Offset(0, 1),
                        end: Offset.zero,
                      ).animate(animation),
                      child: child,
                    );
                  },
                  child: _showFeed
                      ? FeedPage(
                          key: const ValueKey<String>('feed-page-overlay'),
                          postApi: widget.postApi,
                          teamApi: widget.teamApi,
                          onClose: _closeFeed,
                          targetKcal: _effectiveTargetKcal,
                        )
                      : const SizedBox.shrink(
                          key: ValueKey<String>('feed-closed'),
                        ),
                ),
              ),
            ),
          ],
        ),
      ),
      bottomNavigationBar: NavigationBar(
        selectedIndex: _index,
        height: 58,
        labelBehavior: NavigationDestinationLabelBehavior.alwaysHide,
        onDestinationSelected: (value) => setState(() {
          _index = value;
          _showFeed = false;
        }),
        destinations: const [
          NavigationDestination(
            icon: Icon(Icons.camera_alt_rounded),
            selectedIcon: Icon(Icons.camera_alt_rounded),
            label: '拍摄',
          ),
          NavigationDestination(
            icon: _AiStarIcon(size: 22),
            selectedIcon: _AiStarIcon(size: 24),
            label: 'AI',
          ),
        ],
      ),
    );
  }
}

class _EnvironmentOption extends StatelessWidget {
  const _EnvironmentOption({
    super.key,
    required this.option,
    required this.selected,
    required this.onTap,
  });

  final ApiEnvironment option;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Material(
      color: selected
          ? AsfalothColors.accent.withValues(alpha: 0.12)
          : AsfalothColors.surfaceHigh,
      borderRadius: BorderRadius.circular(14),
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(14),
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(14),
            border: Border.all(
              color: selected ? AsfalothColors.accent : AsfalothColors.border,
            ),
          ),
          child: Row(
            children: [
              Icon(
                selected
                    ? Icons.radio_button_checked
                    : Icons.radio_button_unchecked,
                size: 20,
                color: selected
                    ? AsfalothColors.accentSoft
                    : AsfalothColors.textSecondary,
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      option.label,
                      style: TextStyle(
                        fontSize: 13,
                        fontWeight: selected ? FontWeight.w700 : FontWeight.w500,
                        color: selected
                            ? AsfalothColors.textPrimary
                            : AsfalothColors.textPrimary,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      option.baseUrl,
                      style: const TextStyle(
                        fontSize: 11,
                        color: AsfalothColors.textSecondary,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _AiStarIcon extends StatelessWidget {
  const _AiStarIcon({required this.size});

  final double size;

  @override
  Widget build(BuildContext context) {
    final color = IconTheme.of(context).color ?? AsfalothColors.textPrimary;
    return SizedBox(
      width: size,
      height: size,
      child: Stack(
        clipBehavior: Clip.none,
        children: <Widget>[
          Positioned(
            left: 0,
            bottom: 0,
            child: Icon(
              Icons.star_rounded,
              size: size * 0.84,
              color: color,
            ),
          ),
          Positioned(
            right: 0,
            top: 0,
            child: Icon(
              Icons.star_rounded,
              size: size * 0.48,
              color: color,
            ),
          ),
        ],
      ),
    );
  }
}

class _AsfalothHeader extends StatelessWidget {
  const _AsfalothHeader({
    required this.userEmail,
    required this.onBrandTap,
    required this.onTeamTap,
    required this.onAccountTap,
  });

  final String? userEmail;
  final VoidCallback onBrandTap;
  final VoidCallback onTeamTap;
  final VoidCallback onAccountTap;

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
                    onTap: onTeamTap,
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
            GestureDetector(
              key: const Key('brand-title'),
              behavior: HitTestBehavior.opaque,
              onTap: onBrandTap,
              child: const Padding(
                padding: EdgeInsets.symmetric(horizontal: 12, vertical: 4),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text('🍜', style: TextStyle(fontSize: 22, height: 1)),
                    SizedBox(width: 6),
                    Text(
                      '一口',
                      style: TextStyle(
                        fontSize: 22,
                        fontWeight: FontWeight.w900,
                        letterSpacing: -0.5,
                        height: 1,
                      ),
                    ),
                  ],
                ),
              ),
            ),
            Align(
              alignment: Alignment.centerRight,
              child: userEmail == null
                  ? Tooltip(
                      message: '登录 / 注册',
                      child: Material(
                        color: AsfalothColors.surface,
                        shape: const CircleBorder(
                          side: BorderSide(color: AsfalothColors.border),
                        ),
                        child: InkWell(
                          key: const Key('login-entry-button'),
                          customBorder: const CircleBorder(),
                          onTap: onAccountTap,
                          child: const SizedBox(
                            width: 38,
                            height: 38,
                            child: Icon(
                              Icons.person_outline,
                              size: 21,
                              color: AsfalothColors.textPrimary,
                            ),
                          ),
                        ),
                      ),
                    )
                  : Tooltip(
                      message: '我的',
                      child: Material(
                        color: const Color(0x00000000),
                        shape: const CircleBorder(),
                        child: InkWell(
                          key: const Key('profile-entry-button'),
                          customBorder: const CircleBorder(),
                          onTap: onAccountTap,
                          child: UserAvatar(email: userEmail!),
                        ),
                      ),
                    ),
            ),
          ],
        ),
      ),
    );
  }
}
