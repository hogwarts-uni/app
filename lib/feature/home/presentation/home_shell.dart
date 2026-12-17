import 'package:material_ui/material_ui.dart';

import '../../../core/designsystem/asfaloth_theme.dart';
import '../../auth/presentation/auth_page.dart';

class HomeShell extends StatefulWidget {
  const HomeShell({super.key});

  @override
  State<HomeShell> createState() => _HomeShellState();
}

class _HomeShellState extends State<HomeShell> {
  int _index = 0;

  static const _pages = <Widget>[
    _CapturePlaceholder(),
    _CommunityPlaceholder(),
    _HealthPlaceholder(),
    _ProfilePlaceholder(),
  ];

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: SafeArea(
        child: IndexedStack(index: _index, children: _pages),
      ),
      bottomNavigationBar: NavigationBar(
        selectedIndex: _index,
        onDestinationSelected: (value) => setState(() => _index = value),
        destinations: const [
          NavigationDestination(
            icon: Icon(Icons.camera_alt_outlined),
            selectedIcon: Icon(Icons.camera_alt),
            label: '拍摄',
          ),
          NavigationDestination(
            icon: Icon(Icons.explore_outlined),
            selectedIcon: Icon(Icons.explore),
            label: '发现',
          ),
          NavigationDestination(
            icon: Icon(Icons.monitor_heart_outlined),
            selectedIcon: Icon(Icons.monitor_heart),
            label: '健康',
          ),
          NavigationDestination(
            icon: Icon(Icons.person_outline),
            selectedIcon: Icon(Icons.person),
            label: '我的',
          ),
        ],
      ),
    );
  }
}

class _PageHeader extends StatelessWidget {
  const _PageHeader({required this.title, required this.subtitle});

  final String title;
  final String subtitle;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(20, 18, 20, 12),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            title,
            style: Theme.of(context).textTheme.headlineSmall?.copyWith(
              fontWeight: FontWeight.w800,
              letterSpacing: -0.3,
            ),
          ),
          const SizedBox(height: 4),
          Text(
            subtitle,
            style: const TextStyle(
              color: AsfalothColors.textSecondary,
              fontSize: 12,
              height: 1.5,
            ),
          ),
        ],
      ),
    );
  }
}

class _FeatureCard extends StatelessWidget {
  const _FeatureCard({
    required this.icon,
    required this.title,
    required this.description,
  });

  final IconData icon;
  final String title;
  final String description;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: AsfalothColors.surface,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: AsfalothColors.border),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Container(
            width: 36,
            height: 36,
            decoration: BoxDecoration(
              color: AsfalothColors.accent.withValues(alpha: 0.14),
              borderRadius: BorderRadius.circular(10),
            ),
            child: Icon(icon, color: AsfalothColors.accentSoft, size: 20),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  title,
                  style: const TextStyle(
                    fontWeight: FontWeight.w700,
                    fontSize: 13,
                  ),
                ),
                const SizedBox(height: 3),
                Text(
                  description,
                  style: const TextStyle(
                    color: AsfalothColors.textSecondary,
                    fontSize: 11.5,
                    height: 1.45,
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

class _CapturePlaceholder extends StatelessWidget {
  const _CapturePlaceholder();

  @override
  Widget build(BuildContext context) {
    return ListView(
      padding: EdgeInsets.zero,
      children: const [
        _PageHeader(
          title: '吃法',
          subtitle: '拍下食物，交给 AI 分析营养成分并自动记录。',
        ),
        Padding(
          padding: EdgeInsets.symmetric(horizontal: 20),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              _FeatureCard(
                icon: Icons.photo_camera_outlined,
                title: '拍摄食物照片',
                description: '相机 / 相册入口，后续接入图片上传与 LLM 营养分析。',
              ),
              SizedBox(height: 12),
              _MacroSummaryPlaceholder(),
              SizedBox(height: 12),
              _FeatureCard(
                icon: Icons.auto_awesome_outlined,
                title: '今日建议',
                description: 'AI 对话与营养建议入口，等待后端对话接口接入。',
              ),
            ],
          ),
        ),
      ],
    );
  }
}

