import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/format/friendly_time.dart';
import '../../core/theme/aurora_palette.dart';
import '../../core/theme/tokens.dart';
import '../../data/providers.dart';
import '../../ui/glass/glass.dart';

/// What the reminder sheet decided. [when] null means "remove".
class ReminderChoice {
  const ReminderChoice(this.when);
  final DateTime? when;
}

/// Quick picks (later today, tomorrow, next week) or a custom date & time.
/// Returns null if the sheet was dismissed.
Future<ReminderChoice?> showReminderSheet(BuildContext context, {DateTime? current}) {
  return showGlassSheet<ReminderChoice>(context, builder: (_) => _ReminderSheet(current: current));
}

class _ReminderSheet extends ConsumerStatefulWidget {
  const _ReminderSheet({this.current});
  final DateTime? current;

  @override
  ConsumerState<_ReminderSheet> createState() => _ReminderSheetState();
}

class _ReminderSheetState extends ConsumerState<_ReminderSheet> {
  bool? _exact;

  @override
  void initState() {
    super.initState();
    final service = ref.read(reminderServiceProvider);
    if (service.isSupported) {
      service.canBeExact().then((v) {
        if (mounted) setState(() => _exact = v);
      });
    }
  }

  DateTime _at(DateTime day, int hour) => DateTime(day.year, day.month, day.day, hour);

  Future<void> _pickCustom() async {
    final now = DateTime.now();
    final start = widget.current ?? now.add(const Duration(hours: 1));
    final date = await showDatePicker(
      context: context,
      initialDate: start.isBefore(now) ? now : start,
      firstDate: DateTime(now.year, now.month, now.day),
      lastDate: DateTime(now.year + 5),
    );
    if (date == null || !mounted) return;
    final time = await showTimePicker(context: context, initialTime: TimeOfDay.fromDateTime(start));
    if (time == null || !mounted) return;
    final when = DateTime(date.year, date.month, date.day, time.hour, time.minute);
    if (!when.isAfter(DateTime.now())) {
      GlassToast.show(context, 'Pick a time in the future', icon: Icons.schedule_rounded);
      return;
    }
    Navigator.pop(context, ReminderChoice(when));
  }

  @override
  Widget build(BuildContext context) {
    final now = DateTime.now();
    final tomorrow = now.add(const Duration(days: 1));
    final daysToMonday = (DateTime.monday - now.weekday + 7) % 7;
    final nextWeek = now.add(Duration(days: daysToMonday == 0 ? 7 : daysToMonday));

    final options = <(IconData, String, DateTime)>[
      if (now.hour < 17) (Icons.wb_twilight_rounded, 'Later today', _at(now, 18)),
      if (now.hour >= 17 && now.hour < 22) (Icons.nights_stay_rounded, 'Tonight', _at(now, 21)),
      (Icons.wb_sunny_rounded, 'Tomorrow morning', _at(tomorrow, 8)),
      (Icons.date_range_rounded, 'Next week', _at(nextWeek, 8)),
    ];

    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        SheetTitle(
          'Remind me',
          subtitle: widget.current == null ? 'Get a notification for this note.' : 'Now set for ${FriendlyTime.reminder(widget.current!)}',
        ),
        for (final (icon, label, at) in options)
          SheetAction(
            icon: icon,
            label: label,
            detail: FriendlyTime.reminder(at).replaceFirst('Today, ', '').replaceFirst('Tomorrow, ', ''),
            tint: AuroraTint.blue,
            onTap: () => Navigator.pop(context, ReminderChoice(at)),
          ),
        SheetAction(
          icon: Icons.edit_calendar_rounded,
          label: 'Pick date & time',
          tint: AuroraTint.green,
          onTap: _pickCustom,
        ),
        if (widget.current != null)
          SheetAction(
            icon: Icons.notifications_off_outlined,
            label: 'Remove reminder',
            destructive: true,
            onTap: () => Navigator.pop(context, const ReminderChoice(null)),
          ),
        if (_exact == false) ...[
          const SizedBox(height: Space.md),
          GlassSurface(
            borderRadius: Radii.mdAll,
            blur: Blur.none,
            elevated: false,
            tint: AuroraTint.purple,
            tintStrength: 0.12,
            padding: const EdgeInsets.fromLTRB(Space.lg, Space.md, Space.sm, Space.md),
            child: Row(
              children: [
                Expanded(
                  child: Text(
                    'Reminders may arrive a few minutes late. Allow exact alarms for on-time reminders.',
                    style: Theme.of(context).textTheme.bodySmall,
                  ),
                ),
                GlassButton(
                  label: 'Allow',
                  compact: true,
                  variant: GlassButtonVariant.ghost,
                  onPressed: () async {
                    await ref.read(reminderServiceProvider).requestExact();
                    final v = await ref.read(reminderServiceProvider).canBeExact();
                    if (mounted) setState(() => _exact = v);
                  },
                ),
              ],
            ),
          ),
        ],
      ],
    );
  }
}
