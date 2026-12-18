import 'package:material_ui/material_ui.dart';

import '../../../core/auth/auth_scope.dart';
import '../../../core/config/app_config.dart';
import '../../../core/designsystem/asfaloth_theme.dart';

enum AuthMode { login, register }

/// Login/register page backed by the auth API contract.
class AuthPage extends StatefulWidget {
  const AuthPage({super.key, this.initialMode = AuthMode.login});

  final AuthMode initialMode;

  static Route<void> route({AuthMode initialMode = AuthMode.login}) {
    return MaterialPageRoute<void>(
      builder: (_) => AuthPage(initialMode: initialMode),
    );
  }

  @override
  State<AuthPage> createState() => _AuthPageState();
}

class _AuthPageState extends State<AuthPage> {
  final _formKey = GlobalKey<FormState>();
  final _emailController = TextEditingController();
  final _passwordController = TextEditingController();
  late AuthMode _mode;
  String? _localMessage;

  @override
  void initState() {
    super.initState();
    _mode = widget.initialMode;
  }

  @override
  void dispose() {
    _emailController.dispose();
    _passwordController.dispose();
    super.dispose();
  }

  void _toggleMode() {
    final auth = AuthScope.of(context);
    auth.clearError();
    setState(() {
      _mode = _mode == AuthMode.register ? AuthMode.login : AuthMode.register;
      _localMessage = null;
    });
  }

  Future<void> _submit() async {
    if (!_formKey.currentState!.validate()) {
      return;
    }
    final auth = AuthScope.of(context);
    setState(() => _localMessage = null);
    final email = _emailController.text.trim();
    final password = _passwordController.text;
    final ok = _mode == AuthMode.register
        ? await auth.register(email, password)
        : await auth.login(email, password);
    if (!mounted) {
      return;
    }
    if (ok) {
      final navigator = Navigator.of(context);
      if (navigator.canPop()) {
        navigator.pop();
      } else {
        setState(() => _localMessage = '登录成功');
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final auth = AuthScope.of(context);
    final isRegister = _mode == AuthMode.register;
    final canPop = ModalRoute.of(context)?.canPop ?? false;
    final errorText = auth.error;
    final message = errorText ?? _localMessage;
    final isError = errorText != null;

    return Scaffold(
      body: SafeArea(
        child: ListView(
          padding: const EdgeInsets.fromLTRB(20, 16, 20, 32),
          children: [
            Row(
              children: [
                if (canPop)
                  IconButton(
                    key: const Key('auth-back'),
                    tooltip: '返回',
                    onPressed: auth.busy
                        ? null
                        : () => Navigator.of(context).maybePop(),
                    icon: const Icon(Icons.arrow_back),
                    color: AsfalothColors.textPrimary,
                  ),
                const _BrandMark(),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'Asfaloth',
                        style: Theme.of(context).textTheme.titleMedium?.copyWith(
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                      Text(
                        AppConfig.apiBaseUrl,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                          color: AsfalothColors.textSecondary,
                          fontSize: 11,
                        ),
                      ),
                    ],
                  ),
                ),
                TextButton(
                  onPressed: auth.busy ? null : _toggleMode,
                  child: Text(isRegister ? '去登录' : '去注册'),
                ),
              ],
            ),
            const SizedBox(height: 28),
            Text(
              isRegister ? '创建账号' : '欢迎回来',
              style: Theme.of(context).textTheme.headlineSmall?.copyWith(
                fontWeight: FontWeight.w800,
              ),
            ),
            const SizedBox(height: 6),
            Text(
              isRegister
                  ? '使用邮箱和密码注册，成功后会返回 Bearer token 并自动登录。'
                  : '使用邮箱和密码登录，获取 Bearer token。',
              style: const TextStyle(
                color: AsfalothColors.textSecondary,
                fontSize: 12,
                height: 1.5,
              ),
            ),
            const SizedBox(height: 20),
            Form(
              key: _formKey,
              child: Column(
                children: [
                  TextFormField(
                    key: const Key('auth-email'),
                    controller: _emailController,
                    keyboardType: TextInputType.emailAddress,
                    textInputAction: TextInputAction.next,
                    autofillHints: const [AutofillHints.email],
                    decoration: const InputDecoration(
                      labelText: '邮箱',
                      hintText: 'you@example.com',
                    ),
                    validator: (value) {
                      final email = value?.trim() ?? '';
                      if (email.isEmpty || !email.contains('@')) {
                        return '请输入有效邮箱';
                      }
                      return null;
                    },
                  ),
                  const SizedBox(height: 12),
                  TextFormField(
                    key: const Key('auth-password'),
                    controller: _passwordController,
                    obscureText: true,
                    textInputAction: TextInputAction.done,
                    autofillHints: [
                      isRegister
                          ? AutofillHints.newPassword
                          : AutofillHints.password,
                    ],
                    onFieldSubmitted: (_) => auth.busy ? null : _submit(),
                    decoration: const InputDecoration(
                      labelText: '密码',
                      hintText: '至少 8 位',
                    ),
                    validator: (value) {
                      if ((value ?? '').length < 8) {
                        return '密码至少 8 位';
                      }
                      return null;
                    },
                  ),
                ],
              ),
            ),
            if (message != null) ...[
              const SizedBox(height: 12),
              Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: 12,
                  vertical: 10,
                ),
                decoration: BoxDecoration(
                  color: (isError
                          ? AsfalothColors.danger
                          : AsfalothColors.success)
                      .withValues(alpha: 0.1),
                  borderRadius: BorderRadius.circular(10),
                  border: Border.all(
                    color: (isError
                            ? AsfalothColors.danger
                            : AsfalothColors.success)
                        .withValues(alpha: 0.25),
                  ),
                ),
                child: Text(
                  message,
                  style: TextStyle(
                    fontSize: 12,
                    color: isError
                        ? AsfalothColors.danger
                        : AsfalothColors.success,
                  ),
                ),
              ),
            ],
            const SizedBox(height: 18),
            FilledButton(
              key: const Key('auth-submit'),
              onPressed: auth.busy ? null : _submit,
              child: Text(
                auth.busy
                    ? '正在提交...'
                    : isRegister
                        ? '注册并登录'
                        : '登录',
              ),
            ),
            const SizedBox(height: 18),
            const _EndpointHint(),
          ],
        ),
      ),
    );
  }
}

