import 'package:file_picker/file_picker.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart';
import 'package:material_ui/material_ui.dart';
import 'package:package_info_plus/package_info_plus.dart';

import '../../brand/aurora_mark.dart';
import '../../core/settings/theme_controller.dart';
import '../../core/theme/aurora_palette.dart';
import '../../core/theme/tokens.dart';
import '../../data/backup_service.dart';
import '../../data/providers.dart';
import '../../ui/glass/glass.dart';
import '../../ui/glass/glass_switch.dart';
import '../../ui/motion/pressable.dart';
import '../../ui/motion/staggered_entrance.dart';
import '../../ui/transitions/theme_sweep.dart';
import '../labels/label_sheets.dart';

final _appVersionProvider = FutureProvider<String>((ref) async {
  final info = await PackageInfo.fromPlatform();
  return '${info.version} (${info.buildNumber})';
});

class SettingsScreen extends ConsumerStatefulWidget {
  const SettingsScreen({super.key});

  @override
  ConsumerState<SettingsScreen> createState() => _SettingsScreenState();
}

class _SettingsScreenState extends ConsumerState<SettingsScreen> {
  bool _busy = false;

  String _notes(int n) => n == 1 ? '1 note' : '$n notes';

  Future<void> _backUp() async {
    if (_busy) return;
    setState(() => _busy = true);
    try {
      final backup = ref.read(backupServiceProvider);
      final bytes = await backup.export();
      final saved = await FilePicker.saveFile(
        fileName: backup.suggestedFileName(DateTime.now()),
        bytes: bytes,
        mimeType: 'application/json',
        dialogTitle: 'Save your Aurora Notes backup',
      );
      if (!mounted) return;
      if (saved != null || kIsWeb) {
        GlassToast.show(context, 'Backup saved', icon: Icons.cloud_done_rounded);
      }
    } catch (e) {
      if (mounted) GlassToast.show(context, 'Couldn\'t save the backup. Try another folder.', icon: Icons.error_outline_rounded);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _restore() async {
    if (_busy) return;
    final file = await FilePicker.pickFile(dialogTitle: 'Choose an Aurora Notes backup');
    if (file == null || !mounted) return;
    final backup = ref.read(backupServiceProvider);
    final Uint8List bytes;
    final BackupSummary summary;
    try {
      bytes = await file.xFile.readAsBytes();
      summary = backup.inspect(bytes);
    } on BackupFormatException catch (e) {
      if (mounted) GlassToast.show(context, e.message, icon: Icons.error_outline_rounded);
      return;
    } catch (_) {
      if (mounted) GlassToast.show(context, 'Couldn\'t read that file.', icon: Icons.error_outline_rounded);
      return;
    }
    if (!mounted) return;

    final when = summary.exportedAt == null ? '' : ' from ${DateFormat.yMMMd().format(summary.exportedAt!)}';
    final photos = summary.photos == 0 ? '' : ' and ${summary.photos} ${summary.photos == 1 ? 'photo' : 'photos'}';
    final ok = await showGlassSheet<bool>(
      context,
      builder: (ctx) => Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          SheetTitle(
            'Restore backup$when?',
            subtitle: 'Adds ${_notes(summary.notes)}$photos to this phone. Notes you already have are skipped, and nothing is deleted.',
          ),
          GlassButton(label: 'Restore', icon: Icons.settings_backup_restore_rounded, expand: true, onPressed: () => Navigator.pop(ctx, true)),
          const SizedBox(height: Space.sm),
          GlassButton(label: 'Cancel', variant: GlassButtonVariant.ghost, expand: true, onPressed: () => Navigator.pop(ctx, false)),
        ],
      ),
    );
    if (ok != true || !mounted) return;

    setState(() => _busy = true);
    try {
      final result = await backup.restore(bytes);
      await ref.read(noteActionsProvider).resyncReminders();
      if (!mounted) return;
      final skipped = result.skipped == 0 ? '' : ' · ${result.skipped} already here';
      GlassToast.show(context, 'Restored ${_notes(result.added)}$skipped', icon: Icons.settings_backup_restore_rounded);
    } catch (e) {
      if (mounted) GlassToast.show(context, 'Restore stopped part-way. Try again.', icon: Icons.error_outline_rounded);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _emptyTrash(int count) async {
    final ok = await showGlassSheet<bool>(
      context,
      builder: (ctx) => Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          SheetTitle('Empty trash?', subtitle: 'All ${_notes(count)} in trash and their photos will be gone for good. This can\'t be undone.'),
          GlassButton(label: 'Empty trash', icon: Icons.delete_forever_rounded, expand: true, onPressed: () => Navigator.pop(ctx, true)),
          const SizedBox(height: Space.sm),
          GlassButton(label: 'Cancel', variant: GlassButtonVariant.ghost, expand: true, onPressed: () => Navigator.pop(ctx, false)),
        ],
      ),
    );
    if (ok != true || !mounted) return;
    await ref.read(noteActionsProvider).emptyTrash();
    if (mounted) GlassToast.show(context, 'Trash emptied', icon: Icons.delete_sweep_rounded);
  }

