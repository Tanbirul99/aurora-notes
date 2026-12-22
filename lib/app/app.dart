import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../core/settings/theme_controller.dart';
import '../core/theme/aurora_theme.dart';
import '../ui/background/aurora_background.dart';
import '../ui/transitions/theme_sweep.dart';
import 'aurora_intro.dart';
import 'router.dart';

final _light = AuroraTheme.light();
final _dark = AuroraTheme.dark();

class AuroraApp extends ConsumerWidget {
  const AuroraApp({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final mode = ref.watch(themeModeProvider);
    return MaterialApp.router(
      title: 'Aurora Notes',
      debugShowCheckedModeBanner: false,
      theme: _light,
      darkTheme: _dark,
      themeMode: mode,
      // The aurora sweep animates theme changes, so no cross-fade here.
      themeAnimationDuration: Duration.zero,
      routerConfig: ref.watch(routerProvider),
      builder: (context, child) {
        final dark = Theme.of(context).brightness == Brightness.dark;
        final overlay = (dark ? SystemUiOverlayStyle.light : SystemUiOverlayStyle.dark).copyWith(
          statusBarColor: Colors.transparent,
          systemNavigationBarColor: Colors.transparent,
          systemNavigationBarDividerColor: Colors.transparent,
          systemNavigationBarContrastEnforced: false,
        );
        // Respect the phone's font size, but cap it so glass layouts hold.
        return MediaQuery.withClampedTextScaling(
          maxScaleFactor: 1.3,
          child: AnnotatedRegion<SystemUiOverlayStyle>(
            value: overlay,
            child: AuroraIntro(
              child: AuroraThemeSweep(
                child: AuroraBackground(
                  animate: ref.watch(livingAuroraProvider),
                  child: child ?? const SizedBox.shrink(),
                ),
              ),
            ),
          ),
        );
      },
    );
  }
}
