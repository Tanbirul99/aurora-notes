import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'app/app.dart';
import 'app/router.dart';
import 'core/services/reminder_service.dart';
import 'core/settings/theme_controller.dart';
import 'data/db/app_database.dart';
import 'data/providers.dart';
import 'ui/background/aurora_background.dart';
import 'ui/glass/glass_noise.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  SystemChrome.setEnabledSystemUIMode(SystemUiMode.edgeToEdge);
  _registerFontLicenses();

  final reminders = ReminderService();
  final (prefs, _, _, _) = await (
    SharedPreferences.getInstance(),
    GlassNoise.ensure(),
    AuroraBackground.preload(),
    reminders.init(),
  ).wait;

  final container = ProviderContainer(
    overrides: [
      sharedPrefsProvider.overrideWithValue(prefs),
      databaseProvider.overrideWithValue(AppDatabase()),
      reminderServiceProvider.overrideWithValue(reminders),
    ],
  );

  runApp(UncontrolledProviderScope(container: container, child: const AuroraApp()));

  // Opened by tapping a reminder: show that note above the home screen.
  final router = container.read(routerProvider);
  final launchId = reminders.launchNoteId;
  if (launchId != null) {
    WidgetsBinding.instance.addPostFrameCallback((_) => router.push('/note/$launchId'));
  }
  reminders.taps.listen((id) => router.push('/note/$id'));

  // Housekeeping, after the first frame so start-up stays quick.
  unawaited(
    Future<void>.delayed(const Duration(seconds: 1), () async {
      final actions = container.read(noteActionsProvider);
      try {
        await actions.purgeExpiredTrash();
        await actions.purgeAbandonedDrafts();
        await actions.resyncReminders();
      } catch (e, s) {
        debugPrint('Start-up housekeeping failed: $e\n$s');
      }
    }),
  );
}

/// Both fonts are SIL Open Font License; the licence text ships with the app
/// and shows on the Flutter licences page.
void _registerFontLicenses() {
  LicenseRegistry.addLicense(() async* {
    for (final (family, file) in const [
      ('Sora', 'assets/fonts/Sora-OFL.txt'),
      ('Plus Jakarta Sans', 'assets/fonts/PlusJakartaSans-OFL.txt'),
    ]) {
      yield LicenseEntryWithLineBreaks([family], await rootBundle.loadString(file));
    }
  });
}
