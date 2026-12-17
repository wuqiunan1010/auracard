import 'dart:async';

import 'package:flutter/services.dart' show Clipboard, ClipboardData;
import 'package:material_ui/material_ui.dart';

import 'card_data.dart';
import 'card_shell.dart';

class DraftCard extends StatelessWidget {
  const DraftCard({
    super.key,
    required this.data,
    required this.onAction,
    required this.canSend,
  });

  final Json data;
  final void Function(String prompt, String demoReply) onAction;
  final bool canSend;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    final dark = theme.brightness == Brightness.dark;
    final content = data['content'] as String;
    final badge = [
      if (data['category'] case final String category) category,
      if (data['tone'] case final String tone) tone,
    ].join(' · ');

    return SelectionContainer.disabled(
      child: CardPanel(
        title: data['title'] as String,
        icon: Icons.edit_note_rounded,
        trailing: badge.isEmpty
            ? null
            : Container(
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
                decoration: BoxDecoration(
                  borderRadius: BorderRadius.circular(999),
                  color: colors.primary.withValues(alpha: dark ? 0.22 : 0.10),
                ),
                child: Text(
                  badge,
                  style: TextStyle(
                    color: colors.primary,
                    fontSize: 11,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Container(
              padding: const EdgeInsets.all(13),
              decoration: BoxDecoration(
                color: colors.surface,
                borderRadius: BorderRadius.circular(12),
                border: Border.all(
                  color: colors.outlineVariant.withValues(alpha: 0.85),
                ),
              ),
              child: SelectableText(
                content,
                style: TextStyle(
                  color: colors.onSurface,
                  fontSize: 14.5,
                  height: 1.55,
                ),
              ),
            ),
            const SizedBox(height: 10),
            Wrap(
              spacing: 8,
              runSpacing: 6,
              crossAxisAlignment: WrapCrossAlignment.center,
              children: [
                _CopyButton(text: content, label: '复制文案'),
                for (final tone in const ['更正式', '更精简', '更口语'])
                  ActionChip(
                    label: Text(tone),
                    onPressed: canSend
                        ? () => onAction(
                            '请把上面的「${data['title']}」改写得$tone一些。',
                            '好的，已按「$tone」方向帮你微调重点：保留核心诉求并压缩冗余表达。你可以直接把需要补充的具体细节发给我。',
                          )
                        : null,
                  ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

class SummaryCard extends StatelessWidget {
  const SummaryCard({
    super.key,
    required this.data,
    required this.onAction,
    required this.canSend,
  });

  final Json data;
  final void Function(String prompt, String demoReply) onAction;
  final bool canSend;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    final dark = theme.brightness == Brightness.dark;
    final title = data['title'] as String;
    final headline = data['headline'] as String;
    final highlights = (data['highlights'] as List).cast<Map>();
    final tags = (data['tags'] as List?)?.cast<String>() ?? const <String>[];
    final copyText = [
      title,
      headline,
      for (final item in highlights) '${item['label']}：${item['value']}',
    ].join('\n');

    return SelectionContainer.disabled(
      child: CardPanel(
        title: title,
        icon: Icons.summarize_outlined,
        trailing: _CopyButton(text: copyText, label: '复制摘要', compact: true),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Container(
              padding: const EdgeInsets.all(12),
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
              child: Text(
                headline,
                style: TextStyle(
                  color: colors.onSurface,
                  fontSize: 14,
                  fontWeight: FontWeight.w600,
                  height: 1.45,
                ),
              ),
            ),
            const SizedBox(height: 10),
            for (final (index, item) in highlights.indexed) ...[
              if (index > 0)
                Divider(
                  height: 14,
                  thickness: 1,
                  color: colors.outlineVariant.withValues(alpha: 0.55),
                ),
              Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  SizedBox(
                    width: 84,
                    child: Text(
                      item['label'] as String,
                      style: TextStyle(
                        color: colors.onSurfaceVariant,
                        fontSize: 13,
                        fontWeight: FontWeight.w500,
                      ),
                    ),
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      item['value'] as String,
                      style: TextStyle(
                        color: colors.onSurface,
                        fontSize: 13.5,
                        height: 1.4,
                      ),
                    ),
                  ),
                ],
              ),
            ],
            if (tags.isNotEmpty) ...[
              const SizedBox(height: 12),
              Wrap(
                spacing: 6,
                runSpacing: 6,
                children: [
                  for (final tag in tags)
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 9,
                        vertical: 3,
                      ),
                      decoration: BoxDecoration(
                        color: colors.surface,
                        borderRadius: BorderRadius.circular(999),
                        border: Border.all(color: colors.outlineVariant),
                      ),
                      child: Text(
                        '# $tag',
                        style: TextStyle(
                          color: colors.onSurfaceVariant,
                          fontSize: 11.5,
                        ),
                      ),
                    ),
                ],
              ),
            ],
            const SizedBox(height: 10),
            Divider(height: 1, color: colors.outlineVariant),
            const SizedBox(height: 3),
            Align(
              alignment: AlignmentDirectional.centerStart,
              child: TextButton.icon(
                onPressed: canSend
                    ? () => onAction(
                        '基于「$title」的摘要，帮我展开最关键的行动项和风险点。',
                        '围绕「$title」的核心结论，建议优先跟进负责人与截止时间最紧的一项，并把潜在阻塞点单独拆成待办来跟踪。',
                      )
                    : null,
                icon: const Icon(Icons.arrow_outward_rounded, size: 15),
                label: const Text('展开追问细节'),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class CodeCard extends StatelessWidget {
  const CodeCard({
    super.key,
    required this.data,
    required this.onAction,
    required this.canSend,
  });

  final Json data;
  final void Function(String prompt, String demoReply) onAction;
  final bool canSend;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    final dark = theme.brightness == Brightness.dark;
    final title = data['title'] as String;
    final language = data['language'] as String;
    final code = data['code'] as String;
    final note = data['note'] as String?;

    return SelectionContainer.disabled(
      child: CardPanel(
        title: title,
        icon: Icons.terminal_rounded,
        trailing: Container(
          padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(8),
            color: colors.primary.withValues(alpha: dark ? 0.22 : 0.11),
          ),
          child: Text(
            language.toUpperCase(),
            style: TextStyle(
              color: colors.primary,
              fontSize: 10.5,
              fontWeight: FontWeight.w700,
              letterSpacing: 0.4,
            ),
          ),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Container(
              decoration: BoxDecoration(
                color: dark ? const Color(0xFF141413) : const Color(0xFF23211E),
                borderRadius: BorderRadius.circular(12),
                border: Border.all(
                  color: dark
                      ? colors.outlineVariant
                      : const Color(0xFF3A3530),
                ),
              ),
              child: SingleChildScrollView(
                scrollDirection: Axis.horizontal,
                padding: const EdgeInsets.all(13),
                child: SelectableText(
                  code,
                  style: const TextStyle(
                    color: Color(0xFFF3EFE8),
                    fontFamily: 'monospace',
                    fontFamilyFallback: ['Consolas', 'Menlo', 'Courier New'],
                    fontSize: 12.8,
                    height: 1.5,
                  ),
                ),
              ),
            ),
            if (note != null) ...[
              const SizedBox(height: 8),
              Text(
                note,
                style: TextStyle(
                  color: colors.onSurfaceVariant,
                  fontSize: 13,
                  height: 1.45,
                ),
              ),
            ],
            const SizedBox(height: 10),
            Wrap(
              spacing: 8,
              runSpacing: 6,
              crossAxisAlignment: WrapCrossAlignment.center,
              children: [
                _CopyButton(text: code, label: '复制代码'),
                for (final action in const ['解释原理', '补充单测', '优化性能'])
                  ActionChip(
                    label: Text(action),
                    onPressed: canSend
                        ? () => onAction(
                            '针对上面的「$title」（$language），请帮我$action。',
                            '好的，围绕这段 $language 代码的「$action」，重点在于边界条件控制和可读性拆分。你可以告诉我你的目标运行环境，我给出针对性实现。',
                          )
                        : null,
                  ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

class SearchCard extends StatelessWidget {
  const SearchCard({
    super.key,
    required this.data,
    required this.onAction,
    required this.canSend,
  });

  final Json data;
  final void Function(String prompt, String demoReply) onAction;
  final bool canSend;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    final dark = theme.brightness == Brightness.dark;
    final query = data['query'] as String;
    final results = (data['results'] as List).cast<Map>();

    return SelectionContainer.disabled(
      child: CardPanel(
        title: '联网搜索：$query',
        icon: Icons.language_rounded,
        trailing: Text(
          '${results.length} 条结果',
          style: TextStyle(color: colors.onSurfaceVariant, fontSize: 12),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            for (final (index, item) in results.indexed) ...[
              if (index > 0)
                Divider(
                  height: 16,
                  thickness: 1,
                  color: colors.outlineVariant.withValues(alpha: 0.55),
                ),
              InkWell(
                borderRadius: BorderRadius.circular(10),
                onTap: canSend
                    ? () => onAction(
                        '请结合联网搜索结果，详细介绍一下「${item['title']}」。',
                        '关于「${item['title']}」，它的核心定位与常见用法已经在检索摘要中列出。如果你想看具体代码示例或对比分析，可以继续告诉我。',
                      )
                    : null,
                child: Padding(
                  padding: const EdgeInsets.symmetric(vertical: 2),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 6,
                              vertical: 1.5,
                            ),
                            decoration: BoxDecoration(
                              borderRadius: BorderRadius.circular(6),
                              color: colors.primary.withValues(
                                alpha: dark ? 0.22 : 0.11,
                              ),
                            ),
                            child: Text(
                              item['source'] as String,
                              style: TextStyle(
                                color: colors.primary,
                                fontSize: 10.5,
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                          ),
                          const SizedBox(width: 7),
                          Expanded(
                            child: Text(
                              item['title'] as String,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: TextStyle(
                                color: colors.onSurface,
                                fontSize: 14,
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 4),
                      Text(
                        item['snippet'] as String,
                        maxLines: 3,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          color: colors.onSurfaceVariant,
                          fontSize: 13,
                          height: 1.4,
                        ),
                      ),
                      if (item['url'] case final String url) ...[
                        const SizedBox(height: 4),
                        Row(
                          children: [
                            Expanded(
                              child: Text(
                                url,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: TextStyle(
                                  color: colors.primary,
                                  fontSize: 11.5,
                                ),
                              ),
                            ),
                            _CopyButton(text: url, label: '复制链接', compact: true),
                          ],
                        ),
                      ],
                    ],
                  ),
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }
}

class TableCard extends StatefulWidget {
  const TableCard({
    super.key,
    required this.data,
    required this.onAction,
    required this.canSend,
  });

  final Json data;
  final void Function(String prompt, String demoReply) onAction;
  final bool canSend;

  @override
  State<TableCard> createState() => _TableCardState();
}

class _TableCardState extends State<TableCard> {
  bool _expanded = false;
  int? _selectedRow;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    final dark = theme.brightness == Brightness.dark;
    final title = widget.data['title'] as String;
    final headers = (widget.data['headers'] as List).cast<String>();
    final rows = [
      for (final row in widget.data['rows'] as List)
        (row as List).cast<String>(),
    ];
    final note = widget.data['note'] as String?;
    final visibleRows = _expanded || rows.length <= 6
        ? rows
        : rows.take(6).toList();
    final copyText = [
      headers.join('\t'),
      for (final row in rows) row.join('\t'),
    ].join('\n');

    return SelectionContainer.disabled(
      child: CardPanel(
        title: title,
        icon: Icons.table_chart_outlined,
        bleedChild: true,
        trailing: _CopyButton(text: copyText, label: '复制表格', compact: true),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            LayoutBuilder(
              builder: (context, constraints) {
                final needsScroll = headers.length > 4 || constraints.maxWidth < 310;
                final table = Container(
                  margin: const EdgeInsets.symmetric(horizontal: 15),
                  decoration: BoxDecoration(
                    color: colors.surface,
                    borderRadius: BorderRadius.circular(12),
                    border: Border.all(
                      color: colors.outlineVariant.withValues(alpha: 0.75),
                    ),
                  ),
                  clipBehavior: Clip.antiAlias,
                  child: Table(
                    defaultColumnWidth: needsScroll
                        ? const IntrinsicColumnWidth()
                        : const FlexColumnWidth(),
                    defaultVerticalAlignment: TableCellVerticalAlignment.middle,
                    border: TableBorder(
                      horizontalInside: BorderSide(
                        color: colors.outlineVariant.withValues(alpha: 0.45),
                      ),
                    ),
                    children: [
                      TableRow(
                        decoration: BoxDecoration(
                          color: Color.alphaBlend(
                            colors.primary.withValues(alpha: dark ? 0.18 : 0.08),
                            colors.surfaceContainer,
                          ),
                        ),
                        children: [
                          for (final header in headers)
                            Padding(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 10,
                                vertical: 9,
                              ),
                              child: Text(
                                header,
                                style: TextStyle(
                                  color: colors.onSurface,
                                  fontSize: 12.5,
                                  fontWeight: FontWeight.w600,
                                ),
                              ),
                            ),
                        ],
                      ),
                      for (final (index, row) in visibleRows.indexed)
                        TableRow(
                          decoration: BoxDecoration(
                            color: _selectedRow == index
                                ? colors.primary.withValues(
                                    alpha: dark ? 0.16 : 0.09,
                                  )
                                : index.isOdd
                                ? colors.surfaceContainer.withValues(alpha: 0.55)
                                : null,
                          ),
                          children: [
                            for (final cell in row)
                              InkWell(
                                onTap: widget.canSend
                                    ? () {
                                        setState(() => _selectedRow = index);
                                        widget.onAction(
                                          '围绕「$title」里的「${row.join(' · ')}」，帮我展开说明一下。',
                                          '关于「${row.join(' · ')}」，这是其中一条核心明细。你可以告诉我最关注哪一列指标，我帮你进一步对比或给出建议。',
                                        );
                                      }
                                    : () => setState(() => _selectedRow = index),
                                child: Padding(
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: 10,
                                    vertical: 8.5,
                                  ),
                                  child: Text(
                                    cell,
                                    style: TextStyle(
                                      color: colors.onSurface,
                                      fontSize: 13,
                                      height: 1.35,
                                    ),
                                  ),
                                ),
                              ),
                          ],
                        ),
                    ],
                  ),
                );
                if (!needsScroll) return table;
                return SingleChildScrollView(
                  scrollDirection: Axis.horizontal,
                  child: ConstrainedBox(
                    constraints: BoxConstraints(minWidth: constraints.maxWidth),
                    child: table,
                  ),
                );
              },
            ),
            if (rows.length > 6)
              Padding(
                padding: const EdgeInsets.fromLTRB(15, 6, 15, 0),
                child: Align(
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
                    label: Text(_expanded ? '收起表格' : '展开全部 ${rows.length} 行'),
                  ),
                ),
              ),
            if (note != null)
              Padding(
                padding: const EdgeInsets.fromLTRB(15, 8, 15, 0),
                child: Text(
                  note,
                  style: TextStyle(
                    color: colors.onSurfaceVariant,
                    fontSize: 12.5,
                    height: 1.4,
                  ),
                ),
              ),
          ],
        ),
      ),
    );
  }
}

class _CopyButton extends StatefulWidget {
  const _CopyButton({
    required this.text,
    required this.label,
    this.compact = false,
  });

  final String text;
  final String label;
  final bool compact;

  @override
  State<_CopyButton> createState() => _CopyButtonState();
}

class _CopyButtonState extends State<_CopyButton> {
  Timer? _timer;
  bool _copied = false;

  @override
  void dispose() {
    _timer?.cancel();
    super.dispose();
  }

  void _copy() {
    unawaited(Clipboard.setData(ClipboardData(text: widget.text)));
    _timer?.cancel();
    setState(() => _copied = true);
    _timer = Timer(const Duration(milliseconds: 1600), () {
      if (mounted) setState(() => _copied = false);
    });
  }

  @override
  Widget build(BuildContext context) {
    final label = _copied ? '已复制' : widget.label;
    final icon = _copied ? Icons.check_rounded : Icons.content_copy_rounded;
    if (widget.compact) {
      return TextButton.icon(
        onPressed: _copy,
        style: TextButton.styleFrom(
          visualDensity: VisualDensity.compact,
          padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
        ),
        icon: Icon(icon, size: 14),
        label: Text(label, style: const TextStyle(fontSize: 12)),
      );
    }
    return FilledButton.tonalIcon(
      onPressed: _copy,
      icon: Icon(icon, size: 15),
      label: Text(label),
    );
  }
}
