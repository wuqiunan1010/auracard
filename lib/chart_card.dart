import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';

import 'card_data.dart';
import 'card_shell.dart';

class ChartCard extends StatefulWidget {
  const ChartCard({
    super.key,
    required this.data,
    required this.onChanged,
  });

  final Json data;
  final ValueChanged<Json>? onChanged;

  @override
  State<ChartCard> createState() => _ChartCardState();
}

class _ChartCardState extends State<ChartCard> {
  late String _kind = widget.data['kind'] as String? ?? 'bar';

  @override
  void didUpdateWidget(covariant ChartCard oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.data['kind'] != widget.data['kind']) {
      _kind = widget.data['kind'] as String? ?? 'bar';
    }
  }

  void _selectIndex(int index) {
    final current = widget.data['selectedIndex'] as int?;
    final next = current == index ? null : index;
    widget.onChanged?.call({
      ...widget.data,
      'kind': _kind,
      'selectedIndex': ?next,
      if (next == null) ...{'selectedIndex': null}..remove('selectedIndex'),
    });
  }

  void _setKind(String kind) {
    setState(() => _kind = kind);
    widget.onChanged?.call({...widget.data, 'kind': kind});
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    final dark = theme.brightness == Brightness.dark;
    final series = (widget.data['series'] as List).cast<Map>();
    final unit = widget.data['unit'] as String? ?? '';
    final summary = widget.data['summary'] as String?;
    final selectedIndex = widget.data['selectedIndex'] as int?;
    final total = series.fold<double>(
      0,
      (sum, row) => sum + math.max(0, (row['value'] as num).toDouble()),
    );
    final palette = _seriesPalette(colors.primary, dark, series.length);
    final reduced = MediaQuery.disableAnimationsOf(context);

    final selected =
        selectedIndex != null &&
            selectedIndex >= 0 &&
            selectedIndex < series.length
        ? series[selectedIndex]
        : null;

    return SelectionContainer.disabled(
      child: CardPanel(
        title: widget.data['title'] as String,
        icon: switch (_kind) {
          'line' => Icons.show_chart_rounded,
          'donut' => Icons.donut_large_rounded,
          _ => Icons.bar_chart_rounded,
        },
        trailing: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            for (final (kind, icon, tip) in const [
              ('bar', Icons.bar_chart_rounded, '柱状图'),
              ('line', Icons.show_chart_rounded, '折线图'),
              ('donut', Icons.donut_large_rounded, '环形图'),
            ])
              InkWell(
                borderRadius: BorderRadius.circular(8),
                onTap: () => _setKind(kind),
                child: Tooltip(
                  message: tip,
                  child: Container(
                    padding: const EdgeInsets.all(5),
                    decoration: BoxDecoration(
                      borderRadius: BorderRadius.circular(8),
                      color: _kind == kind
                          ? colors.primary.withValues(alpha: dark ? 0.24 : 0.14)
                          : null,
                    ),
                    child: Icon(
                      icon,
                      size: 16,
                      color: _kind == kind
                          ? colors.primary
                          : colors.onSurfaceVariant,
                    ),
                  ),
                ),
              ),
          ],
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            if (selected != null) ...[
              Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: 11,
                  vertical: 7,
                ),
                decoration: BoxDecoration(
                  color: Color.alphaBlend(
                    palette[selectedIndex!].withValues(alpha: dark ? 0.16 : 0.10),
                    colors.surface,
                  ),
                  borderRadius: BorderRadius.circular(10),
                  border: Border.all(
                    color: palette[selectedIndex].withValues(alpha: 0.45),
                  ),
                ),
                child: Row(
                  children: [
                    Container(
                      width: 8,
                      height: 8,
                      decoration: BoxDecoration(
                        shape: BoxShape.circle,
                        color: palette[selectedIndex],
                      ),
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Text(
                        selected['label'] as String,
                        style: TextStyle(
                          color: colors.onSurface,
                          fontSize: 13,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ),
                    Text(
                      '${formatCardNumber(selected['value'] as num)}$unit'
                      '${total > 0 ? ' · ${(math.max(0, (selected['value'] as num).toDouble()) / total * 100).round()}%' : ''}',
                      style: TextStyle(
                        color: colors.primary,
                        fontSize: 13,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 10),
            ],
            TweenAnimationBuilder<double>(
              key: ValueKey(_kind),
              tween: Tween(begin: 0, end: 1),
              duration: reduced
                  ? Duration.zero
                  : const Duration(milliseconds: 620),
              curve: Curves.easeOutCubic,
              builder: (context, progress, _) => LayoutBuilder(
                builder: (context, constraints) {
                  final height = _kind == 'donut' ? 164.0 : 156.0;
                  return GestureDetector(
                    behavior: HitTestBehavior.opaque,
                    onTapUp: (details) {
                      final hit = _hitTest(
                        details.localPosition,
                        Size(constraints.maxWidth, height),
                        series,
                        _kind,
                        total,
                      );
                      if (hit != null) _selectIndex(hit);
                    },
                    child: SizedBox(
                      width: constraints.maxWidth,
                      height: height,
                      child: CustomPaint(
                        painter: _ChartPainter(
                          kind: _kind,
                          series: series,
                          palette: palette,
                          selectedIndex: selectedIndex,
                          progress: progress,
                          gridColor: colors.outlineVariant.withValues(
                            alpha: 0.55,
                          ),
                          labelColor: colors.onSurfaceVariant,
                          surfaceColor: colors.surfaceContainer,
                        ),
                      ),
                    ),
                  );
                },
              ),
            ),
            const SizedBox(height: 10),
            Wrap(
              spacing: 6,
              runSpacing: 6,
              children: [
                for (final (index, row) in series.indexed)
                  InkWell(
                    borderRadius: BorderRadius.circular(999),
                    onTap: () => _selectIndex(index),
                    child: Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 9,
                        vertical: 4,
                      ),
                      decoration: BoxDecoration(
                        borderRadius: BorderRadius.circular(999),
                        color: selectedIndex == index
                            ? palette[index].withValues(
                                alpha: dark ? 0.22 : 0.14,
                              )
                            : colors.surface,
                        border: Border.all(
                          color: selectedIndex == index
                              ? palette[index]
                              : colors.outlineVariant.withValues(alpha: 0.8),
                        ),
                      ),
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Container(
                            width: 7,
                            height: 7,
                            decoration: BoxDecoration(
                              shape: BoxShape.circle,
                              color: palette[index],
                            ),
                          ),
                          const SizedBox(width: 5),
                          Text(
                            '${row['label']} ${formatCardNumber(row['value'] as num)}$unit',
                            style: TextStyle(
                              color: colors.onSurface,
                              fontSize: 12,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
              ],
            ),
            if (summary != null) ...[
              const SizedBox(height: 10),
              Text(
                summary,
                style: TextStyle(
                  color: colors.onSurfaceVariant,
                  fontSize: 13,
                  height: 1.45,
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }

  static List<Color> _seriesPalette(Color primary, bool dark, int count) {
    final base = dark
        ? const [
            Color(0xFFC1B5D4),
            Color(0xFF7CB9A8),
            Color(0xFFE0A96D),
            Color(0xFF8AAFD4),
            Color(0xFFE08C85),
            Color(0xFFB5C98B),
            Color(0xFFD6A3C2),
            Color(0xFF89C4D7),
          ]
        : [
            primary,
            const Color(0xFF3E8473),
            const Color(0xFFC07D3A),
            const Color(0xFF4C77A6),
            const Color(0xFFB85C54),
            const Color(0xFF6B8A47),
            const Color(0xFF9C5E86),
            const Color(0xFF3F889E),
          ];
    return [for (var i = 0; i < count; i++) base[i % base.length]];
  }

  static int? _hitTest(
    Offset pos,
    Size size,
    List<Map> series,
    String kind,
    double total,
  ) {
    if (kind == 'donut') {
      final center = Offset(size.width / 2, size.height / 2);
      final radius = math.min(size.width, size.height) * 0.42;
      final dist = (pos - center).distance;
      if (dist < radius * 0.42 || dist > radius * 1.15 || total <= 0) {
        return null;
      }
      var angle = math.atan2(pos.dy - center.dy, pos.dx - center.dx);
      angle += math.pi / 2;
      if (angle < 0) angle += math.pi * 2;
      var start = 0.0;
      for (final (index, row) in series.indexed) {
        final value = math.max(0, (row['value'] as num).toDouble());
        final sweep = value / total * math.pi * 2;
        if (angle >= start && angle <= start + sweep) return index;
        start += sweep;
      }
      return null;
    }

    final slot = size.width / series.length;
    final index = (pos.dx / slot).floor();
    if (index < 0 || index >= series.length) return null;
    return index;
  }
}

class _ChartPainter extends CustomPainter {
  const _ChartPainter({
    required this.kind,
    required this.series,
    required this.palette,
    required this.selectedIndex,
    required this.progress,
    required this.gridColor,
    required this.labelColor,
    required this.surfaceColor,
  });

  final String kind;
  final List<Map> series;
  final List<Color> palette;
  final int? selectedIndex;
  final double progress;
  final Color gridColor;
  final Color labelColor;
  final Color surfaceColor;

  @override
  void paint(Canvas canvas, Size size) {
    if (kind == 'donut') {
      _paintDonut(canvas, size);
      return;
    }

    const bottomPad = 24.0;
    const topPad = 14.0;
    final chartHeight = size.height - bottomPad - topPad;
    final values = [for (final row in series) (row['value'] as num).toDouble()];
    final maxVal = math.max(1.0, values.reduce(math.max));
    final minVal = math.min(0.0, values.reduce(math.min));
    final range = math.max(1.0, maxVal - minVal);

    final gridPaint = Paint()
      ..color = gridColor
      ..strokeWidth = 1;
    for (var i = 0; i <= 3; i++) {
      final y = topPad + chartHeight * i / 3;
      canvas.drawLine(Offset(0, y), Offset(size.width, y), gridPaint);
    }

    final slot = size.width / series.length;
    if (kind == 'bar') {
      final barWidth = math.min(34.0, slot * 0.56);
      final zeroY = topPad + chartHeight * (maxVal / range);
      for (final (index, row) in series.indexed) {
        final value = (row['value'] as num).toDouble();
        final targetY = topPad + chartHeight * ((maxVal - value) / range);
        final animatedY = zeroY + (targetY - zeroY) * progress;
        final left = slot * index + (slot - barWidth) / 2;
        final rect = Rect.fromLTRB(
          left,
          math.min(zeroY, animatedY),
          left + barWidth,
          math.max(zeroY, animatedY),
        );
        final selected = selectedIndex == index;
        final dimmed = selectedIndex != null && !selected;
        canvas.drawRRect(
          RRect.fromRectAndCorners(
            rect,
            topLeft: value >= 0 ? const Radius.circular(6) : Radius.zero,
            topRight: value >= 0 ? const Radius.circular(6) : Radius.zero,
            bottomLeft: value < 0 ? const Radius.circular(6) : Radius.zero,
            bottomRight: value < 0 ? const Radius.circular(6) : Radius.zero,
          ),
          Paint()
            ..color = palette[index].withValues(alpha: dimmed ? 0.35 : 0.92),
        );
        _drawLabel(
          canvas,
          row['label'] as String,
          Offset(slot * index + slot / 2, size.height - bottomPad + 6),
          slot - 4,
          selected ? palette[index] : labelColor,
          bold: selected,
        );
      }
      return;
    }

    final points = <Offset>[];
    for (final (index, row) in series.indexed) {
      final value = (row['value'] as num).toDouble();
      final x = slot * index + slot / 2;
      final targetY = topPad + chartHeight * ((maxVal - value) / range);
      final y = topPad + chartHeight - (topPad + chartHeight - targetY) * progress;
      points.add(Offset(x, y));
    }
    final linePath = Path();
    final areaPath = Path();
    for (final (index, pt) in points.indexed) {
      if (index == 0) {
        linePath.moveTo(pt.dx, pt.dy);
        areaPath.moveTo(pt.dx, topPad + chartHeight);
        areaPath.lineTo(pt.dx, pt.dy);
      } else {
        final prev = points[index - 1];
        final midX = (prev.dx + pt.dx) / 2;
        linePath.cubicTo(midX, prev.dy, midX, pt.dy, pt.dx, pt.dy);
        areaPath.cubicTo(midX, prev.dy, midX, pt.dy, pt.dx, pt.dy);
      }
    }
    areaPath.lineTo(points.last.dx, topPad + chartHeight);
    areaPath.close();

    final primary = palette.first;
    canvas.drawPath(
      areaPath,
      Paint()
        ..shader = LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [
            primary.withValues(alpha: 0.24 * progress),
            primary.withValues(alpha: 0.0),
          ],
        ).createShader(Rect.fromLTWH(0, topPad, size.width, chartHeight)),
    );
    canvas.drawPath(
      linePath,
      Paint()
        ..color = primary
        ..style = PaintingStyle.stroke
        ..strokeWidth = 2.4
        ..strokeCap = StrokeCap.round,
    );
    for (final (index, pt) in points.indexed) {
      final selected = selectedIndex == index;
      canvas.drawCircle(
        pt,
        selected ? 6.0 : 4.2,
        Paint()..color = surfaceColor,
      );
      canvas.drawCircle(
        pt,
        selected ? 4.4 : 2.8,
        Paint()..color = palette[index],
      );
      _drawLabel(
        canvas,
        series[index]['label'] as String,
        Offset(pt.dx, size.height - bottomPad + 6),
        slot - 4,
        selected ? palette[index] : labelColor,
        bold: selected,
      );
    }
  }

  void _paintDonut(Canvas canvas, Size size) {
    final center = Offset(size.width / 2, size.height / 2);
    final radius = math.min(size.width, size.height) * 0.40;
    final stroke = radius * 0.34;
    final total = series.fold<double>(
      0,
      (sum, row) => sum + math.max(0, (row['value'] as num).toDouble()),
    );
    if (total <= 0) return;

    var start = -math.pi / 2;
    const gap = 0.04;
    for (final (index, row) in series.indexed) {
      final value = math.max(0, (row['value'] as num).toDouble());
      final fullSweep = value / total * math.pi * 2;
      final sweep = math.max(0.0, fullSweep * progress - gap);
      final selected = selectedIndex == index;
      final dimmed = selectedIndex != null && !selected;
      canvas.drawArc(
        Rect.fromCircle(center: center, radius: selected ? radius + 4 : radius),
        start + gap / 2,
        sweep,
        false,
        Paint()
          ..color = palette[index].withValues(alpha: dimmed ? 0.35 : 0.95)
          ..style = PaintingStyle.stroke
          ..strokeWidth = selected ? stroke + 4 : stroke
          ..strokeCap = StrokeCap.round,
      );
      start += fullSweep;
    }

    final display = selectedIndex != null
        ? '${series[selectedIndex!]['label']}\n'
              '${(math.max(0, (series[selectedIndex!]['value'] as num).toDouble()) / total * 100).round()}%'
        : '总计\n${formatCardNumber(total)}';
    final painter = TextPainter(
      text: TextSpan(
        text: display,
        style: TextStyle(
          color: labelColor,
          fontSize: 12.5,
          fontWeight: FontWeight.w600,
          height: 1.3,
        ),
      ),
      textAlign: TextAlign.center,
      textDirection: TextDirection.ltr,
    )..layout(maxWidth: radius * 1.3);
    painter.paint(
      canvas,
      center - Offset(painter.width / 2, painter.height / 2),
    );
  }

  void _drawLabel(
    Canvas canvas,
    String text,
    Offset topCenter,
    double maxWidth,
    Color color, {
    bool bold = false,
  }) {
    final painter = TextPainter(
      text: TextSpan(
        text: text,
        style: TextStyle(
          color: color,
          fontSize: 11,
          fontWeight: bold ? FontWeight.w600 : FontWeight.w400,
        ),
      ),
      maxLines: 1,
      ellipsis: '…',
      textAlign: TextAlign.center,
      textDirection: TextDirection.ltr,
    )..layout(maxWidth: math.max(16, maxWidth));
    painter.paint(canvas, Offset(topCenter.dx - painter.width / 2, topCenter.dy));
  }

  @override
  bool shouldRepaint(covariant _ChartPainter oldDelegate) =>
      oldDelegate.kind != kind ||
      oldDelegate.series != series ||
      oldDelegate.selectedIndex != selectedIndex ||
      oldDelegate.progress != progress ||
      oldDelegate.surfaceColor != surfaceColor;
}
