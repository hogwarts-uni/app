import 'package:material_ui/material_ui.dart';

import '../../../core/auth/auth_scope.dart';
import '../../../core/designsystem/asfaloth_theme.dart';

class ProfileSettingsPage extends StatelessWidget {
  const ProfileSettingsPage({super.key});

  static Route<void> route() {
    return MaterialPageRoute<void>(builder: (_) => const ProfileSettingsPage());
  }

  void _showInfo(BuildContext context, String title, String body) {
    showDialog<void>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        backgroundColor: AsfalothColors.surface,
        title: Text(title),
        content: Text(
          body,
          style: const TextStyle(
            color: AsfalothColors.textSecondary,
            fontSize: 12.5,
            height: 1.6,
          ),
        ),
        actions: <Widget>[
          TextButton(
            onPressed: () => Navigator.of(dialogContext).pop(),
            child: const Text('知道了'),
          ),
        ],
      ),
    );
  }

  Future<void> _logout(BuildContext context) async {
    final auth = AuthScope.read(context);
    final navigator = Navigator.of(context);
    await auth.logout();
    if (context.mounted) {
      navigator.maybePop();
    }
  }

  Future<void> _deleteAccount(BuildContext context) async {
    final auth = AuthScope.read(context);
    final messenger = ScaffoldMessenger.of(context);
    final navigator = Navigator.of(context);
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        backgroundColor: AsfalothColors.surface,
        title: const Text('注销账号'),
        content: const Text(
          '注销会永久删除你的账号和全部饮食记录，无法恢复。想暂时离开请用「退出登录」。',
          style: TextStyle(
            color: AsfalothColors.textSecondary,
            fontSize: 12.5,
            height: 1.6,
          ),
        ),
        actions: <Widget>[
          TextButton(
            onPressed: () => Navigator.of(dialogContext).pop(false),
            child: const Text('再想想'),
          ),
          TextButton(
            onPressed: () => Navigator.of(dialogContext).pop(true),
            child: const Text(
              '确认注销',
              style: TextStyle(color: AsfalothColors.danger),
            ),
          ),
        ],
      ),
    );
    if (confirmed != true) {
      return;
    }
    await auth.logout();
    messenger
      ..hideCurrentSnackBar()
      ..showSnackBar(
        const SnackBar(content: Text('已在本机注销，服务端删除接口上线后会同步清理')),
      );
    if (context.mounted) {
      navigator.maybePop();
    }
  }

  @override
  Widget build(BuildContext context) {
    final auth = AuthScope.of(context);
    final email = auth.user?.email ?? '未登录';
    return Scaffold(
      key: const Key('profile-settings-page'),
      backgroundColor: AsfalothColors.background,
      body: SafeArea(
        child: Column(
          children: <Widget>[
            Padding(
              padding: const EdgeInsets.fromLTRB(8, 8, 8, 4),
              child: Row(
                children: <Widget>[
                  IconButton(
                    tooltip: '返回',
                    onPressed: () => Navigator.of(context).maybePop(),
                    icon: const Icon(Icons.arrow_back),
                    color: AsfalothColors.textPrimary,
                  ),
                  const Expanded(
                    child: Text(
                      '设置',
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
                padding: const EdgeInsets.fromLTRB(16, 8, 16, 32),
                children: <Widget>[
                  const _SectionTitle('账号'),
                  _SettingTile(
                    icon: Icons.alternate_email_rounded,
                    title: '登录邮箱',
                    value: email,
                  ),
                  _SettingTile(
                    icon: Icons.lock_outline_rounded,
                    title: '修改密码',
                    value: '即将开放',
                    onTap: () => _showInfo(
                      context,
                      '修改密码',
                      '服务端还没有提供改密接口，接口就绪后这里会直接可用。',
                    ),
                  ),
                  const SizedBox(height: 18),
                  const _SectionTitle('关于'),
                  _SettingTile(
                    icon: Icons.menu_book_outlined,
                    title: '产品功能说明',
                    onTap: () => _showInfo(
                      context,
                      '一口能做什么',
                      '拍下这一餐，一口帮你记住吃了什么、大概多少千卡，并把每天的摄入和你自己定的目标放在一起看。\n\n'
                      '· 拍摄页：轻点拍照，长按录一小段视频，左下角可以从相册补记没拍到的餐\n'
                      '· 我的三餐：按天、按餐次看自己的记录，日历上能一眼看出哪天吃超了\n'
                      '· 团队照片流：上滑查看健康小组里其他人的记录\n'
                      '· 我的：设置体重目标，一口会算出你每天该吃多少千卡',
                    ),
                  ),
                  _SettingTile(
                    icon: Icons.history_rounded,
                    title: '更新日志',
                    onTap: () => _showInfo(
                      context,
                      '更新日志',
                      '0.2.0\n'
                      '· 品牌更名为「一口」\n'
                      '· 拍摄页支持长按录制、相册多选补记\n'
                      '· 我的三餐支持日历筛选与餐次九宫格\n'
                      '· 新增体重管理与每日目标推算\n'
                      '· 团队升级为健康小组，支持退出与解散\n\n'
                      '0.1.0\n'
                      '· 首个内测版本',
                    ),
                  ),
                  const SizedBox(height: 18),
                  const _SectionTitle('账号操作'),
                  _SettingTile(
                    icon: Icons.logout_rounded,
                    title: '退出登录',
                    value: '保留账号和记录',
                    onTap: () => _logout(context),
                  ),
                  _SettingTile(
                    icon: Icons.person_remove_outlined,
                    title: '注销账号',
                    value: '永久删除',
                    danger: true,
                    onTap: () => _deleteAccount(context),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _SectionTitle extends StatelessWidget {
  const _SectionTitle(this.text);

  final String text;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(left: 4, bottom: 8),
      child: Text(
        text,
        style: const TextStyle(
          color: AsfalothColors.textSecondary,
          fontSize: 11,
          fontWeight: FontWeight.w700,
          letterSpacing: 0.6,
        ),
      ),
    );
  }
}

class _SettingTile extends StatelessWidget {
  const _SettingTile({
    required this.icon,
    required this.title,
    this.value,
    this.onTap,
    this.danger = false,
  });

  final IconData icon;
  final String title;
  final String? value;
  final VoidCallback? onTap;
  final bool danger;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: Material(
        color: AsfalothColors.surface,
        borderRadius: BorderRadius.circular(14),
        child: InkWell(
          borderRadius: BorderRadius.circular(14),
          onTap: onTap,
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 14),
            child: Row(
              children: <Widget>[
                Icon(
                  icon,
                  size: 18,
                  color: danger ? AsfalothColors.danger : AsfalothColors.textSecondary,
                ),
                const SizedBox(width: 12),
                Text(
                  title,
                  style: TextStyle(
                    fontSize: 13.5,
                    fontWeight: FontWeight.w600,
                    color: danger
                        ? AsfalothColors.danger
                        : AsfalothColors.textPrimary,
                  ),
                ),
                const Spacer(),
                if (value != null)
                  Text(
                    value!,
                    style: const TextStyle(
                      color: AsfalothColors.textSecondary,
                      fontSize: 11.5,
                    ),
                  ),
                if (onTap != null) ...<Widget>[
                  const SizedBox(width: 4),
                  const Icon(
                    Icons.chevron_right_rounded,
                    size: 18,
                    color: AsfalothColors.textSecondary,
                  ),
                ],
              ],
            ),
          ),
        ),
      ),
    );
  }
}