class _BrandMark extends StatelessWidget {
  const _BrandMark();

  @override
  Widget build(BuildContext context) {
    return Container(
      width: 38,
      height: 38,
      alignment: Alignment.center,
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(12),
        gradient: const LinearGradient(
          colors: [Color(0xFFFF7A45), AsfalothColors.accent],
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
        ),
      ),
      child: const Text(
        '吃',
        style: TextStyle(
          color: AsfalothColors.onAccent,
          fontSize: 18,
          fontWeight: FontWeight.w800,
        ),
      ),
    );
  }
}

class _EndpointHint extends StatelessWidget {
  const _EndpointHint();

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: AsfalothColors.surface,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: AsfalothColors.border),
      ),
      child: const Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            '后端接口',
            style: TextStyle(fontWeight: FontWeight.w700, fontSize: 12),
          ),
          SizedBox(height: 8),
          _EndpointRow(method: 'POST', path: '/api/v1/auth/login'),
          _EndpointRow(method: 'POST', path: '/api/v1/auth/register'),
          _EndpointRow(method: 'GET', path: '/api/v1/me'),
          _EndpointRow(method: 'POST', path: '/api/v1/auth/logout'),
        ],
      ),
    );
  }
}

class _EndpointRow extends StatelessWidget {
  const _EndpointRow({required this.method, required this.path});

  final String method;
  final String path;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 5),
      child: Row(
        children: [
          SizedBox(
            width: 44,
            child: Text(
              method,
              style: TextStyle(
                fontSize: 10,
                fontWeight: FontWeight.w700,
                color: method == 'GET'
                    ? AsfalothColors.success
                    : AsfalothColors.accentSoft,
              ),
            ),
          ),
          Expanded(
            child: Text(
              path,
              style: const TextStyle(
                fontSize: 11,
                color: AsfalothColors.textSecondary,
              ),
            ),
          ),
        ],
      ),
    );
  }
}
