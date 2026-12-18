import 'package:flutter/widget_previews.dart';
import 'package:material_ui/material_ui.dart';

import 'app/preview_wrapper.dart';
import 'core/auth/auth_api.dart';
import 'core/auth/auth_controller.dart';
import 'core/auth/auth_models.dart';
import 'feature/auth/presentation/auth_page.dart';
import 'feature/home/presentation/home_shell.dart';
import 'feature/profile/presentation/profile_page.dart';

const AuthUser _previewUser = AuthUser(
  id: 'preview-user',
  email: 'linyi@asfaloth.app',
  createdAt: 1766000000,
);

Widget previewWrapperLoggedIn(Widget child) {
  final controller = AuthController(
    AuthApi(),
    initialUser: _previewUser,
    initialToken: 'preview-token',
  );
  return previewWrapperWithAuth(child, controller);
}

@Preview(
  name: 'Home',
  group: 'Asfaloth',
  size: Size(390, 844),
  wrapper: previewWrapper,
)
Widget homePreview() => const HomeShell();

@Preview(
  name: 'Home / Logged in',
  group: 'Asfaloth',
  size: Size(390, 844),
  wrapper: previewWrapperLoggedIn,
)
Widget homeLoggedInPreview() => const HomeShell();

@Preview(
  name: 'Home / Over budget',
  group: 'Asfaloth',
  size: Size(390, 844),
  wrapper: previewWrapper,
)
Widget homeOverBudgetPreview() =>
    const HomeShell(consumedKcal: 2300, targetKcal: 2000);

@Preview(
  name: 'Profile',
  group: 'Profile',
  size: Size(390, 844),
  wrapper: previewWrapperLoggedIn,
)
Widget profilePreview() => const ProfilePage();

@Preview(
  name: 'Login',
  group: 'Auth',
  size: Size(390, 844),
  wrapper: previewWrapper,
)
Widget loginPreview() => const AuthPage();

@Preview(
  name: 'Register',
  group: 'Auth',
  size: Size(390, 844),
  wrapper: previewWrapper,
)
Widget registerPreview() => const AuthPage(initialMode: AuthMode.register);
