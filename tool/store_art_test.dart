// Renders the Google Play screenshots and feature graphic from the real app
// screens, filled with demo notes (never anything from your phone). Run with:
//   flutter test tool/store_art_test.dart
// It writes store/screenshots/*.png (1080×1920) and store/feature-graphic.png
// (1024×500).

import 'dart:io';
import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:aurora_notes/app/app.dart';
import 'package:aurora_notes/app/router.dart';
import 'package:aurora_notes/brand/aurora_mark.dart';
import 'package:aurora_notes/core/services/reminder_service.dart';
import 'package:aurora_notes/core/settings/theme_controller.dart';
import 'package:aurora_notes/data/db/app_database.dart';
import 'package:aurora_notes/data/notes_repository.dart';
import 'package:aurora_notes/data/providers.dart';
import 'package:aurora_notes/features/onboarding/onboarding_screen.dart';
import 'package:aurora_notes/ui/background/aurora_background.dart';
import 'package:aurora_notes/ui/glass/glass_noise.dart';
import 'package:drift/drift.dart' show driftRuntimeOptions;
import 'package:drift/native.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';

const _out = 'store';

/// Exact alarms "allowed", so the reminder sheet shows no permission hint.
class _DemoReminders extends ReminderService {
  @override
  Future<bool> canBeExact() async => true;
}
final _screens = <String, ui.Image>{};
final _shot = GlobalKey();

Future<void> _loadFonts() async {
  final artifacts = File(Platform.resolvedExecutable).parent.parent.parent; // …/bin/cache/artifacts
  final fonts = [
    ('Sora', 'assets/fonts/Sora-Variable.ttf'),
    ('PlusJakartaSans', 'assets/fonts/PlusJakartaSans-Variable.ttf'),
    ('MaterialIcons', '${artifacts.path}/material_fonts/materialicons-regular.otf'),
  ];
  for (final (family, path) in fonts) {
    final bytes = File(path).readAsBytesSync();
    await (FontLoader(family)..addFont(Future.value(ByteData.sublistView(bytes)))).load();
  }
}

/// A soft aurora landscape, used as the demo note's photo.
Future<String> _demoPhoto(Directory dir) async {
  const w = 1200.0, h = 800.0;
  final rec = ui.PictureRecorder();
  final c = Canvas(rec);
  c.drawRect(
    const Rect.fromLTWH(0, 0, w, h),
    Paint()
      ..shader = ui.Gradient.linear(const Offset(0, 0), const Offset(0, h), [
        const Color(0xFF071226),
        const Color(0xFF0B2A3A),
        const Color(0xFF123B3A),
      ], [0, 0.6, 1]),
  );
  for (final (x, y, r, col) in [
    (300.0, 260.0, 420.0, const Color(0xFF2EE6A6)),
    (800.0, 200.0, 380.0, const Color(0xFF7C5CFF)),
    (1050.0, 380.0, 300.0, const Color(0xFF3D8BFF)),
  ]) {
    c.drawCircle(
      Offset(x, y),
      r,
      Paint()
        ..blendMode = BlendMode.screen
        ..shader = ui.Gradient.radial(Offset(x, y), r, [col.withValues(alpha: 0.55), col.withValues(alpha: 0)]),
    );
  }
  final rnd = math.Random(7);
  for (var i = 0; i < 90; i++) {
    c.drawCircle(
      Offset(rnd.nextDouble() * w, rnd.nextDouble() * h * 0.55),
      rnd.nextDouble() * 1.6 + 0.4,
      Paint()..color = Colors.white.withValues(alpha: 0.4 + rnd.nextDouble() * 0.5),
    );
  }
  final hills = Path()..moveTo(0, h);
  for (var x = 0.0; x <= w; x += 20) {
    hills.lineTo(x, h * 0.72 - math.sin(x / 170) * 40 - math.sin(x / 61) * 14);
  }
  hills
    ..lineTo(w, h)
    ..close();
  c.drawPath(hills, Paint()..color = const Color(0xFF03100C));
  final img = await rec.endRecording().toImage(w.toInt(), h.toInt());
  final png = await img.toByteData(format: ui.ImageByteFormat.png);
  final file = File('${dir.path}/aurora.png')..writeAsBytesSync(png!.buffer.asUint8List());
  return file.path;
}

