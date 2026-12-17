import 'package:material_ui/material_ui.dart';

import 'card_data.dart';

class ChecklistCard extends StatelessWidget {
  const ChecklistCard({
    super.key,
    required this.data,
    required this.onItemChanged,
    required this.onContinue,
  });

  final ChecklistData data;
  final void Function(int index, bool checked)? onItemChanged;
  final VoidCallback? onContinue;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    final dark = theme.brightness == Brightness.dark;
    final done = data.completed.length;
    final total = data.items.length;
    final allDone = done == total;
    final duration = MediaQuery.disableAnimationsOf(context)
        ? Duration.zero
        : const Duration(milliseconds: 260);

    return SelectionContainer.disabled(
      child: DecoratedBox(
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(18),
          boxShadow: dark
              ? null
              : [
                  BoxShadow(
                    color: colors.onSurface.withValues(alpha: 0.05),
                    blurRadius: 16,
                    offset: const Offset(0, 4),
                  ),
                  BoxShadow(
                    color: colors.onSurface.withValues(alpha: 0.025),
                    blurRadius: 3,
                    offset: const Offset(0, 1),
                  ),
                ],
        ),
        child: Material(
          color: colors.surfaceContainer,
          clipBehavior: Clip.antiAlias,
          shape: RoundedRectangleBorder(
            side: BorderSide(color: colors.outlineVariant),
            borderRadius: BorderRadius.circular(18),
          ),
          child: Padding(
          padding: const EdgeInsets.fromLTRB(14, 14, 14, 8),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Row(
                children: [
                  Icon(
                    Icons.checklist_rounded,
                    size: 21,
                    color: colors.primary,
                  ),
                  const SizedBox(width: 8),
                  Flexible(
                    child: Text(
                      data.title,
                      style: TextStyle(
                        color: colors.onSurface,
                        fontSize: 16,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 10),
              Text(
                '已完成 $done / $total',
                style: TextStyle(color: colors.onSurfaceVariant, fontSize: 12),
              ),
              const SizedBox(height: 6),
              TweenAnimationBuilder<double>(
                tween: Tween(begin: 0, end: done / total),
                duration: duration,
                curve: Curves.easeOutCubic,
                builder: (context, progress, _) => LinearProgressIndicator(
                  value: progress,
                  minHeight: 4,
                  borderRadius: BorderRadius.circular(4),
                  color: colors.primary,
                  backgroundColor: colors.outlineVariant,
                ),
              ),
              const SizedBox(height: 7),
              for (final (index, item) in data.items.indexed)
                CheckboxListTile(
                  contentPadding: EdgeInsets.zero,
                  dense: true,
                  controlAffinity: ListTileControlAffinity.leading,
                  value: data.completed.contains(index),
                  onChanged: onItemChanged == null
                      ? null
                      : (checked) => onItemChanged!(index, checked == true),
                  title: Text(
                    item,
                    style: TextStyle(
                      height: 1.4,
                      color: data.completed.contains(index)
                          ? colors.onSurfaceVariant
                          : colors.onSurface,
                      decoration: data.completed.contains(index)
                          ? TextDecoration.lineThrough
                          : null,
                    ),
                  ),
                ),
              Divider(height: 1, color: colors.outlineVariant),
              const SizedBox(height: 3),
              Align(
                alignment: AlignmentDirectional.centerStart,
                child: TextButton.icon(
                  onPressed: onContinue,
                  icon: const Icon(Icons.arrow_outward_rounded, size: 15),
                  label: Text(allDone ? '聊聊最后的检查' : '帮我看看剩下的'),
                ),
              ),
            ],
          ),
        ),
      ),
      ),
    );
  }
}
