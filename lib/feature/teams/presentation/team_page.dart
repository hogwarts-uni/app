import 'dart:async';

import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';
import 'package:share_plus/share_plus.dart';

import '../../../core/auth/auth_controller.dart';
import '../../../core/auth/auth_scope.dart';
import '../../../core/designsystem/asfaloth_theme.dart';
import '../../../core/network/api_exception.dart';
import '../../../core/teams/team_api.dart';
import '../../../core/teams/team_models.dart';
import '../../auth/presentation/auth_page.dart';

Color _parseHexColor(String hex) {
  final normalized = hex.replaceFirst('#', '').trim();
  if (normalized.length == 6) {
    final value = int.tryParse('FF$normalized', radix: 16);
    if (value != null) {
      return Color(value);
    }
  }
  return AsfalothColors.accent;
}

class TeamPage extends StatefulWidget {
  const TeamPage({super.key, this.teamApi});

  final TeamApi? teamApi;

  static Route<void> route({TeamApi? teamApi}) {
    return MaterialPageRoute<void>(
      builder: (_) => TeamPage(teamApi: teamApi),
    );
  }

  @override
  State<TeamPage> createState() => _TeamPageState();
}

class _TeamPageState extends State<TeamPage> {
  late final TeamApi _api;
  late final bool _ownsApi;
  AuthController? _auth;
  String? _loadedToken;
  bool _initialized = false;
  List<Team> _teams = const <Team>[];
  bool _loading = false;
  String? _error;

  @override
  void initState() {
    super.initState();
    if (widget.teamApi != null) {
      _api = widget.teamApi!;
      _ownsApi = false;
    } else {
      _api = TeamApi();
      _ownsApi = true;
    }
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final auth = AuthScope.read(context);
    if (!identical(auth, _auth)) {
      _auth?.removeListener(_handleAuthChanged);
      _auth = auth;
      _auth!.addListener(_handleAuthChanged);
    }
    _syncAuth();
  }

  @override
  void dispose() {
    _auth?.removeListener(_handleAuthChanged);
    if (_ownsApi) {
      _api.close();
    }
    super.dispose();
  }

  void _handleAuthChanged() {
    _syncAuth();
  }

  void _syncAuth() {
    final token = _auth?.token;
    if (_initialized && token == _loadedToken) {
      return;
    }
    _initialized = true;
    _loadedToken = token;
    if (token == null) {
      if (mounted) {
        setState(() {
          _teams = const <Team>[];
          _loading = false;
          _error = null;
        });
      }
      return;
    }
    if (mounted) {
      unawaited(_loadTeams());
    }
  }

