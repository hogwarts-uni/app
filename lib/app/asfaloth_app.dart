import 'dart:async';

import 'package:material_ui/material_ui.dart';

import '../core/auth/auth_api.dart';
import '../core/auth/auth_controller.dart';
import '../core/auth/auth_scope.dart';
import '../core/auth/auth_session_store_factory.dart';
import '../core/designsystem/asfaloth_theme.dart';
import '../core/posts/post_api.dart';
import '../core/teams/team_api.dart';
import '../feature/capture/media/capture_media_source.dart';
import '../feature/home/presentation/home_shell.dart';

class AsfalothApp extends StatefulWidget {
  const AsfalothApp({
    super.key,
    this.authController,
    this.captureMediaSource,
    this.postApi,
    this.teamApi,
  });

  /// Optional injection point for tests/previews. When omitted the app owns it.
  final AuthController? authController;
  final CaptureMediaSource? captureMediaSource;
  final PostApi? postApi;
  final TeamApi? teamApi;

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
        home: HomeShell(
          captureMediaSource: widget.captureMediaSource,
          postApi: widget.postApi,
          teamApi: widget.teamApi,
        ),
      ),
    );
  }
}
