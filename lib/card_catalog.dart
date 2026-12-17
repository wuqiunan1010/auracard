import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';

import 'card_data.dart';
import 'card_shell.dart';
import 'chart_card.dart';
import 'checklist_card.dart';
import 'content_cards.dart';
import 'interactive_cards.dart';

class CardView extends StatelessWidget {
  const CardView({
    super.key,
    required this.card,
    required this.onChanged,
    required this.onAction,
    required this.canSend,
  });

  final ChatCard card;
  final ValueChanged<ChatCard>? onChanged;
  final void Function(String prompt, String demoReply) onAction;
  final bool canSend;

  @override
  Widget build(BuildContext context) {
    final data = card.payload;
    switch (card.type) {
      case CardType.checklist:
        final checklist = ChecklistData.fromJson(data);
        return ChecklistCard(
          data: checklist,
          onItemChanged: onChanged == null
              ? null
              : (index, checked) => onChanged!(
                  ChatCard.checklist(checklist.withItem(index, checked)),
                ),
          onContinue: canSend
              ? () {
                  final remaining = checklist.remaining.toList();
                  if (remaining.isEmpty) {
                    onAction(
                      '「${checklist.title}」都勾完了，帮我做最后的检查。',
                      '这份清单上的项目都完成了。可以再花一分钟核对时间、地点，以及有没有需要临时调整的安排。',
                    );
                  } else {
                    onAction(
                      '帮我看看「${checklist.title}」剩下的项目：${remaining.join('、')}。',
                      '还有 ${remaining.length} 项待完成：${remaining.join('、')}。\n\n可以先处理「${remaining.first}」。如果它需要提前预订或花时间准备，先确认什么时候能完成。',
                    );
                  }
                }
              : null,
        );
      case CardType.weather:
        return _WeatherCard(data);
      case CardType.comparison:
        return _ComparisonCard(
          data,
          onSelect: canSend
              ? (option) {
                  final name = option['name'] as String;
                  onChanged?.call(
                    ChatCard(CardType.comparison, {...data, 'selected': name}),
                  );
                  onAction(
                    '关于「${data['title']}」，我选择「$name」。请帮我按这个方案继续安排。',
                    '好，我们按「$name」来推进。接下来可以一起确认出发时间、行程节奏，或需要提前准备的事项。',
                  );
                }
              : null,
        );
      case CardType.action:
        return SelectionContainer.disabled(
          child: CardPanel(
            title: data['title'] as String,
            icon: Icons.arrow_outward_rounded,
            child: Wrap(
              spacing: 8,
              runSpacing: 4,
              children: [
                for (final option in data['options'] as List<String>)
                  FilterChip(
                    label: Text(option),
                    selected: data['selected'] == option,
                    onSelected: canSend
                        ? (_) {
                            onChanged?.call(
                              ChatCard(CardType.action, {
                                ...data,
                                'selected': option,
                              }),
                            );
                            onAction(
                              '关于「${data['title']}」，我选择「$option」。请继续。',
                              '好，我们从「$option」开始。先确定你最在意的一个条件，我可以根据它把下一步具体化。',
                            );
                          }
                        : null,
                  ),
              ],
            ),
          ),
        );
      case CardType.timeline:
        return TimelineCard(
          data: data,
          onChanged: onChanged == null
              ? null
              : (next) => onChanged!(ChatCard(CardType.timeline, next)),
          onAction: onAction,
          canSend: canSend,
        );
      case CardType.chart:
        return ChartCard(
          data: data,
          onChanged: onChanged == null
              ? null
              : (next) => onChanged!(ChatCard(CardType.chart, next)),
        );
      case CardType.timer:
        return TimerCard(
          data: data,
          onChanged: onChanged == null
              ? null
              : (next) => onChanged!(ChatCard(CardType.timer, next)),
          onAction: onAction,
          canSend: canSend,
        );
      case CardType.flashcard:
        return FlashcardDeckCard(
          data: data,
          onChanged: onChanged == null
              ? null
              : (next) => onChanged!(ChatCard(CardType.flashcard, next)),
          onAction: onAction,
          canSend: canSend,
        );
      case CardType.calculator:
        return CalculatorCard(
          data: data,
          onChanged: onChanged == null
              ? null
              : (next) => onChanged!(ChatCard(CardType.calculator, next)),
          onAction: onAction,
          canSend: canSend,
        );
      case CardType.preference:
        return PreferenceCard(
          data: data,
          onChanged: onChanged == null
              ? null
              : (next) => onChanged!(ChatCard(CardType.preference, next)),
          onAction: onAction,
          canSend: canSend,
        );
      case CardType.draft:
        return DraftCard(
          data: data,
          onAction: onAction,
          canSend: canSend,
        );
      case CardType.summary:
        return SummaryCard(
          data: data,
          onAction: onAction,
          canSend: canSend,
        );
      case CardType.code:
        return CodeCard(
          data: data,
          onAction: onAction,
          canSend: canSend,
        );
      case CardType.search:
        return SearchCard(
          data: data,
          onAction: onAction,
          canSend: canSend,
        );
      case CardType.table:
        return TableCard(
          data: data,
          onAction: onAction,
          canSend: canSend,
        );
    }
  }
}