  Future<void> _loadTeams() async {
    final token = _loadedToken;
    if (token == null) {
      return;
    }
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final teams = await _api.listTeams(token: token);
      if (!mounted || _loadedToken != token) {
        return;
      }
      setState(() {
        _teams = teams;
        _loading = false;
      });
    } on ApiException catch (error) {
      if (!mounted || _loadedToken != token) {
        return;
      }
      if (error.statusCode == 401) {
        _auth?.clearSession();
      }
      setState(() {
        _error = error.displayMessage;
        _loading = false;
      });
    } on Object {
      if (!mounted || _loadedToken != token) {
        return;
      }
      setState(() {
        _error = '加载团队失败，请检查网络或稍后重试';
        _loading = false;
      });
    }
  }

  void _replaceTeam(Team team) {
    if (!mounted) {
      return;
    }
    final index = _teams.indexWhere((item) => item.id == team.id);
    setState(() {
      if (index < 0) {
        _teams = <Team>[team, ..._teams];
      } else {
        final next = <Team>[..._teams];
        next[index] = team;
        _teams = next;
      }
    });
  }

  void _upsertTeam(Team team) {
    if (!mounted) {
      return;
    }
    setState(() {
      _teams = <Team>[
        team,
        ..._teams.where((item) => item.id != team.id),
      ];
    });
  }

  void _showSnack(String message) {
    if (!mounted) {
      return;
    }
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(SnackBar(content: Text(message)));
  }

  Future<void> _openJoinSheet() async {
    final token = _loadedToken;
    if (token == null) {
      _showSnack('请先登录后加入团队');
      return;
    }
    final team = await showModalBottomSheet<Team>(
      context: context,
      isScrollControlled: true,
      backgroundColor: AsfalothColors.surface,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (_) => _JoinTeamSheet(
        onSubmit: (inviteCode) =>
            _api.joinTeam(token: token, inviteCode: inviteCode),
        onUnauthorized: () => _auth?.clearSession(),
      ),
    );
    if (team != null && mounted) {
      _upsertTeam(team);
      _showSnack('已加入「${team.name}」');
    }
  }

  Future<void> _openCreateSheet() async {
    final token = _loadedToken;
    if (token == null) {
      _showSnack('请先登录后创建团队');
      return;
    }
    final team = await showModalBottomSheet<Team>(
      context: context,
      isScrollControlled: true,
      backgroundColor: AsfalothColors.surface,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (_) => _CreateTeamSheet(
        onSubmit: (name) => _api.createTeam(token: token, name: name),
        onUnauthorized: () => _auth?.clearSession(),
      ),
    );
    if (team != null && mounted) {
      _upsertTeam(team);
      _showSnack('已创建「${team.name}」');
    }
  }

  Future<void> _openTeamDetail(Team team) async {
    final token = _loadedToken;
    if (token == null) {
      _showSnack('请先登录后查看团队');
      return;
    }
    final action = await showModalBottomSheet<String>(
      context: context,
      isScrollControlled: true,
      backgroundColor: AsfalothColors.surface,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (_) => _TeamDetailSheet(
        team: team,
        onRegenerate: team.isFounder
            ? () async {
                final updated = await _api.regenerateInviteCode(
                  token: token,
                  teamId: team.id,
                );
                _replaceTeam(updated);
                return updated;
              }
            : null,
        onUnauthorized: () => _auth?.clearSession(),
      ),
    );
    if (!mounted || action == null) {
      return;
    }
    setState(() {
      _teams = _teams.where((item) => item.id != team.id).toList();
    });
    _showSnack(
      action == 'dissolve'
          ? '已解散「${team.name}」，服务端删除接口上线后会同步'
          : '已退出「${team.name}」，服务端接口上线后会同步',
    );
  }

  Widget _buildBody() {
    if (_loadedToken == null) {
      return Center(
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 32),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: <Widget>[
              Container(
                width: 64,
                height: 64,
                alignment: Alignment.center,
                decoration: BoxDecoration(
                  color: AsfalothColors.surface,
                  shape: BoxShape.circle,
                  border: Border.all(color: AsfalothColors.border),
                ),
                child: const Icon(
                  Icons.groups_outlined,
                  color: AsfalothColors.accentSoft,
                  size: 30,
                ),
              ),
              const SizedBox(height: 16),
              const Text(
                '登录后查看我的团队',
                style: TextStyle(fontSize: 16, fontWeight: FontWeight.w800),
              ),
              const SizedBox(height: 6),
              const Text(
                '创建团队或输入邀请码加入团队，和成员一起记录饮食。',
                textAlign: TextAlign.center,
                style: TextStyle(
                  color: AsfalothColors.textSecondary,
                  fontSize: 12,
                  height: 1.5,
                ),
              ),
              const SizedBox(height: 14),
              FilledButton(
                key: const Key('team-login-button'),
                onPressed: () => Navigator.of(context).push(AuthPage.route()),
                child: const Text('去登录'),
              ),
            ],
          ),
        ),
      );
    }
    if (_loading && _teams.isEmpty) {
      return const Center(
        child: SizedBox(
          width: 28,
          height: 28,
          child: CircularProgressIndicator(strokeWidth: 2.6),
        ),
      );
    }
    if (_error != null && _teams.isEmpty) {
      return Center(
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 28),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: <Widget>[
              Text(
                _error!,
                textAlign: TextAlign.center,
                style: const TextStyle(
                  color: AsfalothColors.textSecondary,
                  fontSize: 12.5,
                  height: 1.5,
                ),
              ),
              const SizedBox(height: 12),
              FilledButton(
                key: const Key('team-retry'),
                onPressed: () => unawaited(_loadTeams()),
                child: const Text('重试'),
              ),
            ],
          ),
        ),
      );
    }

    return ListView(
      key: const Key('team-list'),
      padding: const EdgeInsets.fromLTRB(16, 8, 16, 24),
      children: <Widget>[
        if (_error != null)
          Padding(
            padding: const EdgeInsets.only(bottom: 10),
            child: Container(
              padding: const EdgeInsets.all(10),
              decoration: BoxDecoration(
                color: AsfalothColors.danger.withValues(alpha: 0.12),
                borderRadius: BorderRadius.circular(12),
                border: Border.all(
                  color: AsfalothColors.danger.withValues(alpha: 0.35),
                ),
              ),
              child: Text(
                _error!,
                style: const TextStyle(
                  color: AsfalothColors.danger,
                  fontSize: 11.5,
                ),
              ),
            ),
          ),
        if (_teams.isEmpty)
          const Padding(
            padding: EdgeInsets.fromLTRB(4, 12, 4, 16),
            child: Text(
              '还没有加入团队，创建或输入邀请码加入一个吧。',
              style: TextStyle(
                color: AsfalothColors.textSecondary,
                fontSize: 12,
              ),
            ),
          ),
        for (final team in _teams)
          Padding(
            padding: const EdgeInsets.only(bottom: 10),
            child: _TeamItemCard(
              key: Key('team-item-${team.id}'),
              team: team,
              onTap: () => unawaited(_openTeamDetail(team)),
            ),
          ),
        _CreateTeamEntry(
          key: const Key('create-team-entry'),
          onTap: () => unawaited(_openCreateSheet()),
        ),
      ],
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      key: const Key('team-page'),
      backgroundColor: AsfalothColors.background,
      body: SafeArea(
        child: Column(
          children: <Widget>[
            Padding(
              padding: const EdgeInsets.fromLTRB(8, 8, 8, 4),
              child: Row(
                children: <Widget>[
                  IconButton(
                    key: const Key('team-back'),
                    tooltip: '返回',
                    onPressed: () => Navigator.of(context).maybePop(),
                    icon: const Icon(Icons.arrow_back),
                    color: AsfalothColors.textPrimary,
                  ),
                  const Expanded(
                    child: Text(
                      '健康小组',
                      textAlign: TextAlign.center,
                      style: TextStyle(
                        fontSize: 17,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                  ),
                  IconButton(
                    key: const Key('team-invite-code-button'),
                    tooltip: '填写邀请码',
                    onPressed: () => unawaited(_openJoinSheet()),
                    icon: const Icon(
                      Icons.confirmation_number,
                      color: AsfalothColors.textPrimary,
                    ),
                  ),
                ],
              ),
            ),
            Expanded(child: _buildBody()),
          ],
        ),
      ),
    );
  }
}

