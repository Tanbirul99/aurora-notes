import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/settings/theme_controller.dart';
import '../../core/theme/aurora_palette.dart';
import '../../core/theme/tokens.dart';
import '../../ui/glass/glass.dart';
import '../../ui/motion/staggered_entrance.dart';
import '../../ui/transitions/theme_sweep.dart';

/// Living style guide: every Phase 1 component in one place, in both themes.
class ComponentsScreen extends ConsumerStatefulWidget {
  const ComponentsScreen({super.key});

  @override
  ConsumerState<ComponentsScreen> createState() => _ComponentsScreenState();
}

class _ComponentsScreenState extends ConsumerState<ComponentsScreen> {
  final _chips = <int>{0};

  void _demoSheet() {
    showGlassSheet<void>(
      context,
      builder: (ctx) {
        final text = Theme.of(ctx).textTheme;
        return Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            AuroraGradientText('Glass sheet', style: text.headlineSmall),
            const SizedBox(height: Space.sm),
            Text(
              'A floating frosted panel. The screen behind it is blurred through the glass. '
              'Drag down or tap outside to close.',
              style: text.bodyMedium,
            ),
            const SizedBox(height: Space.xl),
            const Wrap(
              spacing: Space.sm,
              runSpacing: Space.sm,
              children: [
                GlassChip(label: 'Green', tint: AuroraTint.green, showDot: true, selected: true),
                GlassChip(label: 'Blue', tint: AuroraTint.blue, showDot: true),
                GlassChip(label: 'Purple', tint: AuroraTint.purple, showDot: true),
              ],
            ),
            const SizedBox(height: Space.xl),
            GlassButton(label: 'Done', icon: Icons.check_rounded, expand: true, onPressed: () => Navigator.pop(ctx)),
          ],
        );
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    final p = AuroraPalette.of(context);
    final text = Theme.of(context).textTheme;
    final mode = ref.watch(themeModeProvider);
    final mq = MediaQuery.of(context);

    final sections = <(String, Widget)>[
      ('Palette', _PaletteSection(palette: p)),
      (
        'Theme',
        GlassSegmented<ThemeMode>(
          segments: const [
            GlassSegment(ThemeMode.system, 'Auto', Icons.brightness_auto_rounded),
            GlassSegment(ThemeMode.light, 'Light', Icons.wb_sunny_rounded),
            GlassSegment(ThemeMode.dark, 'Dark', Icons.nights_stay_rounded),
          ],
          selected: mode,
          onChanged: (m, segCtx) =>
              AuroraThemeSweep.of(context).switchTo(m, AuroraThemeSweep.originOf(segCtx)),
        ),
      ),
      (
        'Typography',
        Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            AuroraGradientText('Aurora', style: text.displayMedium),
            Text('Headline · Sora', style: text.headlineSmall),
            const SizedBox(height: Space.xs),
            Text('Title · Sora semibold', style: text.titleMedium),
            const SizedBox(height: Space.sm),
            Text(
              'Body · Plus Jakarta Sans. Comfortable for long notes, with generous line height and calm grey-green tones.',
              style: text.bodyMedium,
            ),
            const SizedBox(height: Space.sm),
            Text('LABEL · TRACKED', style: text.labelSmall),
          ],
        ),
      ),
      (
        'Buttons',
        Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Wrap(
              spacing: Space.md,
              runSpacing: Space.md,
              children: [
                GlassButton(label: 'Save', icon: Icons.check_rounded, onPressed: () {}),
                GlassButton(label: 'Share', icon: Icons.ios_share_rounded, variant: GlassButtonVariant.glass, onPressed: () {}),
                GlassButton(label: 'Cancel', variant: GlassButtonVariant.ghost, onPressed: () {}),
                const GlassButton(label: 'Disabled', compact: true),
                GlassButton(label: 'Compact', compact: true, onPressed: () {}),
              ],
            ),
            const SizedBox(height: Space.lg),
            Row(
              children: [
                GlassIconButton(icon: Icons.push_pin_outlined, tooltip: 'Pin', onPressed: () {}),
                const SizedBox(width: Space.md),
                GlassIconButton(icon: Icons.palette_outlined, tooltip: 'Colour', onPressed: () {}),
                const SizedBox(width: Space.md),
                GlassIconButton(icon: Icons.notifications_none_rounded, tooltip: 'Remind', onPressed: () {}),
                const SizedBox(width: Space.md),
                GlassIconButton(icon: Icons.add_rounded, tooltip: 'Add', filled: true, onPressed: () {}),
              ],
            ),
            const SizedBox(height: Space.lg),
            GlassButton(
              label: 'Open glass sheet',
              icon: Icons.layers_rounded,
              expand: true,
              onPressed: _demoSheet,
            ),
          ],
        ),
      ),
      (
        'Chips',
        Wrap(
          spacing: Space.sm,
          runSpacing: Space.sm,
          children: [
            for (final (i, label, tint) in const [
              (0, 'All', AuroraTint.none),
              (1, 'Ideas', AuroraTint.green),
              (2, 'Work', AuroraTint.blue),
              (3, 'Personal', AuroraTint.purple),
            ])
              GlassChip(
                label: label,
                tint: tint,
                showDot: tint != AuroraTint.none,
                selected: _chips.contains(i),
                onTap: () => setState(() => _chips.contains(i) ? _chips.remove(i) : _chips.add(i)),
              ),
          ],
        ),
      ),
      ('Search', const GlassSearchBar()),
      (
        'Glass tints',
        Row(
          children: [
            for (final (tint, name) in const [
              (AuroraTint.green, 'Green'),
              (AuroraTint.blue, 'Blue'),
              (AuroraTint.purple, 'Purple'),
            ]) ...[
              Expanded(
                child: GlassSurface(
                  tint: tint,
                  tintStrength: 0.22,
                  borderRadius: Radii.mdAll,
                  blur: Blur.soft,
                  elevated: false,
                  child: SizedBox(
                    height: 84,
                    child: Center(child: Text(name, style: text.titleSmall)),
                  ),
                ),
              ),
              if (tint != AuroraTint.purple) const SizedBox(width: Space.md),
            ],
          ],
        ),
      ),
      (
        'Floating action',
        Center(child: GlassFab(onPressed: () {})),
      ),
    ];

    return Scaffold(
      backgroundColor: Colors.transparent,
      body: BackdropGroup(
        child: Stack(
          children: [
            ListView.builder(
              physics: const BouncingScrollPhysics(parent: AlwaysScrollableScrollPhysics()),
              padding: EdgeInsets.fromLTRB(
                Space.lg,
                GlassHeader.extentOf(context) + Space.lg,
                Space.lg,
                mq.padding.bottom + Space.xxl,
              ),
              itemCount: sections.length,
              itemBuilder: (context, i) => Padding(
                padding: const EdgeInsets.only(bottom: Space.lg),
                child: StaggeredEntrance(
                  index: i,
                  child: _Section(title: sections[i].$1, child: sections[i].$2),
                ),
              ),
            ),
            const Positioned.fill(child: EdgeVeils()),
            Positioned(
              top: 0,
              left: 0,
              right: 0,
              child: GlassHeader(
                leading: GlassIconButton(
                  icon: Icons.arrow_back_rounded,
                  tooltip: 'Back',
                  onPressed: () => context.pop(),
                ),
                title: Text('Design system', style: text.titleLarge),
                actions: const [GlassThemeToggle()],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _Section extends StatelessWidget {
  const _Section({required this.title, required this.child});

  final String title;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    final p = AuroraPalette.of(context);
    return GlassSurface(
      borderRadius: Radii.lgAll,
      blur: Blur.medium,
      padding: const EdgeInsets.all(Space.xl - 4),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(
            title.toUpperCase(),
            style: Theme.of(context).textTheme.labelSmall?.copyWith(color: p.textTertiary, letterSpacing: 1.6),
          ),
          const SizedBox(height: Space.lg),
          child,
        ],
      ),
    );
  }
}

class _PaletteSection extends StatelessWidget {
  const _PaletteSection({required this.palette});

  final AuroraPalette palette;

  static String _hex(Color c) =>
      '#${(c.toARGB32() & 0xFFFFFF).toRadixString(16).padLeft(6, '0').toUpperCase()}';

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    final swatches = [
      (palette.green, 'Green', 'Vibe · glow'),
      (palette.blue, 'Blue', 'Every button'),
      (palette.purple, 'Purple', 'Mix · effect'),
    ];
    return Column(
      children: [
        Row(
          children: [
            for (final (color, name, role) in swatches)
              Expanded(
                child: Column(
                  children: [
                    Container(
                      width: 62,
                      height: 62,
                      decoration: BoxDecoration(
                        shape: BoxShape.circle,
                        gradient: RadialGradient(
                          center: const Alignment(-0.35, -0.4),
                          colors: [Color.lerp(color, Colors.white, 0.35)!, color],
                        ),
                        boxShadow: [BoxShadow(color: color.withValues(alpha: 0.55), blurRadius: 22, offset: const Offset(0, 6))],
                      ),
                    ),
                    const SizedBox(height: Space.md),
                    Text(name, style: text.titleSmall),
                    Text(role, style: text.bodySmall),
                    const SizedBox(height: 2),
                    Text(_hex(color), style: text.labelSmall?.copyWith(color: palette.textTertiary)),
                  ],
                ),
              ),
          ],
        ),
        const SizedBox(height: Space.lg),
        Container(
          height: 10,
          decoration: BoxDecoration(
            borderRadius: Radii.pillAll,
            gradient: LinearGradient(colors: palette.spectrum),
            boxShadow: [BoxShadow(color: palette.blue.withValues(alpha: 0.4), blurRadius: 12)],
          ),
        ),
      ],
    );
  }
}
