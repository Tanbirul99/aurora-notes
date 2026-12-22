import 'dart:io';
import 'dart:math' as math;

import 'package:aurora_notes/core/settings/theme_controller.dart';
import 'package:aurora_notes/core/theme/aurora_palette.dart';
import 'package:aurora_notes/core/theme/aurora_theme.dart';
import 'package:aurora_notes/data/db/app_database.dart';
import 'package:aurora_notes/data/notes_repository.dart';
import 'package:aurora_notes/data/providers.dart';
import 'package:aurora_notes/features/home/home_screen.dart';
import 'package:aurora_notes/features/onboarding/onboarding_screen.dart';
import 'package:aurora_notes/features/settings/settings_screen.dart';
import 'package:aurora_notes/ui/glass/glass_segmented.dart';
import 'package:aurora_notes/ui/transitions/theme_sweep.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_riverpod/misc.dart' show Override;
import 'package:flutter_test/flutter_test.dart';
import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';
import 'package:package_info_plus/package_info_plus.dart';
import 'package:shared_preferences/shared_preferences.dart';

final now = DateTime(2026, 12, 21, 18);

NoteDetails _note(int id, String title, {String body = '', NoteKind kind = NoteKind.text, bool pinned = false, DateTime? reminder, List<NoteLabel> labels = const [], List<(String, bool)> items = const []}) {
  return NoteDetails(
    note: Note(
      id: id,
      title: title,
      body: body,
      kind: kind,
      tint: NoteTint.values[id % 4],
      isPinned: pinned,
      isArchived: false,
      reminderAt: reminder,
      sortOrder: id.toDouble(),
      createdAt: now,
      updatedAt: now,
    ),
    items: [
      for (var i = 0; i < items.length; i++)
        ChecklistItem(id: id * 100 + i, noteId: id, content: items[i].$1, isChecked: items[i].$2, sortOrder: i.toDouble()),
    ],
    labels: labels,
  );
}

const _labels = [
  NoteLabel(id: 1, name: 'Ideas', tint: NoteTint.green),
  NoteLabel(id: 2, name: 'Work projects', tint: NoteTint.blue),
  NoteLabel(id: 3, name: 'Personal', tint: NoteTint.purple),
];

final _notes = [
  _note(1, 'A pinned note with a fairly long title that wraps', body: 'Body text ' * 30, pinned: true, labels: _labels),
  _note(2, 'Groceries', kind: NoteKind.checklist, items: [('Oat milk', false), ('Lemons', true), ('A very long checklist entry that should ellipsize', false)]),
  _note(3, 'Call the dentist', reminder: now.add(const Duration(days: 1)), labels: [_labels[1]]),
  _note(4, '', body: 'Untitled thought'),
];

Future<List<Override>> _overrides() async {
  SharedPreferences.setMockInitialValues({});
  PackageInfo.setMockInitialValues(
    appName: 'Aurora Notes',
    packageName: 'com.auroranotes.aurora_notes',
    version: '1.0.0',
    buildNumber: '1',
    buildSignature: '',
  );
  final prefs = await SharedPreferences.getInstance();
  return [
    sharedPrefsProvider.overrideWithValue(prefs),
    allNotesProvider.overrideWith((ref) => Stream.value(_notes)),
    labelsProvider.overrideWith((ref) => Stream.value(_labels)),
  ];
}

/// A small phone (360×740) with the biggest text size the app allows.
Future<void> _pump(WidgetTester tester, Widget screen, {required bool dark}) async {
  tester.view.physicalSize = const Size(360 * 3, 740 * 3);
  tester.view.devicePixelRatio = 3;
  tester.platformDispatcher.textScaleFactorTestValue = 1.3;
  addTearDown(tester.view.reset);
  addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);

  await tester.pumpWidget(
    ProviderScope(
      overrides: await _overrides(),
      child: MaterialApp(
        theme: dark ? AuroraTheme.dark() : AuroraTheme.light(),
        builder: (context, child) => AuroraThemeSweep(child: child!),
        home: screen,
      ),
    ),
  );
  // Let entrances and staggered cascades finish.
  for (var i = 0; i < 12; i++) {
    await tester.pump(const Duration(milliseconds: 250));
  }
}

