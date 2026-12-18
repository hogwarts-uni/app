import 'dart:async';

import 'package:material_ui/material_ui.dart';

import '../core/auth/auth_api.dart';
import '../core/auth/auth_controller.dart';
import '../core/auth/auth_scope.dart';
import '../core/auth/auth_session_store_factory.dart';
import '../core/designsystem/asfaloth_theme.dart';
import '../feature/home/presentation/home_shell.dart';

class AsfalothApp extends StatefulWidget {
  const AsfalothApp({super.key, this.authController});

  /// Optional injection point for tests/previews. When omitted the app owns it.
  final AuthController? authController;

  @override
  State<AsfalothApp> createState() => _AsfalothAppState();
}

class _AsfalothAppState extends State<AsfalothApp> {
  AuthController? _ownedController;

  AuthController get _auth => widget.authController ?? _ownedController!;

  @override
  void initState() {
    super.initState();
    if (widget.authController == null) {
      _ownedController = AuthController(
        AuthApi(),
        sessionStore: createPlatformAuthSessionStore(),
      );
      unawaited(_ownedController!.restoreSession());
    }
  }

  @override
  void dispose() {
    _ownedController?.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AuthScope(
      controller: _auth,
      child: MaterialApp(
        title: '吃法',
        debugShowCheckedModeBanner: false,
        theme: AsfalothTheme.dark(),
        home: const HomeShell(),
      ),
    );
  }
}