class _WeatherCard extends StatefulWidget {
  const _WeatherCard(this.data);
  final Json data;

  @override
  State<_WeatherCard> createState() => _WeatherCardState();
}

class _WeatherCardState extends State<_WeatherCard> {
  bool _expanded = false;

  @override
  Widget build(BuildContext context) {
    final data = widget.data;
    final theme = Theme.of(context);
    final code = data['code'] as int;
    final days = data['days'] as List;
    final visibleDays = _expanded || days.length <= 5
        ? days
        : days.take(5).toList();
    final (icon, conditions, advice) = _weatherMeta(code);
    final motion = MediaQuery.disableAnimationsOf(context)
        ? Duration.zero
        : const Duration(milliseconds: 600);
    final tint = switch (code) {
      0 => const Color(0xFFCA932B),
      >= 51 && < 71 || >= 80 => const Color(0xFF4A7DA1),
      _ => const Color(0xFF697D84),
    };
    return CardPanel(
      title: '${data['city']}天气',
      icon: icon,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          TweenAnimationBuilder<double>(
            tween: Tween(begin: 0, end: 1),
            duration: motion,
            builder: (context, progress, _) => DecoratedBox(
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(12),
                gradient: LinearGradient(
                  colors: [
                    tint.withValues(alpha: progress * 0.19),
                    theme.colorScheme.surfaceContainer,
                  ],
                ),
              ),
              child: Padding(
                padding: const EdgeInsets.symmetric(
                  horizontal: 12,
                  vertical: 8,
                ),
                child: Row(
                  children: [
                    Icon(icon, size: 26),
                    const SizedBox(width: 10),
                    Text(
                      '${(data['temperature'] as num).round()}°C',
                      style: theme.textTheme.headlineSmall,
                    ),
                    const SizedBox(width: 10),
                    Flexible(child: Text(conditions)),
                  ],
                ),
              ),
            ),
          ),
          const SizedBox(height: 9),
          if (days.length > 1)
            SizedBox(
              height: 42,
              width: double.infinity,
              child: CustomPaint(
                painter: _WeatherTrend(
                  high: [for (final day in days) day['high'] as num],
                  low: [for (final day in days) day['low'] as num],
                  color: theme.colorScheme.primary,
                ),
              ),
            ),
          for (final day in visibleDays)
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 4),
              child: Row(
                children: [
                  Expanded(child: Text(day['date'] as String)),
                  if (day['code'] case final int dayCode) ...[
                    Icon(
                      _weatherMeta(dayCode).$1,
                      size: 15,
                      color: theme.colorScheme.primary,
                    ),
                    const SizedBox(width: 4),
                    Text(
                      _weatherMeta(dayCode).$2,
                      style: TextStyle(
                        color: theme.colorScheme.onSurfaceVariant,
                        fontSize: 12.5,
                      ),
                    ),
                    const SizedBox(width: 10),
                  ],
                  Text(
                    '${(day['low'] as num).round()}° / ${(day['high'] as num).round()}°',
                  ),
                ],
              ),
            ),
          if (days.length > 5)
            Align(
              alignment: AlignmentDirectional.centerStart,
              child: TextButton.icon(
                style: TextButton.styleFrom(
                  visualDensity: VisualDensity.compact,
                  padding: const EdgeInsets.symmetric(horizontal: 4),
                ),
                onPressed: () => setState(() => _expanded = !_expanded),
                icon: Icon(
                  _expanded
                      ? Icons.keyboard_arrow_up_rounded
                      : Icons.keyboard_arrow_down_rounded,
                  size: 16,
                ),
                label: Text(_expanded ? '收起预报' : '展开全部 ${days.length} 天'),
              ),
            ),
          const SizedBox(height: 7),
          Text(advice, style: theme.textTheme.bodySmall),
          const SizedBox(height: 5),
          Text(
            data['demo'] == true ? '本地演示天气' : 'Open-Meteo · ${data['time']}',
            style: theme.textTheme.bodySmall?.copyWith(
              color: theme.colorScheme.onSurfaceVariant,
            ),
          ),
        ],
      ),
    );
  }
}

