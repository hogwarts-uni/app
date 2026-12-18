import 'package:flutter/widget_previews.dart';
import 'package:material_ui/material_ui.dart';

import 'app/preview_wrapper.dart';
import 'feature/auth/presentation/auth_page.dart';
import 'feature/home/presentation/home_shell.dart';

@Preview(
  name: 'Home',
  group: 'Asfaloth',
  size: Size(390, 844),
  wrapper: previewWrapper,
)
Widget homePreview() => const HomeShell();

@Preview(
  name: 'Home / Over budget',
  group: 'Asfaloth',
  size: Size(390, 844),
  wrapper: previewWrapper,
)
Widget homeOverBudgetPreview() =>
    const HomeShell(consumedKcal: 2300, targetKcal: 2000);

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