class _MacroSummaryPlaceholder extends StatelessWidget {
  const _MacroSummaryPlaceholder();

  @override
  Widget build(BuildContext context) {
    const items = [
      ('热量', '--', 'kcal'),
      ('蛋白质', '--', 'g'),
      ('碳水', '--', 'g'),
      ('脂肪', '--', 'g'),
    ];

    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: AsfalothColors.surface,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: AsfalothColors.border),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Text(
            '今日营养概览',
            style: TextStyle(fontWeight: FontWeight.w700, fontSize: 13),
          ),
          const SizedBox(height: 12),
          Row(
            children: [
              for (final (label, value, unit) in items)
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        label,
                        style: const TextStyle(
                          color: AsfalothColors.textSecondary,
                          fontSize: 10,
                        ),
                      ),
                      const SizedBox(height: 2),
                      Text(
                        value,
                        style: const TextStyle(
                          fontSize: 18,
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                      Text(
                        unit,
                        style: const TextStyle(
                          color: AsfalothColors.textSecondary,
                          fontSize: 9,
                        ),
                      ),
                    ],
                  ),
                ),
            ],
          ),
        ],
      ),
    );
  }
}

class _CommunityPlaceholder extends StatelessWidget {
  const _CommunityPlaceholder();

  @override
  Widget build(BuildContext context) {
    return ListView(
      padding: EdgeInsets.zero,
      children: const [
        _PageHeader(
          title: '发现',
          subtitle: '浏览大家分享的食物照片与营养数据。',
        ),
        Padding(
          padding: EdgeInsets.symmetric(horizontal: 20),
          child: Column(
            children: [
              _FeatureCard(
                icon: Icons.dynamic_feed_outlined,
                title: '社区动态',
                description: '食物照片、营养摘要与点赞/评论将在这里展示。',
              ),
              SizedBox(height: 12),
              _FeatureCard(
                icon: Icons.groups_outlined,
                title: '我的队伍',
                description: '创建或加入队伍，和队友分享每日饮食进度。',
              ),
            ],
          ),
        ),
      ],
    );
  }
}

class _HealthPlaceholder extends StatelessWidget {
  const _HealthPlaceholder();

  @override
  Widget build(BuildContext context) {
    return ListView(
      padding: EdgeInsets.zero,
      children: const [
        _PageHeader(
          title: '健康',
          subtitle: '记录体重趋势，查看每日营养目标完成情况。',
        ),
        Padding(
          padding: EdgeInsets.symmetric(horizontal: 20),
          child: Column(
            children: [
              _FeatureCard(
                icon: Icons.scale_outlined,
                title: '体重记录',
                description: '体重曲线、变化趋势和目标区间。',
              ),
              SizedBox(height: 12),
              _FeatureCard(
                icon: Icons.flag_outlined,
                title: '每日目标',
                description: '热量与宏量营养素达标情况。',
              ),
            ],
          ),
        ),
      ],
    );
  }
}

class _ProfilePlaceholder extends StatelessWidget {
  const _ProfilePlaceholder();

  @override
  Widget build(BuildContext context) {
    return ListView(
      padding: EdgeInsets.zero,
      children: [
        const _PageHeader(
          title: '我的',
          subtitle: '登录后管理个人资料、健康档案与偏好设置。',
        ),
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 20),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              const _FeatureCard(
                icon: Icons.lock_outline,
                title: '账号登录 / 注册',
                description: '通过 Bearer token 访问后端受保护接口。',
              ),
              const SizedBox(height: 12),
              FilledButton(
                onPressed: () {
                  Navigator.of(context).push(
                    MaterialPageRoute<void>(
                      builder: (_) => const AuthPage(),
                    ),
                  );
                },
                child: const Text('登录 / 注册'),
              ),
            ],
          ),
        ),
      ],
    );
  }
}