(IconData, String, String) _weatherMeta(int code) => switch (code) {
  0 => (Icons.wb_sunny_outlined, '晴', '长时间户外活动时留意防晒和补水。'),
  <= 3 => (Icons.cloud_outlined, '多云', '出门前可再看一下当地预报。'),
  45 || 48 => (Icons.blur_on_rounded, '有雾', '能见度较低，出行注意观察路况。'),
  >= 71 && <= 77 || 85 || 86 => (Icons.ac_unit, '有雪', '留意保暖和湿滑路面。'),
  >= 95 => (Icons.thunderstorm_outlined, '雷雨', '留意当地预警，户外行程可考虑调整。'),
  _ => (Icons.water_drop_outlined, '有降水', '出门可以带上雨具。'),
};

class _WeatherTrend extends CustomPainter {
  const _WeatherTrend({
    required this.high,
    required this.low,
    required this.color,
  });

  final List<num> high;
  final List<num> low;
  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    final values = [...high, ...low];
    final min = values.reduce(math.min);
    final range = math.max(1, values.reduce(math.max) - min);
    final span = size.width - 12;
    for (final (series, opacity) in [(high, 0.85), (low, 0.40)]) {
      final path = Path();
      for (final (index, value) in series.indexed) {
        final x = 6 + span * index / (series.length - 1);
        final y = size.height - 6 - (size.height - 12) * (value - min) / range;
        if (index == 0) {
          path.moveTo(x, y);
        } else {
          path.lineTo(x, y);
        }
      }
      canvas.drawPath(
        path,
        Paint()
          ..color = color.withValues(alpha: opacity)
          ..style = PaintingStyle.stroke
          ..strokeWidth = 1.5
          ..strokeCap = StrokeCap.round,
      );
    }
  }

  @override
  bool shouldRepaint(covariant _WeatherTrend oldDelegate) =>
      oldDelegate.high != high ||
      oldDelegate.low != low ||
      oldDelegate.color != color;
}

class _ComparisonCard extends StatelessWidget {
  const _ComparisonCard(this.data, {required this.onSelect});
  final Json data;
  final ValueChanged<Map>? onSelect;

  @override
  Widget build(BuildContext context) {
    final options = data['options'] as List;
    final recommendation = data['recommendation'];
    final selected = data['selected'];
    return SelectionContainer.disabled(
      child: CardPanel(
        icon: Icons.compare_arrows_rounded,
        title: data['title'] as String,
        bleedChild: true,
        child: LayoutBuilder(
          builder: (context, constraints) {
            final fitAll =
                (options.length == 2 && constraints.maxWidth >= 275) ||
                (options.length <= 3 && constraints.maxWidth >= 460);
            if (fitAll) {
              return Padding(
                padding: const EdgeInsets.symmetric(horizontal: 15),
                child: IntrinsicHeight(
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      for (final (index, option) in options.indexed) ...[
                        if (index > 0) const SizedBox(width: 8),
                        Expanded(
                          child: _ComparisonOptionTile(
                            option: option as Map,
                            recommended: option['name'] == recommendation,
                            selected: option['name'] == selected,
                            onTap: onSelect == null
                                ? null
                                : () => onSelect!(option),
                          ),
                        ),
                      ],
                    ],
                  ),
                ),
              );
            }

            final width = (constraints.maxWidth * 0.66)
                .clamp(186.0, 236.0)
                .toDouble();
            return SingleChildScrollView(
              scrollDirection: Axis.horizontal,
              padding: const EdgeInsets.symmetric(horizontal: 15),
              child: IntrinsicHeight(
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    for (final (index, option) in options.indexed) ...[
                      if (index > 0) const SizedBox(width: 10),
                      SizedBox(
                        width: width,
                        child: _ComparisonOptionTile(
                          option: option as Map,
                          recommended: option['name'] == recommendation,
                          selected: option['name'] == selected,
                          onTap: onSelect == null
                              ? null
                              : () => onSelect!(option),
                        ),
                      ),
                    ],
                  ],
                ),
              ),
            );
          },
        ),
      ),
    );
  }
}

class _ComparisonOptionTile extends StatelessWidget {
  const _ComparisonOptionTile({
    required this.option,
    required this.recommended,
    required this.selected,
    required this.onTap,
  });

