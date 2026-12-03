import 'package:material_ui/material_ui.dart';

import 'core/theme/app_theme.dart';
import 'presentation/navigation/main_shell.dart';

/// Root MaterialApp configuration for the 021 Trading App.
class TradingApp extends StatelessWidget {
  const TradingApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: '021 Trading App',
      debugShowCheckedModeBanner: false,
      theme: AppTheme.buildDarkTheme(),
      home: const MainShell(),
    );
  }
}
