import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/services.dart' show HapticFeedback;
import 'package:material_ui/material_ui.dart';

import 'card_data.dart';
import 'card_shell.dart';

class TimelineCard extends StatefulWidget {
  const TimelineCard({
    super.key,
    required this.data,
    required this.onChanged,
    required this.onAction,
    required this.canSend,
  });

  final Json data;
  final ValueChanged<Json>? onChanged;
  final void Function(String prompt, String demoReply) onAction;
  final bool canSend;

  @override
  State<TimelineCard> createState() => _TimelineCardState();
}

class _TimelineCardState extends State<TimelineCard> {
  final _expanded = <int>{};

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    final dark = theme.brightness == Brightness.dark;
    final steps = (widget.data['steps'] as List).cast<Map>();
    final done = {
      if (widget.data['done'] case final List list) ...list.whereType<int>(),
    };
    final activeIndex = [
      for (var i = 0; i < steps.length; i++)
        if (!done.contains(i)) i,
    ].firstOrNull;
    final allDone = done.length == steps.length;

    void toggleStep(int index) {
      if (widget.onChanged == null) return;
      final next = {...done};
      if (!next.add(index)) next.remove(index);
      final sorted = next.toList()..sort();
      widget.onChanged!({...widget.data, 'done': sorted});
    }

