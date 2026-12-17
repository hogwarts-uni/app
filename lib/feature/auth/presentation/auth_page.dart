import 'package:material_ui/material_ui.dart';

import '../../../core/designsystem/asfaloth_theme.dart';

enum AuthMode { login, register }

typedef AuthSubmitCallback =
    Future<String?> Function(AuthMode mode, String email, String password);

/// Auth screen scaffold. Wire [onSubmit] to the backend auth API later.
class AuthPage extends StatefulWidget {
  const AuthPage({super.key, this.initialMode = AuthMode.login, this.onSubmit});

  final AuthMode initialMode;
  final AuthSubmitCallback? onSubmit;

  @override
  State<AuthPage> createState() => _AuthPageState();
}

class _AuthPageState extends State<AuthPage> {
  final _formKey = GlobalKey<FormState>();
  final _emailController = TextEditingController();
  final _passwordController = TextEditingController();
  late AuthMode _mode;
  bool _busy = false;
  String? _message;
  bool _isError = false;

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

  Future<void> _submit() async {
    if (!_formKey.currentState!.validate()) {
      return;
    }
    setState(() {
      _busy = true;
      _message = null;
      _isError = false;
    });

    try {
      final callback = widget.onSubmit;
      if (callback == null) {
        setState(() {
          _isError = false;
          _message =
              '界面框架已就绪：后续接入 POST /api/v1/auth/'
              '${_mode == AuthMode.login ? 'login' : 'register'}。';
        });
        return;
      }
      final error = await callback(
        _mode,
        _emailController.text.trim(),
        _passwordController.text,
      );
      if (!mounted) return;
      setState(() {
        _isError = error != null;
        _message = error ?? '登录成功';
      });
    } catch (error) {
      if (!mounted) return;
      setState(() {
        _isError = true;
        _message = '请求失败：$error';
      });
    } finally {
      if (mounted) {
        setState(() => _busy = false);
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final isRegister = _mode == AuthMode.register;
    return Scaffold(
      body: SafeArea(
        child: ListView(
          padding: const EdgeInsets.fromLTRB(20, 24, 20, 32),
          children: [
            Row(
              children: [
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
                      const Text(
                        '拍下食物，看懂营养',
                        style: TextStyle(
                          color: AsfalothColors.textSecondary,
                          fontSize: 12,
                        ),
                      ),
                    ],
                  ),
                ),
                TextButton(
                  onPressed: _busy
                      ? null
                      : () => setState(() {
                          _mode = isRegister
                              ? AuthMode.login
                              : AuthMode.register;
                          _message = null;
                        }),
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
                  ? '注册后会返回 Bearer token，客户端安全保存后即可调用业务接口。'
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
                    controller: _emailController,
                    keyboardType: TextInputType.emailAddress,
                    textInputAction: TextInputAction.next,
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
                    controller: _passwordController,
                    obscureText: true,
                    textInputAction: TextInputAction.done,
                    onFieldSubmitted: (_) => _submit(),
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
            if (_message != null) ...[
              const SizedBox(height: 12),
              Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: 12,
                  vertical: 10,
                ),
                decoration: BoxDecoration(
                  color: (_isError
                          ? AsfalothColors.danger
                          : AsfalothColors.success)
                      .withValues(alpha: 0.1),
                  borderRadius: BorderRadius.circular(10),
                  border: Border.all(
                    color: (_isError
                            ? AsfalothColors.danger
                            : AsfalothColors.success)
                        .withValues(alpha: 0.25),
                  ),
                ),
                child: Text(
                  _message!,
                  style: TextStyle(
                    fontSize: 12,
                    color: _isError
                        ? AsfalothColors.danger
                        : AsfalothColors.success,
                  ),
                ),
              ),
            ],
            const SizedBox(height: 18),
            FilledButton(
              onPressed: _busy ? null : _submit,
              child: Text(
                _busy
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
