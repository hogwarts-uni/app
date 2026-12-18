import 'package:material_ui/material_ui.dart';

import '../core/auth/auth_api.dart';
import '../core/auth/auth_controller.dart';
import '../core/auth/auth_scope.dart';
import '../core/designsystem/asfaloth_theme.dart';

/// Shared wrapper for Flutter widget previews.
Widget previewWrapper(Widget child) {
  return previewWrapperWithAuth(child, AuthController(AuthApi()));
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