/// Demo notes. Returns the ids of the notes the screenshots open.
Future<Map<String, int>> _seed(NotesRepository repo, String photo) async {
  final db = repo.db;
  await db.delete(db.notes).go();
  await db.delete(db.labels).go();
  final travel = await repo.createLabel('Travel', NoteTint.green);
  final ideas = await repo.createLabel('Ideas', NoteTint.purple);
  final home = await repo.createLabel('Home', NoteTint.blue);
  final work = await repo.createLabel('Work', NoteTint.blue);

  Future<int> note(
    String title, {
    String body = '',
    List<ChecklistDraft> items = const [],
    NoteTint tint = NoteTint.none,
    bool pinned = false,
    List<int> labels = const [],
    DateTime? reminder,
    String? image,
  }) async {
    final kind = items.isEmpty ? NoteKind.text : NoteKind.checklist;
    final id = await repo.createNote(kind: kind);
    await repo.saveContent(id, title: title, body: body, kind: kind, items: items);
    if (tint != NoteTint.none) await repo.setTint([id], tint);
    if (pinned) await repo.setPinned([id], true);
    for (final l in labels) {
      await repo.setNoteLabel(id, l, true);
    }
    if (reminder != null) await repo.setReminder(id, reminder);
    if (image != null) await repo.addImage(id, image);
    return id;
  }

  final now = DateTime.now();
  final thursday = DateTime(now.year, now.month, now.day + 2, 19, 30);
  // Created oldest first, so the newest sit at the top.
  await note('Gift ideas', body: 'Mum: ceramic mug set\nSam: film camera strap\nLeo: a good field guide', tint: NoteTint.blue);
  await note('Run plan', body: 'Tue  5 km easy\nThu  intervals 6 × 400 m\nSun  long run, 12 km', tint: NoteTint.green);
  await note(
    'Launch checklist',
    items: const [
      ChecklistDraft('Final icon', checked: true),
      ChecklistDraft('Screenshots'),
      ChecklistDraft('Store listing'),
      ChecklistDraft('Privacy policy'),
    ],
    tint: NoteTint.purple,
    labels: [work],
  );
  final trip = await note(
    'Northern lights trip',
    body: 'Tromsø in late February. Pack hand warmers and the wide lens. Book the fjord cabin.',
    labels: [travel],
    image: photo,
  );
  final book = await note(
    'Book club',
    body: 'Klara and the Sun. Bring two questions about the ending, and the lemon cake.',
    tint: NoteTint.blue,
    labels: [home],
    reminder: thursday,
  );
  final groceries = await note(
    'Groceries',
    items: const [
      ChecklistDraft('Avocados'),
      ChecklistDraft('Sourdough loaf'),
      ChecklistDraft('Lemons'),
      ChecklistDraft('Fresh basil'),
      ChecklistDraft('Oat milk', checked: true),
      ChecklistDraft('Coffee beans', checked: true),
    ],
    tint: NoteTint.green,
    pinned: true,
    labels: [home],
  );
  await note(
    'Studio ideas',
    body: 'Soft light from the north window. Plants along the shelf. A record player in the corner.',
    tint: NoteTint.purple,
    pinned: true,
    labels: [ideas],
  );
  return {'groceries': groceries, 'book': book, 'trip': trip};
}

Future<void> _settle(WidgetTester tester, [Duration d = const Duration(seconds: 2)]) async {
  for (var t = Duration.zero; t < d; t += const Duration(milliseconds: 100)) {
    await tester.pump(const Duration(milliseconds: 100));
  }
}

Future<void> _capture(WidgetTester tester, String name) async {
  final boundary = _shot.currentContext!.findRenderObject()! as RenderRepaintBoundary;
  _screens[name] = (await tester.runAsync(() => boundary.toImage(pixelRatio: 3)))!;
}