  final Map option;
  final bool recommended;
  final bool selected;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    final dark = theme.brightness == Brightness.dark;
    final proColor = dark ? const Color(0xFF81C784) : const Color(0xFF2E7D5B);
    final conColor = dark ? const Color(0xFFE5988B) : const Color(0xFFB35340);
    final highlighted = selected || recommended;
    final radius = BorderRadius.circular(14);

    return Material(
      color: highlighted
          ? Color.alphaBlend(
              colors.primary.withValues(
                alpha: selected ? (dark ? 0.20 : 0.11) : (dark ? 0.14 : 0.07),
              ),
              colors.surface,
            )
          : colors.surface,
      shape: RoundedRectangleBorder(
        borderRadius: radius,
        side: BorderSide(
          color: selected
              ? colors.primary
              : recommended
              ? colors.primary.withValues(alpha: dark ? 0.55 : 0.45)
              : colors.outlineVariant.withValues(alpha: 0.85),
          width: selected
              ? 1.6
              : recommended
              ? 1.4
              : 1,
        ),
      ),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: onTap,
        borderRadius: radius,
        child: Padding(
          padding: const EdgeInsets.all(11),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Expanded(
                    child: Text(
                      option['name'] as String,
                      style: theme.textTheme.titleSmall?.copyWith(
                        fontWeight: FontWeight.w600,
                        color: colors.onSurface,
                      ),
                    ),
                  ),
                  if (recommended) ...[
                    const SizedBox(width: 4),
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 6,
                        vertical: 2,
                      ),
                      decoration: BoxDecoration(
                        color: colors.primary.withValues(
                          alpha: dark ? 0.22 : 0.12,
                        ),
                        borderRadius: BorderRadius.circular(999),
                      ),
                      child: Text(
                        '推荐',
                        style: TextStyle(
                          color: colors.primary,
                          fontSize: 10.5,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ),
                  ],
                ],
              ),
              Divider(
                height: 14,
                thickness: 1,
                color: colors.outlineVariant.withValues(alpha: 0.55),
              ),
              for (final point in option['pros'] as List)
                _ComparisonPoint(
                  icon: Icons.check_rounded,
                  color: proColor,
                  text: '$point',
                  textColor: colors.onSurface,
                ),
              const SizedBox(height: 4),
              for (final point in option['cons'] as List)
                _ComparisonPoint(
                  icon: Icons.remove_rounded,
                  color: conColor,
                  text: '$point',
                  textColor: colors.onSurfaceVariant,
                ),
              const Spacer(),
              const SizedBox(height: 8),
              Row(
                children: [
                  Icon(
                    selected
                        ? Icons.check_circle_rounded
                        : Icons.arrow_forward_rounded,
                    size: 13.5,
                    color: selected ? colors.primary : colors.onSurfaceVariant,
                  ),
                  const SizedBox(width: 4),
                  Text(
                    selected ? '已选择' : '选择此方案',
                    style: TextStyle(
                      color: selected
                          ? colors.primary
                          : colors.onSurfaceVariant,
                      fontSize: 12,
                      fontWeight: selected ? FontWeight.w600 : FontWeight.w500,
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

class _ComparisonPoint extends StatelessWidget {
  const _ComparisonPoint({
    required this.icon,
    required this.color,
    required this.text,
    required this.textColor,
  });

  final IconData icon;
  final Color color;
  final String text;
  final Color textColor;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 4),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Padding(
            padding: const EdgeInsets.only(top: 2.5),
            child: Icon(icon, size: 13.5, color: color),
          ),
          const SizedBox(width: 5),
          Expanded(
            child: Text(
              text,
              style: TextStyle(color: textColor, fontSize: 13, height: 1.4),
            ),
          ),
        ],
      ),
    );
  }
}

class CardSkeleton extends StatelessWidget {
  const CardSkeleton({super.key});

  @override
  Widget build(BuildContext context) {
    final palette = Theme.of(context).colorScheme;
    final reduced = MediaQuery.disableAnimationsOf(context);
    return TweenAnimationBuilder<double>(
      tween: Tween(begin: 0, end: 1),
      duration: reduced ? Duration.zero : const Duration(milliseconds: 700),
      builder: (context, value, _) => Container(
        height: 86,
        padding: const EdgeInsets.all(15),
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(18),
          border: Border.all(color: palette.outlineVariant),
          gradient: LinearGradient(
            begin: Alignment(-2 + value * 4, 0),
            end: Alignment(-1 + value * 4, 0),
            colors: [
              palette.surfaceContainer,
              palette.surfaceContainerHighest,
              palette.surfaceContainer,
            ],
          ),
        ),
        alignment: Alignment.centerLeft,
        child: const Text('正在准备卡片'),
      ),
    );
  }
}