double _luminance(Color c) {
  double ch(double v) => v <= 0.03928 ? v / 12.92 : math.pow((v + 0.055) / 1.055, 2.4).toDouble();
  return 0.2126 * ch(c.r) + 0.7152 * ch(c.g) + 0.0722 * ch(c.b);
}

double _contrast(Color a, Color b) {
  final la = _luminance(a), lb = _luminance(b);
  return (math.max(la, lb) + 0.05) / (math.min(la, lb) + 0.05);
}

/// The test framework draws every glyph as a 1em square, which makes text
/// far wider than on a phone. Load the app's real fonts so widths are true.
Future<void> _loadFonts() async {
  for (final (family, file) in [('Sora', 'Sora-Variable.ttf'), ('PlusJakartaSans', 'PlusJakartaSans-Variable.ttf')]) {
    final bytes = File('assets/fonts/$file').readAsBytesSync();
    await (FontLoader(family)..addFont(Future.value(ByteData.sublistView(bytes)))).load();
  }
}

void main() {
  setUpAll(_loadFonts);

  test('text colours meet WCAG contrast on the base colour in both themes', () {
    for (final theme in [AuroraTheme.light(), AuroraTheme.dark()]) {
      final p = theme.extension<AuroraPalette>()!;
      expect(_contrast(p.textPrimary, p.background), greaterThanOrEqualTo(7), reason: '${p.brightness} primary');
      expect(_contrast(p.textSecondary, p.background), greaterThanOrEqualTo(4.5), reason: '${p.brightness} secondary');
      expect(_contrast(p.textTertiary, p.background), greaterThanOrEqualTo(4.5), reason: '${p.brightness} tertiary');
      expect(_contrast(p.onBlue, p.blue), greaterThanOrEqualTo(3), reason: '${p.brightness} button label');
    }
  });

  for (final dark in [false, true]) {
    final mode = dark ? 'dark' : 'light';

    testWidgets('home fits a small phone at large text ($mode)', (tester) async {
      await _pump(tester, const HomeScreen(), dark: dark);
      await expectLater(tester, meetsGuideline(labeledTapTargetGuideline));
      await expectLater(tester, meetsGuideline(androidTapTargetGuideline));
      await tester.scrollUntilVisible(find.text('Groceries'), 300, scrollable: find.byType(Scrollable).first);
      await tester.pump(const Duration(seconds: 1));
      expect(find.text('Groceries'), findsOneWidget);
    });

    testWidgets('settings fits a small phone at large text ($mode)', (tester) async {
      await _pump(tester, const SettingsScreen(), dark: dark);
      expect(find.text('Back up notes'), findsOneWidget);
      // Theme segments: labels centred in the control.
      final track = tester.getRect(find.byType(GlassSegmented<ThemeMode>));
      for (final label in ['System', 'Light', 'Dark']) {
        expect((tester.getCenter(find.text(label)).dy - track.center.dy).abs(), lessThan(1.5), reason: label);
      }
      await expectLater(tester, meetsGuideline(labeledTapTargetGuideline));
      await expectLater(tester, meetsGuideline(androidTapTargetGuideline));
    });

    testWidgets('welcome tour fits a small phone at large text ($mode)', (tester) async {
      await _pump(tester, const OnboardingScreen(), dark: dark);
      for (var page = 0; page < 3; page++) {
        await expectLater(tester, meetsGuideline(labeledTapTargetGuideline));
        await tester.drag(find.byType(PageView), const Offset(-300, 0));
        for (var i = 0; i < 6; i++) {
          await tester.pump(const Duration(milliseconds: 200));
        }
      }
      expect(find.text('Start writing'), findsOneWidget);
    });
  }
}
