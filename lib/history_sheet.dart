import 'package:material_ui/material_ui.dart';

import 'chat_session.dart';

enum _HistoryAction { rename, delete }

enum HistoryBackupAction { exportJson, exportMarkdown, importJson }

/// Bottom sheet displaying searchable saved conversations with rename, delete,
/// and backup export/import actions.
class HistorySheet extends StatefulWidget {
  const HistorySheet({
    super.key,
    required this.sessions,
    required this.activeId,
    required this.onRename,
    required this.onDelete,
    required this.onBackupAction,
  });

  final List<ChatSession> sessions;
  final int? activeId;
  final void Function(int, String) onRename;
  final ValueChanged<int> onDelete;
  final ValueChanged<HistoryBackupAction> onBackupAction;

  @override
  State<HistorySheet> createState() => _HistorySheetState();
}

class _HistorySheetState extends State<HistorySheet> {
  final _search = TextEditingController();
  String _query = '';

  @override
  void dispose() {
    _search.dispose();
    super.dispose();
  }

  Future<void> _edit(ChatSession session, _HistoryAction action) async {
    if (action == _HistoryAction.rename) {
      final title = await showDialog<String>(
        context: context,
        builder: (context) => _RenameSessionDialog(title: session.title),
      );
      if (!mounted || title == null) return;
      setState(() => widget.onRename(session.id, title));
      return;
    }

    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('删除会话？'),
        content: Text(
          '「${session.title}」内的消息和卡片进度将一并删除。',
          maxLines: 6,
          overflow: TextOverflow.ellipsis,
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: const Text('取消'),
          ),
          TextButton(
            style: TextButton.styleFrom(
              foregroundColor: Theme.of(context).colorScheme.error,
            ),
            onPressed: () => Navigator.pop(context, true),
            child: const Text('删除'),
          ),
        ],
      ),
    );
    if (!mounted || confirmed != true) return;
    setState(() => widget.onDelete(session.id));
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    final sessions = widget.sessions;
    final trimmed = _query.trim();
    final filtered = trimmed.isEmpty
        ? [
            for (final s in sessions)
              (session: s, excerpt: s.preview == s.title ? '' : s.preview),
          ]
        : [
            for (final session in sessions)
              if (session.matchExcerpt(trimmed) case final excerpt?)
                (session: session, excerpt: excerpt),
          ];

    return SafeArea(
      top: false,
      child: Padding(
        padding: EdgeInsets.only(bottom: MediaQuery.viewInsetsOf(context).bottom),
        child: ConstrainedBox(
          constraints: BoxConstraints(
            maxHeight: MediaQuery.sizeOf(context).height * 0.78,
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Padding(
                padding: const EdgeInsets.fromLTRB(20, 0, 12, 10),
                child: Row(
                  children: [
                    Text('会话历史', style: theme.textTheme.titleLarge),
                    if (sessions.isNotEmpty) ...[
                      const SizedBox(width: 8),
                      Text(
                        trimmed.isEmpty
                            ? '${sessions.length}'
                            : '${filtered.length}/${sessions.length}',
                        style: TextStyle(
                          color: colors.onSurfaceVariant,
                          fontSize: 13,
                        ),
                      ),
                    ],
                    const Spacer(),
                    PopupMenuButton<HistoryBackupAction>(
                      tooltip: '备份与导出',
                      icon: const Icon(Icons.import_export_rounded, size: 22),
                      onSelected: (action) {
                        Navigator.of(context).pop();
                        widget.onBackupAction(action);
                      },
                      itemBuilder: (context) => [
                        if (sessions.isNotEmpty) ...[
                          const PopupMenuItem(
                            value: HistoryBackupAction.exportJson,
                            child: Row(
                              children: [
                                Icon(Icons.data_object_rounded, size: 18),
                                SizedBox(width: 8),
                                Text('导出全部备份 (JSON)'),
                              ],
                            ),
                          ),
                          const PopupMenuItem(
                            value: HistoryBackupAction.exportMarkdown,
                            child: Row(
                              children: [
                                Icon(Icons.article_outlined, size: 18),
                                SizedBox(width: 8),
                                Text('导出为 Markdown'),
                              ],
                            ),
                          ),
                        ],
                        const PopupMenuItem(
                          value: HistoryBackupAction.importJson,
                          child: Row(
                            children: [
                              Icon(Icons.file_upload_outlined, size: 18),
                              SizedBox(width: 8),
                              Text('导入备份 (JSON)'),
                            ],
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
              if (sessions.isNotEmpty)
                Padding(
                  padding: const EdgeInsets.fromLTRB(16, 0, 16, 10),
                  child: TextField(
                    controller: _search,
                    onChanged: (value) => setState(() => _query = value),
                    textInputAction: TextInputAction.search,
                    decoration: InputDecoration(
                      hintText: '搜索标题、聊天内容或卡片关键词',
                      isDense: true,
                      filled: true,
                      fillColor: colors.surface,
                      prefixIcon: const Icon(Icons.search_rounded, size: 19),
                      suffixIcon: _query.isEmpty
                          ? null
                          : IconButton(
                              tooltip: '清除搜索',
                              onPressed: () {
                                _search.clear();
                                setState(() => _query = '');
                              },
                              icon: const Icon(Icons.close_rounded, size: 18),
                            ),
                      contentPadding: const EdgeInsets.symmetric(
                        horizontal: 12,
                        vertical: 10,
                      ),
                      border: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(14),
                        borderSide: BorderSide(color: colors.outlineVariant),
                      ),
                      enabledBorder: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(14),
                        borderSide: BorderSide(color: colors.outlineVariant),
                      ),
                    ),
                  ),
                ),
              if (sessions.isEmpty)
                Padding(
                  padding: const EdgeInsets.fromLTRB(20, 0, 20, 24),
                  child: Text(
                    '发出第一条消息后，会话会保存在这里。',
                    style: TextStyle(color: colors.onSurfaceVariant),
                  ),
                )
              else if (filtered.isEmpty)
                Padding(
                  padding: const EdgeInsets.fromLTRB(20, 12, 20, 28),
                  child: Text(
                    '没有找到包含「$trimmed」的会话。',
                    style: TextStyle(color: colors.onSurfaceVariant),
                  ),
                )
              else
                Flexible(
                  child: ListView.builder(
                    shrinkWrap: true,
                    padding: const EdgeInsets.fromLTRB(12, 0, 12, 12),
                    itemCount: filtered.length,
                    itemBuilder: (context, index) {
                      final entry = filtered[index];
                      final session = entry.session;
                      final subtitle = entry.excerpt;
                      final current = session.id == widget.activeId;
                      return ListTile(
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(12),
                        ),
                        selected: current,
                        selectedTileColor: colors.surfaceContainerHighest,
                        title: HighlightedText(
                          session.title,
                          query: trimmed,
                        ),
                        subtitle: subtitle.isEmpty
                            ? null
                            : HighlightedText(
                                subtitle,
                                query: trimmed,
                                style: TextStyle(
                                  color: colors.onSurfaceVariant,
                                  fontSize: 13,
                                ),
                              ),
                        trailing: PopupMenuButton<_HistoryAction>(
                          tooltip: '管理会话',
                          onSelected: (action) => _edit(session, action),
                          itemBuilder: (context) => const [
                            PopupMenuItem(
                              value: _HistoryAction.rename,
                              child: Text('重命名'),
                            ),
                            PopupMenuItem(
                              value: _HistoryAction.delete,
                              child: Text('删除'),
                            ),
                          ],
                        ),
                        onTap: () => Navigator.of(context).pop(session.id),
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

/// Renders single-line text with the first search match emphasized.
class HighlightedText extends StatelessWidget {
  const HighlightedText(
    this.text, {
    super.key,
    required this.query,
    this.style,
  });

  final String text;
  final String query;
  final TextStyle? style;

  @override
  Widget build(BuildContext context) {
    final baseStyle = style ?? DefaultTextStyle.of(context).style;
    if (query.isEmpty) {
      return Text(
        text,
        maxLines: 1,
        overflow: TextOverflow.ellipsis,
        style: baseStyle,
      );
    }
    final lower = text.toLowerCase();
    final needle = query.toLowerCase();
    final start = lower.indexOf(needle);
    if (start < 0) {
      return Text(
        text,
        maxLines: 1,
        overflow: TextOverflow.ellipsis,
        style: baseStyle,
      );
    }
    final primary = Theme.of(context).colorScheme.primary;
    return Text.rich(
      TextSpan(
        style: baseStyle,
        children: [
          if (start > 0) TextSpan(text: text.substring(0, start)),
          TextSpan(
            text: text.substring(start, start + needle.length),
            style: TextStyle(color: primary, fontWeight: FontWeight.w700),
          ),
          if (start + needle.length < text.length)
            TextSpan(text: text.substring(start + needle.length)),
        ],
      ),
      maxLines: 1,
      overflow: TextOverflow.ellipsis,
    );
  }
}

class _RenameSessionDialog extends StatefulWidget {
  const _RenameSessionDialog({required this.title});
  final String title;

  @override
  State<_RenameSessionDialog> createState() => _RenameSessionDialogState();
}

class _RenameSessionDialogState extends State<_RenameSessionDialog> {
  late final _title = TextEditingController(text: widget.title);

  @override
  void dispose() {
    _title.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: const Text('重命名会话'),
      content: TextField(
        controller: _title,
        autofocus: true,
        maxLength: 80,
        decoration: const InputDecoration(labelText: '会话名称'),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context),
          child: const Text('取消'),
        ),
        ListenableBuilder(
          listenable: _title,
          builder: (context, _) => FilledButton(
            onPressed: _title.text.trim().isEmpty
                ? null
                : () => Navigator.pop(context, _title.text.trim()),
            child: const Text('保存'),
          ),
        ),
      ],
    );
  }
}
