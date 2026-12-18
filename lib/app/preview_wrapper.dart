import 'dart:async';

import 'package:material_ui/material_ui.dart';

import '../core/auth/auth_api.dart';
import '../core/auth/auth_controller.dart';
import '../core/auth/auth_scope.dart';
import '../core/auth/auth_session_store_factory.dart';
import '../core/designsystem/asfaloth_theme.dart';

/// Shared wrapper for Flutter widget previews.
///
/// Uses the platform session adapter (browser localStorage on web preview) so
/// interactive preview login survives reloads.
Widget previewWrapper(Widget child) {
  final controller = AuthController(
    AuthApi(),
    sessionStore: createPlatformAuthSessionStore(),
  );
  unawaited(controller.restoreSession());
  return previewWrapperWithAuth(child, controller);
}

Widget previewWrapperWithAuth(Widget child, AuthController controller) {
  return AuthScope(
    controller: controller,
    child: MaterialApp(
      debugShowCheckedModeBanner: false,
      theme: AsfalothTheme.dark(),
      home: child,
    ),
  );
}
