import 'package:material_ui/material_ui.dart';

import '../core/designsystem/asfaloth_theme.dart';
import '../feature/home/presentation/home_shell.dart';

class AsfalothApp extends StatelessWidget {
  const AsfalothApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: '吃法',
      debugShowCheckedModeBanner: false,
      theme: AsfalothTheme.dark(),
      home: const HomeShell(),
    );
  }
}
