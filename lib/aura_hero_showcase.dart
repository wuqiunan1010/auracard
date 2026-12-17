import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';

class AuraHeroShowcase extends StatefulWidget {
  const AuraHeroShowcase({
    super.key,
    required this.height,
    required this.loop,
    required this.onSelectPrompt,
  });

  final double height;
  final bool loop;
  final ValueChanged<String> onSelectPrompt;

  @override
  State<AuraHeroShowcase> createState() => _AuraHeroShowcaseState();
}

class _AuraHeroShowcaseState extends State<AuraHeroShowcase>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller = AnimationController(
    vsync: this,
    duration: const Duration(seconds: 8),
    value: 0.18,
  );

  bool get _shouldAnimate =>
      widget.loop && !MediaQuery.disableAnimationsOf(context);

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _syncMotion();
  }

  @override
  void didUpdateWidget(covariant AuraHeroShowcase oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.loop != widget.loop) _syncMotion();
  }

  void _syncMotion() {
    if (_shouldAnimate) {
      if (!_controller.isAnimating) _controller.repeat();
    } else {
      _controller.stop();
    }
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    final dark = theme.brightness == Brightness.dark;
    final compact = widget.height < 165;

    return Semantics(
      container: true,
      explicitChildNodes: true,
      label: 'AuraCard 动态卡片交互展示',
      child: DecoratedBox(
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(16),
          boxShadow: dark
              ? null
              : [
                  BoxShadow(
                    color: colors.onSurface.withValues(alpha: 0.055),
                    blurRadius: 18,
                    offset: const Offset(0, 6),
                  ),
                  BoxShadow(
                    color: colors.onSurface.withValues(alpha: 0.025),
                    blurRadius: 3,
                    offset: const Offset(0, 1),
                  ),
                ],
        ),
        child: ClipRRect(
          borderRadius: BorderRadius.circular(16),
          child: Container(
            width: double.infinity,
            height: widget.height,
            decoration: BoxDecoration(
              gradient: dark
                  ? null
                  : const LinearGradient(
                      begin: Alignment.topLeft,
                      end: Alignment.bottomRight,
                      colors: [Color(0xFFFFFFFF), Color(0xFFF6F3FA)],
                    ),
              color: dark ? colors.surfaceContainer : null,
              borderRadius: BorderRadius.circular(16),
              border: Border.all(color: colors.outlineVariant),
            ),
          child: AnimatedBuilder(
            animation: _controller,
            builder: (context, _) {
              final t = _controller.value;
              final phase = t * math.pi * 2;
              final floatA = math.sin(phase) * (compact ? 3.0 : 5.0);
              final floatB = math.cos(phase) * (compact ? 3.5 : 5.5);
              final floatC = math.sin(phase + 1.8) * (compact ? 2.5 : 4.5);
              final pulse = 0.5 + 0.5 * math.sin(phase * 2);

              return LayoutBuilder(
                builder: (context, constraints) {
                  final width = constraints.maxWidth;
                  final height = constraints.maxHeight;
                  return Stack(
                    children: [
                      Positioned.fill(
                        child: CustomPaint(
                          painter: _AuraBackdropPainter(
                            t: t,
                            primary: colors.primary,
                            surface: colors.surface,
                            outline: colors.outlineVariant,
                            dark: dark,
                          ),
                        ),
                      ),
                      Positioned(
                        left: width * 0.05,
                        top: height * (compact ? 0.11 : 0.13) + floatA,
                        child: Transform.rotate(
                          angle: -0.03 + math.sin(phase) * 0.012,
                          child: _MiniWeatherPill(
                            compact: compact,
                            pulse: pulse,
                            onTap: () => widget.onSelectPrompt('展示天气演示卡。'),
                          ),
                        ),
                      ),
                      Positioned(
                        right: width * 0.05,
                        top: height * (compact ? 0.18 : 0.22) + floatB,
                        child: Transform.rotate(
                          angle: 0.025 + math.cos(phase) * 0.012,
                          child: _MiniScheduleCard(
                            compact: compact,
                            progress: 0.35 + 0.55 * (0.5 - 0.5 * math.cos(phase)),
                            onTap: () => widget.onSelectPrompt(
                              '帮我安排一个周末杭州行程时间轴。',
                            ),
                          ),
                        ),
                      ),
                      Positioned(
                        left: width * 0.09,
                        bottom: height * (compact ? 0.11 : 0.13) + floatC,
                        child: Transform.rotate(
                          angle: 0.018 - math.sin(phase) * 0.01,
                          child: _MiniChartCard(
                            compact: compact,
                            phase: phase,
                            onTap: () => widget.onSelectPrompt(
                              '帮我画一张周末旅行预算占比图表。',
                            ),
                          ),
                        ),
                      ),
                      Positioned(
                        right: 12,
                        bottom: 10,
                        child: Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 9,
                            vertical: 4,
                          ),
                          decoration: BoxDecoration(
                            color: colors.surface.withValues(
                              alpha: dark ? 0.80 : 0.88,
                            ),
                            borderRadius: BorderRadius.circular(999),
                            border: Border.all(
                              color: colors.outlineVariant.withValues(
                                alpha: 0.8,
                              ),
                            ),
                          ),
                          child: Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Icon(
                                Icons.auto_awesome_rounded,
                                size: 12,
                                color: colors.primary.withValues(
                                  alpha: 0.65 + 0.35 * pulse,
                                ),
                              ),
                              const SizedBox(width: 5),
                              Text(
                                '对话即卡片 · 点击试玩',
                                style: TextStyle(
                                  color: colors.onSurfaceVariant,
                                  fontSize: 11,
                                  fontWeight: FontWeight.w500,
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                    ],
                  );
                },
              );
            },
          ),
        ),
      ),
      ),
    );
  }
}

