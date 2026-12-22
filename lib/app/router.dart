import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../core/settings/theme_controller.dart';
import '../core/theme/tokens.dart';
import '../features/components/components_screen.dart';
import '../features/editor/editor_screen.dart';
import '../features/home/home_screen.dart';
import '../features/onboarding/onboarding_screen.dart';
import '../features/settings/settings_screen.dart';

/// The app's routes. First launch starts on the welcome tour.
final routerProvider = Provider<GoRouter>((ref) {
  final onboarded = ref.read(sharedPrefsProvider).getBool(OnboardingScreen.doneKey) ?? false;
  final router = GoRouter(
    initialLocation: onboarded ? '/' : '/welcome',
    routes: [
      GoRoute(path: '/', pageBuilder: (context, state) => _auroraPage(state, const HomeScreen())),
      GoRoute(path: '/welcome', pageBuilder: (context, state) => _auroraPage(state, const OnboardingScreen())),
      GoRoute(
        path: '/note/:id',
        pageBuilder: (context, state) {
          final id = int.tryParse(state.pathParameters['id'] ?? '') ?? -1;
          return _auroraPage(state, EditorScreen(key: ValueKey(id), noteId: id));
        },
      ),
      GoRoute(path: '/settings', pageBuilder: (context, state) => _auroraPage(state, const SettingsScreen())),
      GoRoute(path: '/components', pageBuilder: (context, state) => _auroraPage(state, const ComponentsScreen())),
    ],
  );
  ref.onDispose(router.dispose);
  return router;
});

/// Screens are transparent over the shared aurora, so instead of sliding
/// (which would show two screens stacked), the old screen fades away while
/// the new one fades in and settles from a slight zoom. A note's glass
/// card flies into the editor on top of this (see note_hero.dart).
CustomTransitionPage<void> _auroraPage(GoRouterState state, Widget child) {
  return CustomTransitionPage<void>(
    key: state.pageKey,
    child: child,
    transitionDuration: Motion.slow,
    reverseTransitionDuration: Motion.base,
    transitionsBuilder: (context, animation, secondary, child) {
      final incoming = CurvedAnimation(parent: animation, curve: Motion.emphasized);
      final outgoing = CurvedAnimation(parent: secondary, curve: const Interval(0, 0.55, curve: Curves.easeOut));
      return FadeTransition(
        opacity: ReverseAnimation(outgoing),
        child: FadeTransition(
          opacity: incoming,
          child: ScaleTransition(
            scale: Tween(begin: 0.96, end: 1.0).animate(incoming),
            child: child,
          ),
        ),
      );
    },
  );
}
