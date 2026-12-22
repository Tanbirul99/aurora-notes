import 'package:aurora_notes/core/theme/aurora_palette.dart';
import 'package:aurora_notes/core/theme/aurora_theme.dart';
import 'package:aurora_notes/data/db/app_database.dart';
import 'package:aurora_notes/data/notes_repository.dart';
import 'package:aurora_notes/features/notes/note_card.dart';
import 'package:aurora_notes/ui/glass/glass.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

Widget _wrap(Widget child, {bool dark = true}) => MaterialApp(
  theme: dark ? AuroraTheme.dark() : AuroraTheme.light(),
  home: Scaffold(body: Center(child: child)),
);

void main() {
  test('theme uses only the three Aurora hues for primary/secondary/tertiary', () {
    for (final theme in [AuroraTheme.dark(), AuroraTheme.light()]) {
      final p = theme.extension<AuroraPalette>()!;
      expect(theme.colorScheme.primary, p.blue);
      expect(theme.colorScheme.secondary, p.green);
      expect(theme.colorScheme.tertiary, p.purple);
      expect(theme.colorScheme.error, p.purple);
    }
  });

  testWidgets('GlassButton renders its label and reacts to taps', (tester) async {
    var taps = 0;
    await tester.pumpWidget(_wrap(GlassButton(label: 'Save', onPressed: () => taps++)));
    expect(find.text('Save'), findsOneWidget);
    await tester.tap(find.text('Save'));
    await tester.pumpAndSettle();
    expect(taps, 1);
  });

  testWidgets('NoteCard shows title, open items, done count and labels', (tester) async {
    final now = DateTime(2026, 12, 21, 9);
    final details = NoteDetails(
      note: Note(
        id: 1,
        title: 'Groceries',
        body: '',
        kind: NoteKind.checklist,
        tint: NoteTint.green,
        isPinned: true,
        isArchived: false,
        sortOrder: 0,
        createdAt: now,
        updatedAt: now,
      ),
      items: const [
        ChecklistItem(id: 1, noteId: 1, content: 'Basil', isChecked: false, sortOrder: 0),
        ChecklistItem(id: 2, noteId: 1, content: 'Lemons', isChecked: true, sortOrder: 1),
      ],
      labels: const [NoteLabel(id: 1, name: 'Home', tint: NoteTint.purple)],
    );
    await tester.pumpWidget(_wrap(SizedBox(width: 200, child: NoteCard(details: details)), dark: false));
    expect(find.text('Groceries'), findsOneWidget);
    expect(find.text('Basil'), findsOneWidget);
    expect(find.text('Lemons'), findsNothing);
    expect(find.text('1 done'), findsOneWidget);
    expect(find.text('Home'), findsOneWidget);

    await tester.pumpWidget(_wrap(SizedBox(width: 200, child: NoteCard(details: details, query: 'bas')), dark: false));
    expect(find.text('Basil', findRichText: true), findsOneWidget);
  });
}
