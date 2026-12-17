import 'package:material_ui/material_ui.dart';

import '../core/designsystem/asfaloth_theme.dart';

/// Shared wrapper for Flutter widget previews.
Widget previewWrapper(Widget child) {
  return MaterialApp(
    debugShowCheckedModeBanner: false,
    theme: AsfalothTheme.dark(),
    home: child,
  );
}
