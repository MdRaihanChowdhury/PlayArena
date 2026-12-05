import 'package:material_ui/material_ui.dart';

import '../core/theme/app_theme.dart';
import 'router/app_router.dart';

class PlayArenaApp extends StatelessWidget {
  const PlayArenaApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp.router(
      title: 'PlayArena',
      debugShowCheckedModeBanner: false,
      theme: AppTheme.lightTheme,
      routerConfig: AppRouter.router,
    );
  }
}