class _MiniWeatherPill extends StatelessWidget {
  const _MiniWeatherPill({
    required this.compact,
    required this.pulse,
    required this.onTap,
  });

  final bool compact;
  final double pulse;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    final dark = theme.brightness == Brightness.dark;
    return _HeroMiniSurface(
      onTap: onTap,
      child: Padding(
        padding: EdgeInsets.symmetric(
          horizontal: compact ? 10 : 12,
          vertical: compact ? 6 : 8,
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(
              Icons.wb_sunny_outlined,
              size: compact ? 16 : 18,
              color: dark
                  ? const Color(0xFFE0A96D)
                  : const Color(0xFFCA932B),
            ),
            const SizedBox(width: 7),
            Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(
                  '杭州 · 22°C',
                  style: TextStyle(
                    color: colors.onSurface,
                    fontSize: compact ? 11.5 : 12.5,
                    fontWeight: FontWeight.w600,
                  ),
                ),
                Text(
                  '晴朗微风',
                  style: TextStyle(
                    color: colors.onSurfaceVariant,
                    fontSize: compact ? 10 : 10.5,
                  ),
                ),
              ],
            ),
            SizedBox(width: compact ? 6 : 10),
            Container(
              width: 6,
              height: 6,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                color: colors.primary.withValues(alpha: 0.45 + 0.55 * pulse),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _MiniScheduleCard extends StatelessWidget {
  const _MiniScheduleCard({
    required this.compact,
    required this.progress,
    required this.onTap,
  });

  final bool compact;
  final double progress;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    final width = compact ? 132.0 : 154.0;
    return _HeroMiniSurface(
      highlighted: true,
      onTap: onTap,
      child: SizedBox(
        width: width,
        child: Padding(
          padding: EdgeInsets.all(compact ? 8 : 10),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisSize: MainAxisSize.min,
            children: [
              Row(
                children: [
                  Icon(
                    Icons.timeline_rounded,
                    size: 14,
                    color: colors.primary,
                  ),
                  const SizedBox(width: 5),
                  Expanded(
                    child: Text(
                      '行程时间轴',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        color: colors.onSurface,
                        fontSize: compact ? 11 : 12,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ),
                ],
              ),
              SizedBox(height: compact ? 5 : 7),
              ClipRRect(
                borderRadius: BorderRadius.circular(4),
                child: LinearProgressIndicator(
                  value: progress,
                  minHeight: 4,
                  color: colors.primary,
                  backgroundColor: colors.outlineVariant.withValues(alpha: 0.6),
                ),
              ),
              SizedBox(height: compact ? 5 : 6),
              Row(
                children: [
                  Icon(
                    Icons.check_circle_rounded,
                    size: 12,
                    color: colors.primary,
                  ),
                  const SizedBox(width: 4),
                  Expanded(
                    child: Text(
                      '09:00 西湖漫步',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        color: colors.onSurfaceVariant,
                        fontSize: compact ? 10 : 11,
                      ),
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _MiniChartCard extends StatelessWidget {
  const _MiniChartCard({
    required this.compact,
    required this.phase,
    required this.onTap,
  });

  final bool compact;
  final double phase;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    final dark = theme.brightness == Brightness.dark;
    final bars = [
      (0.55 + 0.35 * math.sin(phase), colors.primary),
      (
        0.45 + 0.35 * math.sin(phase + 1.2),
        dark ? const Color(0xFF7CB9A8) : const Color(0xFF3E8473),
      ),
      (
        0.50 + 0.35 * math.sin(phase + 2.4),
        dark ? const Color(0xFFE0A96D) : const Color(0xFFC07D3A),
      ),
    ];

    return _HeroMiniSurface(
      onTap: onTap,
      child: Padding(
        padding: EdgeInsets.symmetric(
          horizontal: compact ? 9 : 11,
          vertical: compact ? 7 : 9,
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.end,
          children: [
            Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(
                  '预算洞察',
                  style: TextStyle(
                    color: colors.onSurface,
                    fontSize: compact ? 11 : 12,
                    fontWeight: FontWeight.w600,
                  ),
                ),
                Text(
                  '实时图表',
                  style: TextStyle(
                    color: colors.onSurfaceVariant,
                    fontSize: compact ? 9.5 : 10.5,
                  ),
                ),
              ],
            ),
            const SizedBox(width: 10),
            SizedBox(
              height: compact ? 22 : 28,
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.end,
                children: [
                  for (final (index, (factor, color)) in bars.indexed) ...[
                    if (index > 0) const SizedBox(width: 4),
                    Container(
                      width: 6,
                      height: (compact ? 20 : 26) * factor.clamp(0.25, 1.0),
                      decoration: BoxDecoration(
                        color: color,
                        borderRadius: BorderRadius.circular(3),
                      ),
                    ),
                  ],
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _HeroMiniSurface extends StatelessWidget {
  const _HeroMiniSurface({
    required this.child,
    required this.onTap,
    this.highlighted = false,
  });

  final Widget child;
  final VoidCallback onTap;
  final bool highlighted;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    final dark = theme.brightness == Brightness.dark;
    final radius = BorderRadius.circular(13);

    return DecoratedBox(
      decoration: BoxDecoration(
        borderRadius: radius,
        boxShadow: dark
            ? null
            : [
                BoxShadow(
                  color: colors.onSurface.withValues(alpha: 0.07),
                  blurRadius: 12,
                  offset: const Offset(0, 4),
                ),
              ],
      ),
      child: Material(
        color: highlighted
            ? Color.alphaBlend(
                colors.primary.withValues(alpha: dark ? 0.14 : 0.06),
                dark ? colors.surface.withValues(alpha: 0.92) : Colors.white,
              )
            : dark
            ? colors.surface.withValues(alpha: 0.88)
            : Colors.white.withValues(alpha: 0.96),
        elevation: 0,
        shape: RoundedRectangleBorder(
          borderRadius: radius,
          side: BorderSide(
            color: highlighted
                ? colors.primary.withValues(alpha: dark ? 0.55 : 0.40)
                : colors.outlineVariant,
          ),
        ),
        clipBehavior: Clip.antiAlias,
        child: InkWell(onTap: onTap, borderRadius: radius, child: child),
      ),
    );
  }
}

class _AuraBackdropPainter extends CustomPainter {
  const _AuraBackdropPainter({
    required this.t,
    required this.primary,
    required this.surface,
    required this.outline,
    required this.dark,
  });

  final double t;
  final Color primary;
  final Color surface;
  final Color outline;
  final bool dark;

  @override
  void paint(Canvas canvas, Size size) {
    final phase = t * math.pi * 2;
    final blobs = [
      (
        Offset(
          size.width * (0.24 + 0.08 * math.cos(phase)),
          size.height * (0.30 + 0.10 * math.sin(phase)),
        ),
        size.width * 0.42,
        primary.withValues(alpha: dark ? 0.24 : 0.18),
      ),
      (
        Offset(
          size.width * (0.76 + 0.07 * math.sin(phase)),
          size.height * (0.64 + 0.12 * math.cos(phase)),
        ),
        size.width * 0.38,
        (dark ? const Color(0xFF7CB9A8) : const Color(0xFF3E8473)).withValues(
          alpha: dark ? 0.18 : 0.14,
        ),
      ),
      (
        Offset(
          size.width * (0.54 + 0.06 * math.sin(phase + 1.5)),
          size.height * (0.22 + 0.08 * math.cos(phase + 1.5)),
        ),
        size.width * 0.30,
        (dark ? const Color(0xFFE0A96D) : const Color(0xFFCA932B)).withValues(
          alpha: dark ? 0.16 : 0.13,
        ),
      ),
    ];

    for (final (center, radius, color) in blobs) {
      final rect = Rect.fromCircle(center: center, radius: radius);
      canvas.drawCircle(
        center,
        radius,
        Paint()
          ..shader = RadialGradient(
            colors: [color, color.withValues(alpha: 0)],
          ).createShader(rect),
      );
    }

    final dotPaint = Paint()..color = outline.withValues(alpha: 0.35);
    const step = 22.0;
    for (var x = 14.0; x < size.width; x += step) {
      for (var y = 14.0; y < size.height; y += step) {
        canvas.drawCircle(Offset(x, y), 0.85, dotPaint);
      }
    }

    final wave = Path();
    for (var i = 0; i <= 28; i++) {
      final ratio = i / 28;
      final x = size.width * ratio;
      final y =
          size.height * 0.54 +
          math.sin(ratio * math.pi * 2.4 + phase) * (size.height * 0.09);
      if (i == 0) {
        wave.moveTo(x, y);
      } else {
        wave.lineTo(x, y);
      }
    }
    canvas.drawPath(
      wave,
      Paint()
        ..color = primary.withValues(alpha: dark ? 0.25 : 0.18)
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.4,
    );
  }

  @override
  bool shouldRepaint(covariant _AuraBackdropPainter oldDelegate) =>
      oldDelegate.t != t ||
      oldDelegate.primary != primary ||
      oldDelegate.dark != dark;
}