class _MemberAvatar extends StatelessWidget {
  const _MemberAvatar({
    required this.member,
    required this.size,
    this.bordered = false,
  });

  final TeamMember member;
  final double size;
  final bool bordered;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      label: '成员 ${member.avatar.initial}',
      child: Container(
        width: size,
        height: size,
        alignment: Alignment.center,
        decoration: BoxDecoration(
          color: _parseHexColor(member.avatar.bgColor),
          shape: BoxShape.circle,
          border: bordered
              ? Border.all(color: AsfalothColors.surface, width: 2)
              : null,
        ),
        child: Text(
          member.avatar.initial,
          style: TextStyle(
            color: const Color(0xFF000000),
            fontSize: size * 0.42,
            fontWeight: FontWeight.w700,
            height: 1,
          ),
        ),
      ),
    );
  }
}

class _AvatarStack extends StatelessWidget {
  const _AvatarStack({required this.members});

  final List<TeamMember> members;

  @override
  Widget build(BuildContext context) {
    if (members.isEmpty) {
      return const SizedBox.shrink();
    }
    const double size = 34;
    const double step = 23;
    const int maxVisible = 5;
    final visible = members.take(maxVisible).toList();
    final extra = members.length - visible.length;
    final width = step * (visible.length - 1) + size + (extra > 0 ? 30 : 0);
    return SizedBox(
      width: width,
      height: size,
      child: Stack(
        clipBehavior: Clip.none,
        children: <Widget>[
          for (var index = 0; index < visible.length; index += 1)
            Positioned(
              left: index * step,
              top: 0,
              child: _MemberAvatar(
                member: visible[index],
                size: size,
                bordered: true,
              ),
            ),
          if (extra > 0)
            Positioned(
              left: visible.length * step + 2,
              top: 7,
              child: Text(
                '+$extra',
                style: const TextStyle(
                  color: AsfalothColors.textSecondary,
                  fontSize: 10.5,
                  fontWeight: FontWeight.w700,
                ),
              ),
            ),
        ],
      ),
    );
  }
}

class _TeamItemCard extends StatelessWidget {
  const _TeamItemCard({
    super.key,
    required this.team,
    required this.onTap,
  });

