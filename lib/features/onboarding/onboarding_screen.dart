import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/settings/theme_controller.dart';
import '../../core/theme/aurora_palette.dart';
import '../../core/theme/tokens.dart';
import '../../ui/glass/glass.dart';
import 'illustrations.dart';

/// Three-page welcome tour, shown on first launch.
class OnboardingScreen extends ConsumerStatefulWidget {
  const OnboardingScreen({super.key});

  static const doneKey = 'onboarded_v1';

  @override
  ConsumerState<OnboardingScreen> createState() => _OnboardingScreenState();
}

class _Page {
  const _Page(this.title, this.body, this.art);
  final String title;
  final String body;
  final Widget Function(ValueListenable<double> offset) art;
}

class _OnboardingScreenState extends ConsumerState<OnboardingScreen> {
  final _pages = PageController();
  final _offset = ValueNotifier<double>(0);

  static final _content = [
    _Page(
      'Thoughts, under glass',
      'Notes and checklists that float over a living aurora. Write fast, it saves as you type.',
      (o) => CaptureArt(offset: o, page: 0),
    ),
    _Page(
      'Colour, labels, search',
      'Tint a note green, blue or purple, sort with labels, and find anything in an instant.',
      (o) => OrganiseArt(offset: o, page: 1),
    ),
    _Page(
      'Remember at the right moment',
      'Set a reminder on any note. Pin what matters, archive the rest, undo anything.',
      (o) => RemindArt(offset: o, page: 2),
    ),
  ];

  int get _index => _offset.value.round();

  @override
  void initState() {
    super.initState();
    _pages.addListener(() => _offset.value = _pages.page ?? 0);
  }

  @override
  void dispose() {
    _pages.dispose();
    _offset.dispose();
    super.dispose();
  }

  Future<void> _finish() async {
    HapticFeedback.mediumImpact();
    await ref.read(sharedPrefsProvider).setBool(OnboardingScreen.doneKey, true);
    if (mounted) context.go('/');
  }

  void _next() {
    if (_index >= _content.length - 1) {
      _finish();
    } else {
      _pages.nextPage(duration: Motion.slow, curve: Motion.emphasized);
    }
  }

  @override
  Widget build(BuildContext context) {
    final mq = MediaQuery.of(context);
    final text = Theme.of(context).textTheme;
    final p = AuroraPalette.of(context);
    return Scaffold(
      backgroundColor: Colors.transparent,
      body: BackdropGroup(
        child: Padding(
          padding: EdgeInsets.only(top: mq.padding.top, bottom: mq.padding.bottom),
          child: Column(
            children: [
              SizedBox(
                height: 56,
                child: Row(
                  children: [
                    const SizedBox(width: Space.lg),
                    const GlassThemeToggle(),
                    const Spacer(),
                    ValueListenableBuilder(
                      valueListenable: _offset,
                      builder: (context, o, child) => AnimatedOpacity(
                        opacity: o < _content.length - 1.5 ? 1 : 0,
                        duration: Motion.fast,
                        child: IgnorePointer(ignoring: o >= _content.length - 1.5, child: child),
                      ),
                      child: GlassButton(label: 'Skip', variant: GlassButtonVariant.ghost, compact: true, onPressed: _finish),
                    ),
                    const SizedBox(width: Space.sm),
                  ],
                ),
              ),
              Expanded(
                child: PageView.builder(
                  controller: _pages,
                  itemCount: _content.length,
                  itemBuilder: (context, i) {
                    final page = _content[i];
                    return LayoutBuilder(
                      builder: (context, c) => Column(
                        children: [
                          Expanded(child: Center(child: page.art(_offset))),
                          Padding(
                            padding: const EdgeInsets.symmetric(horizontal: Space.xl),
                            child: ValueListenableBuilder(
                              valueListenable: _offset,
                              builder: (context, o, child) {
                                // Text drifts slower than the page: gentle parallax.
                                final d = (o - i).clamp(-1.0, 1.0);
                                return Opacity(
                                  opacity: (1 - d.abs() * 1.4).clamp(0.0, 1.0),
                                  child: Transform.translate(offset: Offset(d * c.maxWidth * 0.25, 0), child: child),
                                );
                              },
                              child: Column(
                                children: [
                                  AuroraGradientText(page.title, style: text.headlineMedium, textAlign: TextAlign.center),
                                  const SizedBox(height: Space.md),
                                  Text(
                                    page.body,
                                    textAlign: TextAlign.center,
                                    style: text.bodyLarge?.copyWith(color: p.textSecondary),
                                  ),
                                ],
                              ),
                            ),
                          ),
                          const SizedBox(height: Space.xl),
                        ],
                      ),
                    );
                  },
                ),
              ),
              ValueListenableBuilder(
                valueListenable: _offset,
                builder: (context, o, _) => _Dots(count: _content.length, position: o),
              ),
              const SizedBox(height: Space.xl),
              Padding(
                padding: const EdgeInsets.fromLTRB(Space.xl, 0, Space.xl, Space.lg),
                child: ValueListenableBuilder(
                  valueListenable: _offset,
                  builder: (context, o, _) {
                    final last = o.round() >= _content.length - 1;
                    return GlassButton(
                      label: last ? 'Start writing' : 'Next',
                      icon: last ? Icons.auto_awesome_rounded : Icons.arrow_forward_rounded,
                      expand: true,
                      onPressed: _next,
                    );
                  },
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _Dots extends StatelessWidget {
  const _Dots({required this.count, required this.position});
  final int count;
  final double position;

  @override
  Widget build(BuildContext context) {
    final p = AuroraPalette.of(context);
    return Row(
      mainAxisAlignment: MainAxisAlignment.center,
      children: [
        for (var i = 0; i < count; i++)
          Builder(
            builder: (context) {
              final near = (1 - (position - i).abs()).clamp(0.0, 1.0);
              return Container(
                margin: const EdgeInsets.symmetric(horizontal: 4),
                width: 8 + 22 * near,
                height: 8,
                decoration: BoxDecoration(
                  borderRadius: Radii.pillAll,
                  color: Color.lerp(p.textTertiary.withValues(alpha: 0.5), Colors.transparent, near),
                  gradient: near > 0.05 ? LinearGradient(colors: [for (final c in p.spectrum) c.withValues(alpha: near)]) : null,
                  boxShadow: near > 0.5 ? [BoxShadow(color: p.blue.withValues(alpha: 0.5 * near), blurRadius: 10)] : null,
                ),
              );
            },
          ),
      ],
    );
  }
}