  @override
  Widget build(BuildContext context) {
    final mq = MediaQuery.of(context);
    final text = Theme.of(context).textTheme;
    final p = AuroraPalette.of(context);
    final mode = ref.watch(themeModeProvider);
    final living = ref.watch(livingAuroraProvider);
    final notes = ref.watch(allNotesProvider).value ?? const [];
    final trash = notes.where((d) => d.inTrash).length;
    final labels = ref.watch(labelsProvider).value?.length ?? 0;
    final version = ref.watch(_appVersionProvider).value ?? '';

    var i = 0;
    Widget enter(Widget child) => StaggeredEntrance(index: i++, child: child);

    return Scaffold(
      backgroundColor: Colors.transparent,
      body: BackdropGroup(
        child: Stack(
          children: [
            ListView(
              physics: const BouncingScrollPhysics(parent: AlwaysScrollableScrollPhysics()),
              padding: EdgeInsets.fromLTRB(Space.lg, GlassHeader.extentOf(context) + Space.lg, Space.lg, mq.padding.bottom + Space.xxl),
              children: [
                enter(
                  _Group(
                    title: 'Appearance',
                    children: [
                      Padding(
                        padding: const EdgeInsets.fromLTRB(Space.lg, Space.md, Space.lg, Space.md),
                        child: GlassSegmented<ThemeMode>(
                          segments: const [
                            GlassSegment(ThemeMode.system, 'System', Icons.brightness_auto_rounded),
                            GlassSegment(ThemeMode.light, 'Light', Icons.light_mode_rounded),
                            GlassSegment(ThemeMode.dark, 'Dark', Icons.dark_mode_rounded),
                          ],
                          selected: mode,
                          onChanged: (m, segmentContext) {
                            if (m == mode) return;
                            AuroraThemeSweep.of(context).switchTo(m, AuroraThemeSweep.originOf(segmentContext));
                          },
                        ),
                      ),
                      _Tile(
                        icon: Icons.auto_awesome_motion_rounded,
                        tint: AuroraTint.green,
                        title: 'Living aurora',
                        subtitle: living ? 'The sky drifts slowly behind your notes.' : 'Held still. Uses a little less battery.',
                        trailing: GlassSwitch(
                          value: living,
                          semanticLabel: 'Living aurora',
                          onChanged: (v) => ref.read(livingAuroraProvider.notifier).set(v),
                        ),
                      ),
                    ],
                  ),
                ),
                enter(
                  _Group(
                    title: 'Notes',
                    children: [
                      _Tile(
                        icon: Icons.label_outline_rounded,
                        tint: AuroraTint.blue,
                        title: 'Labels',
                        subtitle: labels == 0 ? 'Create labels to sort your notes.' : '$labels ${labels == 1 ? 'label' : 'labels'}',
                        onTap: () => showManageLabelsSheet(context),
                      ),
                      _Tile(
                        icon: Icons.delete_sweep_outlined,
                        tint: AuroraTint.purple,
                        title: 'Empty trash',
                        subtitle: trash == 0 ? 'Trash is empty.' : '${_notes(trash)} · deleted for good after 7 days anyway',
                        onTap: trash == 0 ? null : () => _emptyTrash(trash),
                      ),
                    ],
                  ),
                ),
                enter(
                  _Group(
                    title: 'Backup',
                    footer: 'Backups are single files with every note, label and photo (not trash). Keep one somewhere safe, like Google Drive, to move your notes to a new phone.',
                    children: [
                      _Tile(
                        icon: Icons.cloud_upload_outlined,
                        tint: AuroraTint.blue,
                        title: 'Back up notes',
                        subtitle: 'Save a backup file',
                        trailing: _busy ? const _Spinner() : null,
                        onTap: _busy ? null : _backUp,
                      ),
                      _Tile(
                        icon: Icons.settings_backup_restore_rounded,
                        tint: AuroraTint.green,
                        title: 'Restore from backup',
                        subtitle: 'Add notes from a backup file',
                        onTap: _busy ? null : _restore,
                      ),
                    ],
                  ),
                ),
                enter(
                  _Group(
                    title: 'About',
                    children: [
                      Padding(
                        padding: const EdgeInsets.all(Space.lg),
                        child: Row(
                          children: [
                            const AuroraMark(size: 52),
                            const SizedBox(width: Space.lg),
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  AuroraGradientText('Aurora Notes', style: text.titleLarge),
                                  if (version.isNotEmpty)
                                    Text('Version $version', style: text.bodySmall?.copyWith(color: p.textTertiary)),
                                ],
                              ),
                            ),
                          ],
                        ),
                      ),
                      _Tile(
                        icon: Icons.lock_outline_rounded,
                        tint: AuroraTint.green,
                        title: 'Private by design',
                        subtitle: 'No account, no ads, no tracking. Your notes stay on this phone unless you save a backup.',
                      ),
                      _Tile(
                        icon: Icons.slideshow_rounded,
                        tint: AuroraTint.blue,
                        title: 'Replay the welcome tour',
                        onTap: () => context.push('/welcome'),
                      ),
                      _Tile(
                        icon: Icons.description_outlined,
                        tint: AuroraTint.purple,
                        title: 'Open-source licences',
                        onTap: () => showLicensePage(
                          context: context,
                          applicationName: 'Aurora Notes',
                          applicationVersion: version,
                          applicationIcon: const Padding(padding: EdgeInsets.all(Space.md), child: AuroraMark(size: 56)),
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
            const Positioned.fill(child: EdgeVeils()),
            Positioned(
              top: 0,
              left: 0,
              right: 0,
              child: GlassHeader(
                leading: GlassIconButton(icon: Icons.arrow_back_rounded, tooltip: 'Back', onPressed: () => context.pop()),
                title: AuroraGradientText('Settings', style: text.headlineSmall),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _Group extends StatelessWidget {
  const _Group({required this.title, required this.children, this.footer});

  final String title;
  final List<Widget> children;
  final String? footer;

  @override
  Widget build(BuildContext context) {
    final p = AuroraPalette.of(context);
    final text = Theme.of(context).textTheme;
    return Padding(
      padding: const EdgeInsets.only(bottom: Space.xl),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(Space.md, 0, Space.md, Space.sm),
            child: Text(title.toUpperCase(), style: text.labelSmall?.copyWith(color: p.textTertiary, letterSpacing: 1.6)),
          ),
          GlassSurface(
            borderRadius: Radii.lgAll,
            padding: const EdgeInsets.symmetric(vertical: Space.xs),
            child: Column(
              children: [
                for (var i = 0; i < children.length; i++) ...[
                  if (i > 0) Divider(height: 1, indent: 66, endIndent: Space.lg, color: p.glassBorderLight.withValues(alpha: 0.25)),
                  children[i],
                ],
              ],
            ),
          ),
          if (footer != null)
            Padding(
              padding: const EdgeInsets.fromLTRB(Space.md, Space.sm, Space.md, 0),
              child: Text(footer!, style: text.bodySmall?.copyWith(color: p.textTertiary)),
            ),
        ],
      ),
    );
  }
}

class _Tile extends StatelessWidget {
  const _Tile({required this.icon, required this.title, required this.tint, this.subtitle, this.trailing, this.onTap});

  final IconData icon;
  final String title;
  final String? subtitle;
  final AuroraTint tint;
  final Widget? trailing;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final p = AuroraPalette.of(context);
    final text = Theme.of(context).textTheme;
    final hue = p.tint(tint);
    final row = Padding(
      padding: const EdgeInsets.fromLTRB(Space.lg, Space.md, Space.md, Space.md),
      child: Row(
        children: [
          Container(
            width: 36,
            height: 36,
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(11),
              color: hue.withValues(alpha: p.isDark ? 0.18 : 0.14),
              border: Border.all(color: hue.withValues(alpha: 0.35), width: 0.8),
            ),
            child: Icon(icon, size: 19, color: p.isDark ? Color.lerp(hue, Colors.white, 0.25) : hue),
          ),
          const SizedBox(width: Space.md + 2),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(title, style: text.titleSmall),
                if (subtitle != null) ...[
                  const SizedBox(height: 2),
                  Text(subtitle!, style: text.bodySmall?.copyWith(color: p.textSecondary)),
                ],
              ],
            ),
          ),
          if (trailing != null) trailing! else if (onTap != null) Icon(Icons.chevron_right_rounded, color: p.textTertiary),
        ],
      ),
    );
    return onTap == null ? row : Pressable(onTap: onTap, pressedScale: 0.98, child: row);
  }
}

class _Spinner extends StatelessWidget {
  const _Spinner();

  @override
  Widget build(BuildContext context) {
    final p = AuroraPalette.of(context);
    return Padding(
      padding: const EdgeInsets.all(Space.sm),
      child: SizedBox.square(dimension: 20, child: CircularProgressIndicator(strokeWidth: 2.2, color: p.blue)),
    );
  }
}