/// Runs the real app on a 360×780dp phone with demo notes, then [shoot]s.
Future<void> _app(
  WidgetTester tester, {
  required bool dark,
  bool onboarded = true,
  required Future<void> Function(ProviderContainer c, Map<String, int> ids) shoot,
}) async {
  tester.view.physicalSize = const Size(1080, 2340);
  tester.view.devicePixelRatio = 3;
  tester.view.padding = const FakeViewPadding(top: 72, bottom: 48);
  tester.view.viewPadding = const FakeViewPadding(top: 72, bottom: 48);
  addTearDown(tester.view.reset);

  // ignore: invalid_use_of_visible_for_testing_member
  SharedPreferences.setMockInitialValues({
    OnboardingScreen.doneKey: onboarded,
    'theme_mode': dark ? 'dark' : 'light',
    'home_grid': true,
  });
  final tmp = Directory.systemTemp.createTempSync('aurora_store');
  final db = AppDatabase(NativeDatabase.memory());
  late Map<String, int> ids;
  late SharedPreferences prefs;
  await tester.runAsync(() async {
    await (GlassNoise.ensure(), AuroraBackground.preload()).wait;
    prefs = await SharedPreferences.getInstance();
    final photo = await _demoPhoto(tmp);
    ids = await _seed(NotesRepository(db), photo);
  });

  final container = ProviderContainer(
    overrides: [
      sharedPrefsProvider.overrideWithValue(prefs),
      databaseProvider.overrideWithValue(db),
      reminderServiceProvider.overrideWithValue(_DemoReminders()),
    ],
  );
  await tester.pumpWidget(
    RepaintBoundary(
      key: _shot,
      child: UncontrolledProviderScope(container: container, child: const AuroraApp()),
    ),
  );
  await _settle(tester, const Duration(seconds: 3));
  // Photos decode on real time, not the test clock.
  await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 800)));
  await _settle(tester, const Duration(milliseconds: 600));
  await shoot(container, ids);


  await tester.pumpWidget(const SizedBox());
  container.dispose();
  // Closed inside the test's fake clock, where its queries live.
  final closing = db.close();
  await _settle(tester, const Duration(milliseconds: 500));
  await closing;
  try {
    tmp.deleteSync(recursive: true);
  } catch (_) {}
}

// ------------------------------------------------------------ composition

Future<void> _savePng(String path, ui.Image image) async {
  final data = await image.toByteData(format: ui.ImageByteFormat.png);
  File(path)
    ..parent.createSync(recursive: true)
    ..writeAsBytesSync(data!.buffer.asUint8List());
}

void _sky(Canvas c, Size s, {double scale = 1}) {
  c.drawRect(
    Offset.zero & s,
    Paint()
      ..shader = ui.Gradient.linear(Offset.zero, Offset(s.width * 0.3, s.height), [
        const Color(0xFF05130F),
        const Color(0xFF070A1C),
      ]),
  );
  for (final (fx, fy, fr, col) in [
    (0.05, 0.05, 0.75, const Color(0xFF2EE6A6)),
    (0.95, 0.25, 0.7, const Color(0xFF3D8BFF)),
    (0.35, 0.95, 0.8, const Color(0xFF8B5CF6)),
  ]) {
    final center = Offset(s.width * fx, s.height * fy);
    final r = s.shortestSide * fr * scale;
    c.drawCircle(
      center,
      r,
      Paint()
        ..blendMode = BlendMode.screen
        ..shader = ui.Gradient.radial(center, r, [col.withValues(alpha: 0.5), col.withValues(alpha: 0)]),
    );
  }
  final rnd = math.Random(3);
  for (var i = 0; i < 60; i++) {
    c.drawCircle(
      Offset(rnd.nextDouble() * s.width, rnd.nextDouble() * s.height),
      rnd.nextDouble() * 1.4 + 0.4,
      Paint()..color = Colors.white.withValues(alpha: 0.15 + rnd.nextDouble() * 0.35),
    );
  }
}

TextPainter _text(String text, double size, {String family = 'Sora', FontWeight weight = FontWeight.w700, Color color = Colors.white, Shader? shader, double width = 960, TextAlign align = TextAlign.center}) {
  return TextPainter(
    text: TextSpan(
      text: text,
      style: TextStyle(
        fontFamily: family,
        fontSize: size,
        fontWeight: weight,
        height: 1.15,
        letterSpacing: family == 'Sora' ? -0.5 : 0,
        color: shader == null ? color : null,
        foreground: shader == null ? null : (Paint()..shader = shader),
      ),
    ),
    textAlign: align,
    textDirection: TextDirection.ltr,
  )..layout(maxWidth: width);
}