  final Team team;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      button: true,
      label: '团队 ${team.name}',
      child: Material(
        color: AsfalothColors.surface,
        borderRadius: BorderRadius.circular(18),
        child: InkWell(
          onTap: onTap,
          borderRadius: BorderRadius.circular(18),
          child: Container(
            height: 84,
            padding: const EdgeInsets.symmetric(horizontal: 16),
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(18),
              border: Border.all(color: AsfalothColors.border),
            ),
            child: Row(
              children: <Widget>[
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: <Widget>[
                      Row(
                        children: <Widget>[
                          Flexible(
                            child: Text(
                              team.name,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: const TextStyle(
                                fontSize: 15.5,
                                fontWeight: FontWeight.w800,
                              ),
                            ),
                          ),
                          const SizedBox(width: 6),
                          _TeamRoleBadge(isFounder: team.isFounder),
                        ],
                      ),
                      const SizedBox(height: 4),
                      Text(
                        '${team.members.length} 位成员',
                        style: const TextStyle(
                          color: AsfalothColors.textSecondary,
                          fontSize: 10.5,
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(width: 12),
                _AvatarStack(members: team.members),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _TeamRoleBadge extends StatelessWidget {
  const _TeamRoleBadge({required this.isFounder});

  final bool isFounder;

  @override
  Widget build(BuildContext context) {
    final color = isFounder ? AsfalothColors.accentSoft : AsfalothColors.textSecondary;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.12),
        borderRadius: BorderRadius.circular(6),
        border: Border.all(color: color.withValues(alpha: 0.35)),
      ),
      child: Text(
        isFounder ? '我创建的' : '我加入的',
        style: TextStyle(
          color: color,
          fontSize: 9,
          fontWeight: FontWeight.w700,
        ),
      ),
    );
  }
}

class _CreateTeamEntry extends StatelessWidget {
  const _CreateTeamEntry({super.key, required this.onTap});

  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      button: true,
      label: '创建团队',
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: onTap,
        child: CustomPaint(
          foregroundPainter: _DashedBorderPainter(
            color: AsfalothColors.textSecondary.withValues(alpha: 0.6),
            radius: 18,
          ),
          child: Container(
            height: 84,
            alignment: Alignment.center,
            decoration: BoxDecoration(
              color: AsfalothColors.surface.withValues(alpha: 0.45),
              borderRadius: BorderRadius.circular(18),
            ),
            child: const Row(
              mainAxisSize: MainAxisSize.min,
              children: <Widget>[
                Icon(
                  Icons.add_rounded,
                  size: 20,
                  color: AsfalothColors.accentSoft,
                ),
                SizedBox(width: 6),
                Text(
                  '创建团队',
                  style: TextStyle(
                    color: AsfalothColors.accentSoft,
                    fontSize: 13.5,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _DashedBorderPainter extends CustomPainter {
  const _DashedBorderPainter({required this.color, required this.radius});

  static const double _dashLength = 5;
  static const double _gapLength = 3.5;
  static const double _strokeWidth = 1.4;

  final Color color;
  final double radius;

  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()
      ..color = color
      ..style = PaintingStyle.stroke
      ..strokeWidth = _strokeWidth
      ..strokeCap = StrokeCap.round;
    final path = Path()
      ..addRRect(
        RRect.fromRectAndRadius(Offset.zero & size, Radius.circular(radius)),
      );
    for (final metric in path.computeMetrics()) {
      var distance = 0.0;
      while (distance < metric.length) {
        final next = (distance + _dashLength).clamp(0.0, metric.length);
        canvas.drawPath(metric.extractPath(distance, next), paint);
        distance = next + _gapLength;
      }
    }
  }

  @override
  bool shouldRepaint(covariant _DashedBorderPainter oldDelegate) {
    return oldDelegate.color != color || oldDelegate.radius != radius;
  }
}

class _JoinTeamSheet extends StatefulWidget {
  const _JoinTeamSheet({
    required this.onSubmit,
    required this.onUnauthorized,
  });

  final Future<Team> Function(String inviteCode) onSubmit;
  final void Function() onUnauthorized;

  @override
  State<_JoinTeamSheet> createState() => _JoinTeamSheetState();
}

class _JoinTeamSheetState extends State<_JoinTeamSheet> {
  final TextEditingController _controller = TextEditingController();
  bool _busy = false;
  String? _error;

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    if (_busy) {
      return;
    }
    final code = _controller.text.trim();
    if (code.isEmpty) {
      setState(() => _error = '请输入邀请码');
      return;
    }
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      final team = await widget.onSubmit(code);
      if (mounted) {
        Navigator.of(context).pop(team);
      }
    } on ApiException catch (error) {
      if (error.statusCode == 401) {
        widget.onUnauthorized();
      }
      if (mounted) {
        setState(() {
          _error = error.displayMessage;
          _busy = false;
        });
      }
    } on Object {
      if (mounted) {
        setState(() {
          _error = '加入团队失败，请稍后重试';
          _busy = false;
        });
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: EdgeInsets.only(
        bottom: MediaQuery.of(context).viewInsets.bottom,
      ),
      child: SafeArea(
        top: false,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(18, 12, 18, 22),
          child: Column(
            key: const Key('join-team-sheet'),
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
              const SizedBox(height: 14),
              const Text(
                '填写邀请码',
                style: TextStyle(fontSize: 17, fontWeight: FontWeight.w800),
              ),
              const SizedBox(height: 4),
              const Text(
                '输入团队邀请码即可加入，邀请码可多次使用。',
                style: TextStyle(
                  color: AsfalothColors.textSecondary,
                  fontSize: 11.5,
                ),
              ),
              const SizedBox(height: 14),
              TextField(
                key: const Key('join-team-invite-input'),
                controller: _controller,
                autofocus: true,
                textCapitalization: TextCapitalization.characters,
                maxLength: 32,
                decoration: const InputDecoration(
                  hintText: '输入邀请码',
                  counterText: '',
                ),
                onSubmitted: (_) => unawaited(_submit()),
              ),
              if (_error != null) ...<Widget>[
                const SizedBox(height: 8),
                Text(
                  _error!,
                  key: const Key('join-team-error'),
                  style: const TextStyle(
                    color: AsfalothColors.danger,
                    fontSize: 11.5,
                  ),
                ),
              ],
              const SizedBox(height: 14),
              SizedBox(
                width: double.infinity,
                child: FilledButton(
                  key: const Key('join-team-button'),
                  onPressed: _busy ? null : () => unawaited(_submit()),
                  child: Text(_busy ? '正在加入...' : '加入'),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _CreateTeamSheet extends StatefulWidget {
  const _CreateTeamSheet({
    required this.onSubmit,
    required this.onUnauthorized,
  });

  final Future<Team> Function(String name) onSubmit;
  final void Function() onUnauthorized;

  @override
  State<_CreateTeamSheet> createState() => _CreateTeamSheetState();
}

class _CreateTeamSheetState extends State<_CreateTeamSheet> {
  final TextEditingController _controller = TextEditingController();
  bool _busy = false;
  String? _error;

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    if (_busy) {
      return;
    }
    final name = _controller.text.trim();
    if (name.isEmpty) {
      setState(() => _error = '请输入团队名称');
      return;
    }
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      final team = await widget.onSubmit(name);
      if (mounted) {
        Navigator.of(context).pop(team);
      }
    } on ApiException catch (error) {
      if (error.statusCode == 401) {
        widget.onUnauthorized();
      }
      if (mounted) {
        setState(() {
          _error = error.displayMessage;
          _busy = false;
        });
      }
    } on Object {
      if (mounted) {
        setState(() {
          _error = '创建团队失败，请稍后重试';
          _busy = false;
        });
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: EdgeInsets.only(
        bottom: MediaQuery.of(context).viewInsets.bottom,
      ),
      child: SafeArea(
        top: false,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(18, 12, 18, 22),
          child: Column(
            key: const Key('create-team-sheet'),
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
              const SizedBox(height: 14),
              const Text(
                '创建团队',
                style: TextStyle(fontSize: 17, fontWeight: FontWeight.w800),
              ),
              const SizedBox(height: 14),
              TextField(
                key: const Key('create-team-name-input'),
                controller: _controller,
                autofocus: true,
                maxLength: 40,
                decoration: const InputDecoration(
                  hintText: '输入团队名称',
                  counterText: '',
                ),
                onSubmitted: (_) => unawaited(_submit()),
              ),
              if (_error != null) ...<Widget>[
                const SizedBox(height: 8),
                Text(
                  _error!,
                  key: const Key('create-team-error'),
                  style: const TextStyle(
                    color: AsfalothColors.danger,
                    fontSize: 11.5,
                  ),
                ),
              ],
              const SizedBox(height: 14),
              SizedBox(
                width: double.infinity,
                child: FilledButton(
                  key: const Key('create-team-button'),
                  onPressed: _busy ? null : () => unawaited(_submit()),
                  child: Text(_busy ? '正在创建...' : '创建'),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _TeamDetailSheet extends StatefulWidget {
  const _TeamDetailSheet({
    required this.team,
    required this.onRegenerate,
    required this.onUnauthorized,
  });

  final Team team;
  final Future<Team> Function()? onRegenerate;
  final void Function() onUnauthorized;

  @override
  State<_TeamDetailSheet> createState() => _TeamDetailSheetState();
}

class _TeamDetailSheetState extends State<_TeamDetailSheet> {
  late Team _team;
  bool _regenerating = false;
  String? _error;

  @override
  void initState() {
    super.initState();
    _team = widget.team;
  }

  Future<void> _shareInvite() async {
    final text =
        '我在「一口」的健康小组「${_team.name}」，邀请码 ${_team.inviteCode}，'
        '来一起记录每天吃了什么。';
    try {
      await SharePlus.instance.share(
        ShareParams(text: text, subject: '加入健康小组「${_team.name}」'),
      );
    } on Object {
      await Clipboard.setData(ClipboardData(text: text));
      if (!mounted) {
        return;
      }
      ScaffoldMessenger.of(context)
        ..hideCurrentSnackBar()
        ..showSnackBar(
          const SnackBar(content: Text('邀请内容已复制，去微信粘贴发给朋友')),
        );
    }
  }

  Future<void> _confirmLeaveOrDissolve({required bool isFounder}) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        backgroundColor: AsfalothColors.surface,
        title: Text(isFounder ? '解散这个小组？' : '退出这个小组？'),
        content: Text(
          isFounder
              ? '解散后小组成员都会离开，历史记录会保留在你的「我的三餐」里。'
              : '退出后你就看不到这个小组的照片流了，随时可以用邀请码再加回来。',
          style: const TextStyle(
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
            child: Text(
              isFounder ? '确认解散' : '确认退出',
              style: const TextStyle(color: AsfalothColors.danger),
            ),
          ),
        ],
      ),
    );
    if (confirmed != true || !mounted) {
      return;
    }
    Navigator.of(context).pop(isFounder ? 'dissolve' : 'leave');
  }

  Future<void> _copyInviteCode() async {
    await Clipboard.setData(ClipboardData(text: _team.inviteCode));
    if (!mounted) {
      return;
    }
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(const SnackBar(content: Text('邀请码已复制')));
  }

  Future<void> _regenerate() async {
    final callback = widget.onRegenerate;
    if (callback == null || _regenerating) {
      return;
    }
    setState(() {
      _regenerating = true;
      _error = null;
    });
    try {
      final updated = await callback();
      if (!mounted) {
        return;
      }
      setState(() {
        _team = updated;
        _regenerating = false;
      });
      ScaffoldMessenger.of(context)
        ..hideCurrentSnackBar()
        ..showSnackBar(const SnackBar(content: Text('邀请码已更新')));
    } on ApiException catch (error) {
      if (error.statusCode == 401) {
        widget.onUnauthorized();
      }
      if (mounted) {
        setState(() {
          _error = error.displayMessage;
          _regenerating = false;
        });
      }
    } on Object {
      if (mounted) {
        setState(() {
          _error = '重新生成邀请码失败，请稍后重试';
          _regenerating = false;
        });
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    return SafeArea(
      top: false,
      child: ConstrainedBox(
        constraints: BoxConstraints(
          maxHeight: MediaQuery.of(context).size.height * 0.88,
        ),
        child: SingleChildScrollView(
          padding: const EdgeInsets.fromLTRB(18, 12, 18, 22),
          child: Column(
            key: const Key('team-detail-sheet'),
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
              const SizedBox(height: 14),
              Text(
                _team.name,
                style: const TextStyle(
                  fontSize: 19,
                  fontWeight: FontWeight.w800,
                ),
              ),
              const SizedBox(height: 4),
              Text(
                '团队成员 · ${_team.members.length}',
                style: const TextStyle(
                  color: AsfalothColors.textSecondary,
                  fontSize: 11.5,
                ),
              ),
              const SizedBox(height: 12),
              if (_team.members.isEmpty)
                const Text(
                  '暂无成员',
                  style: TextStyle(
                    color: AsfalothColors.textSecondary,
                    fontSize: 12,
                  ),
                )
              else
                GridView.builder(
                  key: const Key('team-member-grid'),
                  shrinkWrap: true,
                  physics: const NeverScrollableScrollPhysics(),
                  gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
                    crossAxisCount: 4,
                    mainAxisSpacing: 12,
                    crossAxisSpacing: 12,
                    childAspectRatio: 1,
                  ),
                  itemCount: _team.members.length,
                  itemBuilder: (context, index) {
                    final member = _team.members[index];
                    return Center(
                      child: _MemberAvatar(member: member, size: 46),
                    );
                  },
                ),
              const SizedBox(height: 18),
              Container(
                padding: const EdgeInsets.all(14),
                decoration: BoxDecoration(
                  color: AsfalothColors.surfaceHigh,
                  borderRadius: BorderRadius.circular(16),
                  border: Border.all(color: AsfalothColors.border),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: <Widget>[
                    const Text(
                      '邀请码',
                      style: TextStyle(
                        color: AsfalothColors.textSecondary,
                        fontSize: 11,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                    const SizedBox(height: 6),
                    Row(
                      children: <Widget>[
                        Expanded(
                          child: Text(
                            _team.inviteCode,
                            key: const Key('team-invite-code'),
                            style: const TextStyle(
                              fontSize: 24,
                              fontWeight: FontWeight.w800,
                              letterSpacing: 3,
                            ),
                          ),
                        ),
                        OutlinedButton.icon(
                          key: const Key('copy-invite-code-button'),
                          onPressed: () => unawaited(_copyInviteCode()),
                          icon: const Icon(Icons.copy_rounded, size: 16),
                          label: const Text('复制'),
                        ),
                        const SizedBox(width: 8),
                        FilledButton.icon(
                          key: const Key('share-invite-code-button'),
                          onPressed: () => unawaited(_shareInvite()),
                          icon: const Icon(Icons.ios_share_rounded, size: 16),
                          label: const Text('转发'),
                        ),
                      ],
                    ),
                    if (_team.isFounder) ...<Widget>[
                      const SizedBox(height: 8),
                      SizedBox(
                        width: double.infinity,
                        child: OutlinedButton.icon(
                          key: const Key('regenerate-invite-code-button'),
                          onPressed: _regenerating
                              ? null
                              : () => unawaited(_regenerate()),
                          icon: _regenerating
                              ? const SizedBox(
                                  width: 15,
                                  height: 15,
                                  child: CircularProgressIndicator(
                                    strokeWidth: 2,
                                  ),
                                )
                              : const Icon(Icons.refresh_rounded, size: 17),
                          label: Text(
                            _regenerating ? '正在生成...' : '重新生成邀请码',
                          ),
                        ),
                      ),
                      const SizedBox(height: 6),
                      const Text(
                        '邀请码可多次使用，重新生成后旧邀请码将失效。',
                        style: TextStyle(
                          color: AsfalothColors.textSecondary,
                          fontSize: 10.5,
                        ),
                      ),
                    ],
                    if (_error != null) ...<Widget>[
                      const SizedBox(height: 8),
                      Text(
                        _error!,
                        key: const Key('regenerate-invite-error'),
                        style: const TextStyle(
                          color: AsfalothColors.danger,
                          fontSize: 11.5,
                        ),
                      ),
                    ],
                  ],
                ),
              ),
              const SizedBox(height: 14),
              SizedBox(
                width: double.infinity,
                child: OutlinedButton.icon(
                  key: const Key('leave-team-button'),
                  onPressed: () => unawaited(
                    _confirmLeaveOrDissolve(isFounder: _team.isFounder),
                  ),
                  icon: Icon(
                    _team.isFounder
                        ? Icons.delete_outline_rounded
                        : Icons.logout_rounded,
                    size: 17,
                  ),
                  label: Text(_team.isFounder ? '解散这个小组' : '退出这个小组'),
                  style: OutlinedButton.styleFrom(
                    foregroundColor: AsfalothColors.danger,
                    side: BorderSide(
                      color: AsfalothColors.danger.withValues(alpha: 0.5),
                    ),
                  ),
                ),
              ),
              const SizedBox(height: 4),
              SizedBox(
                width: double.infinity,
                child: TextButton(
                  key: const Key('close-team-sheet'),
                  onPressed: () => Navigator.of(context).pop(),
                  child: const Text('关闭'),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