    return SelectionContainer.disabled(
      child: CardPanel(
        title: widget.data['title'] as String,
        icon: Icons.timeline_rounded,
        trailing: Text(
          '${done.length}/${steps.length}',
          style: TextStyle(
            color: colors.primary,
            fontSize: 12.5,
            fontWeight: FontWeight.w600,
          ),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            for (final (index, step) in steps.indexed)
              _TimelineStepRow(
                step: step,
                done: done.contains(index),
                active: activeIndex == index,
                last: index == steps.length - 1,
                expanded: _expanded.contains(index),
                dark: dark,
                onToggleDone: widget.onChanged == null
                    ? null
                    : () => toggleStep(index),
                onToggleDetail: step['detail'] == null
                    ? null
                    : () => setState(() {
                        if (!_expanded.add(index)) _expanded.remove(index);
                      }),
              ),
            const SizedBox(height: 6),
            Divider(height: 1, color: colors.outlineVariant),
            const SizedBox(height: 3),
            Align(
              alignment: AlignmentDirectional.centerStart,
              child: TextButton.icon(
                onPressed: widget.canSend
                    ? () {
                        final title = widget.data['title'];
                        if (allDone) {
                          widget.onAction(
                            '「$title」的日程节点已经全部完成，帮我做个复盘总结。',
                            '「$title」的时间线已经全部走完了，节奏控制得很好。有没有哪一段觉得特别顺手或下次可以精简的地方？',
                          );
                        } else {
                          final nextStep = steps[activeIndex!];
                          widget.onAction(
                            '关于「$title」，接下来是「${nextStep['time']} ${nextStep['title']}」，帮我细化下一步安排。',
                            '接下来进入「${nextStep['time']} · ${nextStep['title']}」。建议提前 10 分钟确认相关物品和路况，完成后可以继续打卡下一段。',
                          );
                        }
                      }
                    : null,
                icon: const Icon(Icons.arrow_outward_rounded, size: 15),
                label: Text(allDone ? '复盘这段日程' : '细化下一步安排'),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _TimelineStepRow extends StatelessWidget {
  const _TimelineStepRow({
    required this.step,
    required this.done,
    required this.active,
    required this.last,
    required this.expanded,
    required this.dark,
    required this.onToggleDone,
    required this.onToggleDetail,
  });

  final Map step;
  final bool done;
  final bool active;
  final bool last;
  final bool expanded;
  final bool dark;
  final VoidCallback? onToggleDone;
  final VoidCallback? onToggleDetail;

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    final detail = step['detail'] as String?;
    final tag = step['tag'] as String?;

    return IntrinsicHeight(
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          SizedBox(
            width: 24,
            child: Column(
              children: [
                GestureDetector(
                  onTap: onToggleDone,
                  child: AnimatedContainer(
                    duration: const Duration(milliseconds: 220),
                    width: 20,
                    height: 20,
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      color: done
                          ? colors.primary
                          : active
                          ? colors.primary.withValues(alpha: dark ? 0.25 : 0.14)
                          : colors.surface,
                      border: Border.all(
                        color: done || active
                            ? colors.primary
                            : colors.outlineVariant,
                        width: active ? 2 : 1.4,
                      ),
                      boxShadow: active
                          ? [
                              BoxShadow(
                                color: colors.primary.withValues(alpha: 0.32),
                                blurRadius: 8,
                              ),
                            ]
                          : null,
                    ),
                    child: done
                        ? Icon(
                            Icons.check_rounded,
                            size: 13,
                            color: colors.surface,
                          )
                        : active
                        ? Center(
                            child: Container(
                              width: 7,
                              height: 7,
                              decoration: BoxDecoration(
                                shape: BoxShape.circle,
                                color: colors.primary,
                              ),
                            ),
                          )
                        : null,
                  ),
                ),
                if (!last)
                  Expanded(
                    child: Container(
                      width: 2,
                      margin: const EdgeInsets.symmetric(vertical: 3),
                      decoration: BoxDecoration(
                        borderRadius: BorderRadius.circular(2),
                        color: done
                            ? colors.primary.withValues(alpha: 0.5)
                            : colors.outlineVariant.withValues(alpha: 0.7),
                      ),
                    ),
                  ),
              ],
            ),
          ),
          const SizedBox(width: 10),
          Expanded(
            child: InkWell(
              borderRadius: BorderRadius.circular(10),
              onTap: onToggleDetail ?? onToggleDone,
              child: Padding(
                padding: EdgeInsets.only(bottom: last ? 4 : 12),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Text(
                          step['time'] as String,
                          style: TextStyle(
                            color: active
                                ? colors.primary
                                : colors.onSurfaceVariant,
                            fontSize: 12,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                        if (tag != null) ...[
                          const SizedBox(width: 6),
                          Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 6,
                              vertical: 1.5,
                            ),
                            decoration: BoxDecoration(
                              borderRadius: BorderRadius.circular(999),
                              color: colors.primary.withValues(
                                alpha: dark ? 0.20 : 0.10,
                              ),
                            ),
                            child: Text(
                              tag,
                              style: TextStyle(
                                color: colors.primary,
                                fontSize: 10.5,
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                          ),
                        ],
                        const Spacer(),
                        if (detail != null)
                          Icon(
                            expanded
                                ? Icons.keyboard_arrow_up_rounded
                                : Icons.keyboard_arrow_down_rounded,
                            size: 16,
                            color: colors.onSurfaceVariant,
                          ),
                      ],
                    ),
                    const SizedBox(height: 2),
                    Text(
                      step['title'] as String,
                      style: TextStyle(
                        color: done ? colors.onSurfaceVariant : colors.onSurface,
                        fontSize: 14.5,
                        fontWeight: active ? FontWeight.w600 : FontWeight.w500,
                        decoration: done ? TextDecoration.lineThrough : null,
                      ),
                    ),
                    if (detail != null && (expanded || active)) ...[
                      const SizedBox(height: 4),
                      Text(
                        detail,
                        style: TextStyle(
                          color: colors.onSurfaceVariant,
                          fontSize: 12.5,
                          height: 1.4,
                        ),
                      ),
                    ],
                  ],
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class TimerCard extends StatefulWidget {
  const TimerCard({
    super.key,
    required this.data,
    required this.onChanged,
    required this.onAction,
    required this.canSend,
  });

  final Json data;
  final ValueChanged<Json>? onChanged;
  final void Function(String prompt, String demoReply) onAction;
  final bool canSend;

  @override
  State<TimerCard> createState() => _TimerCardState();
}

class _TimerCardState extends State<TimerCard> {
  Timer? _ticker;
  bool _running = false;
  int? _endAtEpochMs;
  late int _totalSeconds = _computeTotal(widget.data);
  late int _remaining =
      (widget.data['remainingSeconds'] as int?) ?? _totalSeconds;

  static int _computeTotal(Json data) =>
      ((data['minutes'] as num) * 60).round().clamp(10, 10800);

  @override
  void initState() {
    super.initState();
    _syncFromPayload();
  }

  void _syncFromPayload() {
    _totalSeconds = _computeTotal(widget.data);
    final endAt = widget.data['endAtEpochMs'] as int?;
    if (endAt != null && endAt > 0) {
      _endAtEpochMs = endAt;
      final left = _secondsUntil(endAt);
      if (left <= 0) {
        WidgetsBinding.instance.addPostFrameCallback((_) {
          if (mounted) _finishTimer();
        });
      } else {
        _remaining = left.clamp(0, _totalSeconds);
        _running = true;
        _startTicker();
      }
      return;
    }
    _endAtEpochMs = null;
    _running = false;
    _ticker?.cancel();
    _remaining =
        ((widget.data['remainingSeconds'] as int?) ?? _totalSeconds).clamp(
          0,
          _totalSeconds,
        );
  }

  int _secondsUntil(int endAtEpochMs) {
    final diffMs = endAtEpochMs - DateTime.now().millisecondsSinceEpoch;
    return diffMs <= 0 ? 0 : (diffMs / 1000).ceil();
  }

  void _startTicker() {
    _ticker?.cancel();
    _ticker = Timer.periodic(const Duration(seconds: 1), (_) {
      if (!mounted || _endAtEpochMs == null) return;
      final left = _secondsUntil(_endAtEpochMs!);
      if (left <= 0) {
        _finishTimer();
      } else if (left != _remaining) {
        setState(() => _remaining = left.clamp(0, _totalSeconds));
      }
    });
  }

  void _finishTimer() {
    _ticker?.cancel();
    _endAtEpochMs = null;
    final completed = (widget.data['completedCount'] as int? ?? 0) + 1;
    setState(() {
      _remaining = 0;
      _running = false;
    });
    unawaited(HapticFeedback.heavyImpact());
    final updated = Map<String, Object?>.from(widget.data)
      ..['remainingSeconds'] = 0
      ..['completedCount'] = completed
      ..remove('endAtEpochMs');
    widget.onChanged?.call(updated);
    final messenger = ScaffoldMessenger.maybeOf(context);
    messenger?.showSnackBar(
      SnackBar(
        content: Text('计时完成：${widget.data['title']}'),
        behavior: SnackBarBehavior.floating,
      ),
    );
  }

  @override
  void didUpdateWidget(covariant TimerCard oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.data['endAtEpochMs'] != oldWidget.data['endAtEpochMs'] ||
        (!_running &&
            (widget.data['minutes'] != oldWidget.data['minutes'] ||
                widget.data['remainingSeconds'] !=
                    oldWidget.data['remainingSeconds']))) {
      _syncFromPayload();
    }
  }

  @override
  void dispose() {
    _ticker?.cancel();
    super.dispose();
  }

  void _toggle() {
    if (_running) {
      _ticker?.cancel();
      final left = _endAtEpochMs != null
          ? _secondsUntil(_endAtEpochMs!).clamp(0, _totalSeconds)
          : _remaining;
      _endAtEpochMs = null;
      setState(() {
        _running = false;
        _remaining = left;
      });
      final updated = Map<String, Object?>.from(widget.data)
        ..['remainingSeconds'] = left
        ..remove('endAtEpochMs');
      widget.onChanged?.call(updated);
      return;
    }
    if (_remaining <= 0) _remaining = _totalSeconds;
    final endAt =
        DateTime.now().millisecondsSinceEpoch + (_remaining * 1000);
    _endAtEpochMs = endAt;
    setState(() => _running = true);
    widget.onChanged?.call({
      ...widget.data,
      'remainingSeconds': _remaining,
      'endAtEpochMs': endAt,
    });
    _startTicker();
  }

  void _reset() {
    _ticker?.cancel();
    _endAtEpochMs = null;
    setState(() {
      _running = false;
      _remaining = _totalSeconds;
    });
    final updated = Map<String, Object?>.from(widget.data)
      ..['remainingSeconds'] = _totalSeconds
      ..remove('endAtEpochMs');
    widget.onChanged?.call(updated);
  }

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    final note = widget.data['note'] as String?;
    final completed = widget.data['completedCount'] as int? ?? 0;
    final progress = _totalSeconds == 0
        ? 0.0
        : 1 - (_remaining / _totalSeconds).clamp(0.0, 1.0);
    final mins = (_remaining ~/ 60).toString().padLeft(2, '0');
    final secs = (_remaining % 60).toString().padLeft(2, '0');

    return SelectionContainer.disabled(
      child: CardPanel(
        title: widget.data['title'] as String,
        icon: Icons.timer_outlined,
        trailing: completed > 0
            ? Text(
                '已完成 $completed 次',
                style: TextStyle(
                  color: colors.primary,
                  fontSize: 12,
                  fontWeight: FontWeight.w600,
                ),
              )
            : null,
        child: Column(
          children: [
            const SizedBox(height: 4),
            SizedBox(
              width: 132,
              height: 132,
              child: CustomPaint(
                painter: _TimerRingPainter(
                  progress: progress,
                  running: _running,
                  finished: _remaining == 0,
                  primary: colors.primary,
                  track: colors.outlineVariant,
                ),
                child: Center(
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Text(
                        '$mins:$secs',
                        style: TextStyle(
                          color: colors.onSurface,
                          fontSize: 28,
                          fontWeight: FontWeight.w700,
                          fontFeatures: const [FontFeature.tabularFigures()],
                        ),
                      ),
                      const SizedBox(height: 2),
                      Text(
                        _remaining == 0
                            ? '时间到'
                            : _running
                            ? '进行中'
                            : '已暂停',
                        style: TextStyle(
                          color: _remaining == 0 || _running
                              ? colors.primary
                              : colors.onSurfaceVariant,
                          fontSize: 12,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
            if (note != null) ...[
              const SizedBox(height: 10),
              Text(
                note,
                textAlign: TextAlign.center,
                style: TextStyle(color: colors.onSurfaceVariant, fontSize: 13),
              ),
            ],
            const SizedBox(height: 14),
            Wrap(
              spacing: 10,
              runSpacing: 8,
              alignment: WrapAlignment.center,
              children: [
                FilledButton.icon(
                  onPressed: _toggle,
                  icon: Icon(
                    _running
                        ? Icons.pause_rounded
                        : _remaining == 0
                        ? Icons.replay_rounded
                        : Icons.play_arrow_rounded,
                    size: 18,
                  ),
                  label: Text(
                    _running
                        ? '暂停'
                        : _remaining == 0
                        ? '再来一轮'
                        : '开始',
                  ),
                ),
                OutlinedButton.icon(
                  onPressed: _remaining == _totalSeconds && !_running
                      ? null
                      : _reset,
                  icon: const Icon(Icons.refresh_rounded, size: 17),
                  label: const Text('重置'),
                ),
              ],
            ),
            const SizedBox(height: 10),
            Divider(height: 1, color: colors.outlineVariant),
            const SizedBox(height: 3),
            Align(
              alignment: AlignmentDirectional.centerStart,
              child: TextButton.icon(
                onPressed: widget.canSend
                    ? () {
                        final title = widget.data['title'];
                        widget.onAction(
                          '我的「$title」计时完成了，继续下一步。',
                          '干得漂亮！这段「$title」专注完成了。需要接着安排 5 分钟休息，还是直接开启下一项任务？',
                        );
                      }
                    : null,
                icon: const Icon(Icons.arrow_outward_rounded, size: 15),
                label: const Text('打卡完成并继续'),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _TimerRingPainter extends CustomPainter {
  const _TimerRingPainter({
    required this.progress,
    required this.running,
    required this.finished,
    required this.primary,
    required this.track,
  });

  final double progress;
  final bool running;
  final bool finished;
  final Color primary;
  final Color track;

  @override
  void paint(Canvas canvas, Size size) {
    final center = Offset(size.width / 2, size.height / 2);
    final radius = size.width / 2 - 8;
    if (running || finished) {
      canvas.drawCircle(
        center,
        radius + 3,
        Paint()
          ..color = primary.withValues(alpha: finished ? 0.18 : 0.10)
          ..style = PaintingStyle.stroke
          ..strokeWidth = 10
          ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 6),
      );
    }
    canvas.drawCircle(
      center,
      radius,
      Paint()
        ..color = track.withValues(alpha: 0.7)
        ..style = PaintingStyle.stroke
        ..strokeWidth = 6,
    );
    if (progress > 0) {
      canvas.drawArc(
        Rect.fromCircle(center: center, radius: radius),
        -math.pi / 2,
        math.pi * 2 * progress,
        false,
        Paint()
          ..color = primary
          ..style = PaintingStyle.stroke
          ..strokeWidth = 6
          ..strokeCap = StrokeCap.round,
      );
    }
  }

  @override
  bool shouldRepaint(covariant _TimerRingPainter oldDelegate) =>
      oldDelegate.progress != progress ||
      oldDelegate.running != running ||
      oldDelegate.finished != finished ||
      oldDelegate.primary != primary;
}

class FlashcardDeckCard extends StatefulWidget {
  const FlashcardDeckCard({
    super.key,
    required this.data,
    required this.onChanged,
    required this.onAction,
    required this.canSend,
  });

  final Json data;
  final ValueChanged<Json>? onChanged;
  final void Function(String prompt, String demoReply) onAction;
  final bool canSend;

  @override
  State<FlashcardDeckCard> createState() => _FlashcardDeckCardState();
}

class _FlashcardDeckCardState extends State<FlashcardDeckCard>
    with SingleTickerProviderStateMixin {
  late final AnimationController _flip = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 360),
  );
  bool _showingBack = false;

  @override
  void dispose() {
    _flip.dispose();
    super.dispose();
  }

  void _toggleFlip() {
    final reduced = MediaQuery.disableAnimationsOf(context);
    setState(() => _showingBack = !_showingBack);
    if (reduced) {
      _flip.value = _showingBack ? 1 : 0;
    } else if (_showingBack) {
      _flip.forward();
    } else {
      _flip.reverse();
    }
  }

  void _goTo(int nextIndex, int total, {List<int>? mastered}) {
    _flip.value = 0;
    setState(() => _showingBack = false);
    widget.onChanged?.call({
      ...widget.data,
      'index': nextIndex.clamp(0, total - 1),
      'mastered': ?mastered,
    });
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    final dark = theme.brightness == Brightness.dark;
    final cards = (widget.data['cards'] as List).cast<Map>();
    final index = ((widget.data['index'] as int?) ?? 0).clamp(
      0,
      cards.length - 1,
    );
    final mastered = {
      if (widget.data['mastered'] case final List list) ...list.whereType<int>(),
    };
    final current = cards[index];
    final isMastered = mastered.contains(index);

    void toggleMastered() {
      final next = {...mastered};
      if (!next.add(index)) next.remove(index);
      final sorted = next.toList()..sort();
      final nextCard = (index + 1) % cards.length;
      _goTo(nextCard, cards.length, mastered: sorted);
    }

    return SelectionContainer.disabled(
      child: CardPanel(
        title: widget.data['title'] as String,
        icon: Icons.style_outlined,
        trailing: Text(
          '已掌握 ${mastered.length}/${cards.length}',
          style: TextStyle(
            color: colors.primary,
            fontSize: 12,
            fontWeight: FontWeight.w600,
          ),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            LinearProgressIndicator(
              value: mastered.length / cards.length,
              minHeight: 4,
              borderRadius: BorderRadius.circular(4),
              color: colors.primary,
              backgroundColor: colors.outlineVariant,
            ),
            const SizedBox(height: 12),
            GestureDetector(
              onTap: _toggleFlip,
              child: AnimatedBuilder(
                animation: _flip,
                builder: (context, _) {
                  final angle = _flip.value * math.pi;
                  final backVisible = angle > math.pi / 2;
                  return Transform(
                    alignment: Alignment.center,
                    transform: Matrix4.identity()
                      ..setEntry(3, 2, 0.0012)
                      ..rotateY(angle),
                    child: Transform(
                      alignment: Alignment.center,
                      transform: Matrix4.rotationY(backVisible ? math.pi : 0),
                      child: Container(
                        constraints: const BoxConstraints(minHeight: 132),
                        padding: const EdgeInsets.all(16),
                        decoration: BoxDecoration(
                          borderRadius: BorderRadius.circular(14),
                          color: backVisible
                              ? Color.alphaBlend(
                                  colors.primary.withValues(
                                    alpha: dark ? 0.16 : 0.08,
                                  ),
                                  colors.surface,
                                )
                              : colors.surface,
                          border: Border.all(
                            color: backVisible || isMastered
                                ? colors.primary.withValues(alpha: 0.55)
                                : colors.outlineVariant,
                            width: 1.2,
                          ),
                        ),
                        child: Column(
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: [
                            Row(
                              mainAxisAlignment: MainAxisAlignment.spaceBetween,
                              children: [
                                Text(
                                  '${index + 1} / ${cards.length} · ${backVisible ? '解析' : '正面'}',
                                  style: TextStyle(
                                    color: colors.onSurfaceVariant,
                                    fontSize: 11.5,
                                  ),
                                ),
                                Icon(
                                  Icons.flip_rounded,
                                  size: 16,
                                  color: colors.primary,
                                ),
                              ],
                            ),
                            const SizedBox(height: 12),
                            Text(
                              backVisible
                                  ? current['back'] as String
                                  : current['front'] as String,
                              textAlign: TextAlign.center,
                              style: TextStyle(
                                color: colors.onSurface,
                                fontSize: backVisible ? 15 : 17,
                                fontWeight: backVisible
                                    ? FontWeight.w500
                                    : FontWeight.w600,
                                height: 1.45,
                              ),
                            ),
                            if (!backVisible && current['hint'] != null) ...[
                              const SizedBox(height: 8),
                              Text(
                                '提示：${current['hint']}',
                                textAlign: TextAlign.center,
                                style: TextStyle(
                                  color: colors.onSurfaceVariant,
                                  fontSize: 12.5,
                                ),
                              ),
                            ],
                            const SizedBox(height: 10),
                            Text(
                              backVisible ? '点击翻回正面' : '点击翻面查看答案',
                              style: TextStyle(
                                color: colors.primary,
                                fontSize: 11.5,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                  );
                },
              ),
            ),
            const SizedBox(height: 10),
            Row(
              children: [
                IconButton(
                  tooltip: '上一张',
                  onPressed: index > 0
                      ? () => _goTo(index - 1, cards.length)
                      : null,
                  icon: const Icon(Icons.chevron_left_rounded),
                ),
                Expanded(
                  child: Center(
                    child: FilledButton.tonalIcon(
                      onPressed: widget.onChanged == null
                          ? null
                          : toggleMastered,
                      icon: Icon(
                        isMastered
                            ? Icons.check_circle_rounded
                            : Icons.check_circle_outline_rounded,
                        size: 17,
                      ),
                      label: Text(isMastered ? '已掌握' : '标记掌握'),
                    ),
                  ),
                ),
                IconButton(
                  tooltip: '下一张',
                  onPressed: index < cards.length - 1
                      ? () => _goTo(index + 1, cards.length)
                      : null,
                  icon: const Icon(Icons.chevron_right_rounded),
                ),
              ],
            ),
            Divider(height: 1, color: colors.outlineVariant),
            const SizedBox(height: 3),
            Align(
              alignment: AlignmentDirectional.centerStart,
              child: TextButton.icon(
                onPressed: widget.canSend
                    ? () {
                        final title = widget.data['title'];
                        widget.onAction(
                          '「$title」我已经掌握了 ${mastered.length}/${cards.length} 张，再给我出一组进阶练习。',
                          '太棒了！我已经看到你的掌握进度。接下来可以针对薄弱点出几道进阶巩固题，或者换一个实际场景来练习。',
                        );
                      }
                    : null,
                icon: const Icon(Icons.arrow_outward_rounded, size: 15),
                label: const Text('再来一组练习'),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class CalculatorCard extends StatelessWidget {
  const CalculatorCard({
    super.key,
    required this.data,
    required this.onChanged,
    required this.onAction,
    required this.canSend,
  });

  final Json data;
  final ValueChanged<Json>? onChanged;
  final void Function(String prompt, String demoReply) onAction;
  final bool canSend;

  double _computeResult(List<Map> params, String formula) {
    if (params.isEmpty) return 0;
    switch (formula) {
      case 'multiply':
        return params.fold<double>(
          1,
          (acc, p) => acc * (p['value'] as num).toDouble(),
        );
      case 'divide_first':
        final first = (params.first['value'] as num).toDouble();
        final divisor = params.skip(1).fold<double>(
          1,
          (acc, p) => acc * math.max(0.01, (p['value'] as num).toDouble()),
        );
        return first / divisor;
      default:
        return params.fold<double>(
          0,
          (acc, p) =>
              acc +
              (p['value'] as num).toDouble() *
                  ((p['weight'] as num?)?.toDouble() ?? 1.0),
        );
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    final dark = theme.brightness == Brightness.dark;
    final params = (data['params'] as List).cast<Map>();
    final formula = data['formula'] as String? ?? 'sum';
    final unit = data['unit'] as String? ?? '';
    final result = _computeResult(params, formula);
    final reduced = MediaQuery.disableAnimationsOf(context);

    return SelectionContainer.disabled(
      child: CardPanel(
        title: data['title'] as String,
        icon: Icons.calculate_outlined,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(12),
                color: Color.alphaBlend(
                  colors.primary.withValues(alpha: dark ? 0.16 : 0.08),
                  colors.surface,
                ),
                border: Border.all(
                  color: colors.primary.withValues(alpha: 0.45),
                ),
              ),
              child: Row(
                children: [
                  Expanded(
                    child: Text(
                      data['resultLabel'] as String,
                      style: TextStyle(
                        color: colors.onSurfaceVariant,
                        fontSize: 13.5,
                      ),
                    ),
                  ),
                  TweenAnimationBuilder<double>(
                    tween: Tween(end: result),
                    duration: reduced
                        ? Duration.zero
                        : const Duration(milliseconds: 220),
                    builder: (context, animated, _) => Text(
                      '${formatCardNumber(animated)}$unit',
                      style: TextStyle(
                        color: colors.primary,
                        fontSize: 22,
                        fontWeight: FontWeight.w700,
                        fontFeatures: const [FontFeature.tabularFigures()],
                      ),
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 10),
            for (final (index, param) in params.indexed) ...[
              _CalculatorParamRow(
                param: param,
                onUpdate: onChanged == null
                    ? null
                    : (nextValue) {
                        final updated = [
                          for (final (i, p) in params.indexed)
                            if (i == index) {...p, 'value': nextValue} else p,
                        ];
                        onChanged!({...data, 'params': updated});
                      },
              ),
            ],
            Divider(height: 1, color: colors.outlineVariant),
            const SizedBox(height: 3),
            Align(
              alignment: AlignmentDirectional.centerStart,
              child: TextButton.icon(
                onPressed: canSend
                    ? () {
                        final summary = [
                          for (final p in params)
                            '${p['name']} ${formatCardNumber(p['value'] as num)}${p['unit'] ?? ''}',
                        ].join('、');
                        final formattedResult =
                            '${formatCardNumber(result)}$unit';
                        onAction(
                          '我把「${data['title']}」调整为：$summary，${data['resultLabel']}是 $formattedResult，请按这个结果帮我继续。',
                          '已收到你的试算参数（$summary，${data['resultLabel']}约 $formattedResult）。我可以按这个档位帮你拆解具体的执行细节。',
                        );
                      }
                    : null,
                icon: const Icon(Icons.arrow_outward_rounded, size: 15),
                label: const Text('按这个试算继续'),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _CalculatorParamRow extends StatelessWidget {
  const _CalculatorParamRow({required this.param, required this.onUpdate});

  final Map param;
  final ValueChanged<double>? onUpdate;

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    final min = (param['min'] as num).toDouble();
    final max = (param['max'] as num).toDouble();
    final value = (param['value'] as num).toDouble().clamp(min, max);
    final step = (param['step'] as num).toDouble();
    final rawDivisions = ((max - min) / step).round();
    final divisions = rawDivisions >= 1 && rawDivisions <= 100
        ? rawDivisions
        : null;
    final unit = param['unit'] as String? ?? '';

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Row(
          children: [
            Expanded(
              child: Text(
                param['name'] as String,
                style: TextStyle(color: colors.onSurface, fontSize: 13.5),
              ),
            ),
            Text(
              '${formatCardNumber(value)}$unit',
              style: TextStyle(
                color: colors.primary,
                fontSize: 13.5,
                fontWeight: FontWeight.w600,
              ),
            ),
          ],
        ),
        Slider(
          value: value,
          min: min,
          max: max,
          divisions: divisions,
          onChanged: onUpdate == null
              ? null
              : (v) {
                  final snapped =
                      min + (((v - min) / step).round() * step);
                  final clamped = snapped.clamp(min, max);
                  onUpdate!(double.parse(clamped.toStringAsFixed(4)));
                },
        ),
      ],
    );
  }
}

class PreferenceCard extends StatelessWidget {
  const PreferenceCard({
    super.key,
    required this.data,
    required this.onChanged,
    required this.onAction,
    required this.canSend,
  });

  final Json data;
  final ValueChanged<Json>? onChanged;
  final void Function(String prompt, String demoReply) onAction;
  final bool canSend;

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    final tags = (data['tags'] as List).cast<String>();
    final selectedTags = {
      if (data['selectedTags'] case final List list)
        ...list.whereType<String>(),
    };
    final level = ((data['level'] as int?) ?? 3).clamp(1, 5);
    final submitted = data['submitted'] == true;

    void toggleTag(String tag) {
      if (onChanged == null) return;
      final next = {...selectedTags};
      if (!next.add(tag)) next.remove(tag);
      onChanged!({
        ...data,
        'selectedTags': [
          for (final item in tags)
            if (next.contains(item)) item,
        ],
      });
    }

    return SelectionContainer.disabled(
      child: CardPanel(
        title: data['title'] as String,
        icon: Icons.tune_rounded,
        trailing: submitted
            ? Text(
                '已提交',
                style: TextStyle(
                  color: colors.primary,
                  fontSize: 12,
                  fontWeight: FontWeight.w600,
                ),
              )
            : null,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Wrap(
              spacing: 8,
              runSpacing: 4,
              children: [
                for (final tag in tags)
                  FilterChip(
                    label: Text(tag),
                    selected: selectedTags.contains(tag),
                    onSelected: onChanged == null ? null : (_) => toggleTag(tag),
                  ),
              ],
            ),
            const SizedBox(height: 12),
            Row(
              children: [
                Text(
                  data['scaleLabel'] as String? ?? '偏好程度',
                  style: TextStyle(color: colors.onSurface, fontSize: 13.5),
                ),
                const Spacer(),
                Text(
                  '$level / 5',
                  style: TextStyle(
                    color: colors.primary,
                    fontSize: 13,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ],
            ),
            const SizedBox(height: 8),
            Row(
              children: [
                for (var n = 1; n <= 5; n++) ...[
                  if (n > 1) const SizedBox(width: 6),
                  Expanded(
                    child: InkWell(
                      borderRadius: BorderRadius.circular(10),
                      onTap: onChanged == null
                          ? null
                          : () => onChanged!({...data, 'level': n}),
                      child: AnimatedContainer(
                        duration: const Duration(milliseconds: 180),
                        height: 34,
                        alignment: Alignment.center,
                        decoration: BoxDecoration(
                          borderRadius: BorderRadius.circular(10),
                          color: level == n
                              ? colors.primary
                              : colors.surface,
                          border: Border.all(
                            color: level == n
                                ? colors.primary
                                : colors.outlineVariant,
                          ),
                        ),
                        child: Text(
                          '$n',
                          style: TextStyle(
                            color: level == n
                                ? colors.surface
                                : colors.onSurface,
                            fontWeight: FontWeight.w600,
                            fontSize: 13,
                          ),
                        ),
                      ),
                    ),
                  ),
                ],
              ],
            ),
            const SizedBox(height: 4),
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Text(
                  data['scaleLow'] as String? ?? '偏保守',
                  style: TextStyle(color: colors.onSurfaceVariant, fontSize: 11.5),
                ),
                Text(
                  data['scaleHigh'] as String? ?? '偏高配',
                  style: TextStyle(color: colors.onSurfaceVariant, fontSize: 11.5),
                ),
              ],
            ),
            const SizedBox(height: 12),
            Align(
              alignment: AlignmentDirectional.centerStart,
              child: FilledButton.icon(
                onPressed: canSend
                    ? () {
                        onChanged?.call({...data, 'submitted': true});
                        final picked = selectedTags.isEmpty
                            ? '暂未指定标签'
                            : selectedTags.join('、');
                        onAction(
                          '我的「${data['title']}」偏好是：$picked，${data['scaleLabel']}为 $level/5。请按此推荐。',
                          '明白，已锁定你的偏好（$picked，${data['scaleLabel']} $level/5）。下面我就围绕这几个条件给你筛选最匹配的选择。',
                        );
                      }
                    : null,
                icon: const Icon(Icons.check_rounded, size: 17),
                label: Text(submitted ? '更新偏好并推荐' : '提交偏好'),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