/// A phone screen with rounded corners, a hairline glass rim and a glow.
void _phone(Canvas c, ui.Image screen, Rect r, {double radius = 48}) {
  final rr = RRect.fromRectAndRadius(r, Radius.circular(radius));
  c.drawRRect(
    rr.shift(const Offset(0, 24)),
    Paint()
      ..color = Colors.black.withValues(alpha: 0.45)
      ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 40),
  );
  c.drawRRect(
    rr.inflate(10),
    Paint()
      ..shader = ui.Gradient.linear(r.topLeft, r.bottomRight, [
        const Color(0xFF2EE6A6).withValues(alpha: 0.5),
        const Color(0xFF3D8BFF).withValues(alpha: 0.4),
        const Color(0xFF8B5CF6).withValues(alpha: 0.5),
      ], [0, 0.5, 1])
      ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 24),
  );
  c.save();
  c.clipRRect(rr);
  c.drawImageRect(
    screen,
    Rect.fromLTWH(0, 0, screen.width.toDouble(), screen.height.toDouble()),
    r,
    Paint()..filterQuality = FilterQuality.high,
  );
  c.restore();
  c.drawRRect(
    rr,
    Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 3
      ..color = Colors.white.withValues(alpha: 0.35),
  );
}

Shader _titleShader(Rect r) => ui.Gradient.linear(r.topLeft, r.topRight, [
  const Color(0xFFB8FFE4),
  Colors.white,
  const Color(0xFFD9CCFF),
], [0, 0.5, 1]);

Future<void> _storeShot(String file, ui.Image screen, String title, String subtitle) async {
  const size = Size(1080, 1920);
  final rec = ui.PictureRecorder();
  final c = Canvas(rec);
  _sky(c, size);
  final t = _text(title, 76, shader: _titleShader(const Rect.fromLTWH(60, 0, 960, 80)));
  final st = _text(subtitle, 38, family: 'PlusJakartaSans', weight: FontWeight.w500, color: const Color(0xFFC9DCD5), width: 860);
  // Caption block centred in the space above the phone.
  final top = 40 + (380 - (t.height + 24 + st.height)) / 2;
  t.paint(c, Offset((size.width - t.width) / 2, top));
  st.paint(c, Offset((size.width - st.width) / 2, top + t.height + 24));
  const phoneH = 1480.0;
  final phoneW = phoneH * screen.width / screen.height;
  _phone(c, screen, Rect.fromLTWH((size.width - phoneW) / 2, 420, phoneW, phoneH), radius: 56);
  final img = await rec.endRecording().toImage(size.width.toInt(), size.height.toInt());
  await _savePng('$_out/screenshots/$file', img);
}

Future<void> _featureGraphic() async {
  const size = Size(1024, 500);
  final rec = ui.PictureRecorder();
  final c = Canvas(rec);
  _sky(c, size, scale: 1.2);

  // Two tilted phones on the right, cut off by the edge.
  void tilted(ui.Image img, Offset center, double angle, double h) {
    final w = h * img.width / img.height;
    c.save();
    c.translate(center.dx, center.dy);
    c.rotate(angle);
    _phone(c, img, Rect.fromCenter(center: Offset.zero, width: w, height: h), radius: 30);
    c.restore();
  }

  tilted(_screens['home-light']!, const Offset(985, 345), 0.12, 600);
  tilted(_screens['home-dark']!, const Offset(735, 300), -0.07, 620);

  // Mark, name and promise on the left.
  final markRect = const Rect.fromLTWH(64, 92, 120, 120);
  c.drawRRect(
    RRect.fromRectAndRadius(markRect.shift(const Offset(0, 10)), const Radius.circular(38)),
    Paint()
      ..color = const Color(0xFF3D8BFF).withValues(alpha: 0.45)
      ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 22),
  );
  c.save();
  c.clipRRect(RRect.fromRectAndRadius(markRect, const Radius.circular(38)));
  c.translate(markRect.left, markRect.top);
  const AuroraMarkPainter().paint(c, markRect.size);
  c.restore();
  final title = _text('Aurora Notes', 68, shader: _titleShader(const Rect.fromLTWH(64, 0, 420, 70)), width: 560, align: TextAlign.left);
  title.paint(c, const Offset(62, 238));
  final tag = _text(
    'Notes under glass, lit by the aurora.',
    27,
    family: 'PlusJakartaSans',
    weight: FontWeight.w500,
    color: const Color(0xFFC9DCD5),
    width: 520,
    align: TextAlign.left,
  );
  tag.paint(c, Offset(64, 238 + title.height + 14));

  final img = await rec.endRecording().toImage(size.width.toInt(), size.height.toInt());
  await _savePng('$_out/feature-graphic.png', img);
}

void main() {
  driftRuntimeOptions.dontWarnAboutMultipleDatabases = true;
  setUpAll(_loadFonts);

  testWidgets('home, light', (tester) async {
    await _app(tester, dark: false, shoot: (c, ids) => _capture(tester, 'home-light'));
  });

  testWidgets('home, dark', (tester) async {
    await _app(tester, dark: true, shoot: (c, ids) => _capture(tester, 'home-dark'));
  });

  testWidgets('checklist', (tester) async {
    await _app(
      tester,
      dark: false,
      shoot: (c, ids) async {
        c.read(routerProvider).push('/note/${ids['groceries']}');
        await _settle(tester);
        await _capture(tester, 'checklist');
      },
    );
  });

  testWidgets('search', (tester) async {
    await _app(
      tester,
      dark: true,
      shoot: (c, ids) async {
        await tester.tap(find.byType(TextField).first);
        await tester.enterText(find.byType(TextField).first, 'lemon');
        await _settle(tester);
        FocusManager.instance.primaryFocus?.unfocus();
        await _settle(tester, const Duration(milliseconds: 600));
        await _capture(tester, 'search');
      },
    );
  });

  testWidgets('reminder', (tester) async {
    await _app(
      tester,
      dark: true,
      shoot: (c, ids) async {
        c.read(routerProvider).push('/note/${ids['book']}');
        await _settle(tester);
        await tester.tap(find.bySemanticsLabel('Reminder'));
        await _settle(tester);
        await _capture(tester, 'reminder');
      },
    );
  });

  testWidgets('settings', (tester) async {
    await _app(
      tester,
      dark: false,
      shoot: (c, ids) async {
        c.read(routerProvider).push('/settings');
        await _settle(tester);
        await _capture(tester, 'settings');
      },
    );
  });

  testWidgets('welcome', (tester) async {
    await _app(tester, dark: true, onboarded: false, shoot: (c, ids) => _capture(tester, 'welcome'));
  });

  tearDownAll(() async {
    if (_screens.isEmpty) return;
    final shots = [
      ('01-home.png', 'home-light', 'Your thoughts,\nunder glass', 'Colourful notes and lists that are a joy to open.'),
      ('02-checklist.png', 'checklist', 'Lists that love\nbeing ticked', 'Done items glide away with a little burst of light.'),
      ('03-dark.png', 'home-dark', 'Beautiful after dark', 'A living aurora behind every note, in light or dark.'),
      ('04-search.png', 'search', 'Find anything, instantly', 'Search every note, list and label as you type.'),
      ('05-reminder.png', 'reminder', 'Reminders, right on time', 'Pick a moment and the note finds you.'),
      ('06-private.png', 'settings', 'Private by design', 'No account, no ads. Your notes stay on your phone.'),
      ('07-welcome.png', 'welcome', 'A calm place to think', 'Pin, colour and label in a tap. Swipe to archive.'),
    ];
    for (final (file, screen, title, subtitle) in shots) {
      final img = _screens[screen];
      if (img != null) await _storeShot(file, img, title, subtitle);
    }
    if (_screens.containsKey('home-light') && _screens.containsKey('home-dark')) await _featureGraphic();
    final raw = Platform.environment['ART_PREVIEW_DIR'];
    if (raw != null) {
      for (final MapEntry(:key, :value) in _screens.entries) {
        await _savePng('$raw/screen-$key.png', value);
      }
    }
  });
}
