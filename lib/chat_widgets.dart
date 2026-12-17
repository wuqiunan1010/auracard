import 'dart:convert';
import 'dart:math' as math;

import 'package:flutter/services.dart';
import 'package:markdown_widget/markdown_widget.dart';
import 'package:material_ui/material_ui.dart';

import 'card_catalog.dart';
import 'card_data.dart';
import 'chat_session.dart';
import 'model_config.dart';

/// Top or bottom edge fade masking scrollable timeline boundaries.
class TimelineFade extends StatelessWidget {
  const TimelineFade({super.key, required this.top});

  final bool top;

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    return IgnorePointer(
      child: SizedBox(
        height: 14,
        child: DecoratedBox(
          decoration: BoxDecoration(
            gradient: LinearGradient(
              begin: top ? Alignment.topCenter : Alignment.bottomCenter,
              end: top ? Alignment.bottomCenter : Alignment.topCenter,
              colors: [colors.surface, colors.surface.withValues(alpha: 0)],
            ),
          ),
        ),
      ),
    );
  }
}

/// Starter prompt button shown on the welcome screen.
class PromptButton extends StatelessWidget {
  const PromptButton({
    super.key,
    required this.icon,
    required this.label,
    required this.onPressed,
  });

  final IconData icon;
  final String label;
  final VoidCallback onPressed;

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    return TextButton.icon(
      onPressed: onPressed,
      icon: Icon(icon, size: 15),
      label: Text(label),
      style: TextButton.styleFrom(
        foregroundColor: colors.onSurfaceVariant,
        minimumSize: const Size(0, 40),
        padding: const EdgeInsets.symmetric(horizontal: 3),
        iconAlignment: IconAlignment.start,
        textStyle: const TextStyle(fontSize: 13, fontWeight: FontWeight.w500),
      ),
    );
  }
}

/// Subtle entrance slide and fade animation for newly inserted timeline items.
class MessageEntrance extends StatelessWidget {
  const MessageEntrance({
    super.key,
    required this.duration,
    required this.child,
    this.spring = false,
  });

  final Duration duration;
  final Widget child;
  final bool spring;

  @override
  Widget build(BuildContext context) {
    return TweenAnimationBuilder<double>(
      tween: Tween(begin: 0, end: 1),
      duration: duration,
      curve: spring ? Curves.easeOutBack : Curves.easeOutCubic,
      child: child,
      builder: (context, progress, child) {
        final opacity = progress.clamp(0.0, 1.0);
        final content = Transform.translate(
          offset: Offset(0, 8 * (1 - progress)),
          child: Opacity(opacity: opacity, child: child),
        );
        return spring
            ? ClipRect(
                child: Align(
                  alignment: Alignment.topCenter,
                  heightFactor: 0.92 + opacity * 0.08,
                  child: content,
                ),
              )
            : content;
      },
    );
  }
}

/// Modal bottom sheet allowing quick selection of local demo or configured LLM profiles.
class ModelPickerSheet extends StatelessWidget {
  const ModelPickerSheet({
    super.key,
    required this.configuration,
    required this.onManage,
  });

  final ModelConfiguration configuration;
  final VoidCallback onManage;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return SafeArea(
      top: false,
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(20, 0, 20, 8),
            child: Text('切换模型', style: theme.textTheme.titleLarge),
          ),
          ListTile(
            leading: const Icon(Icons.offline_bolt_outlined),
            title: const Text('本地演示'),
            subtitle: const Text('内置 14 种动态卡片示例，无需 API Key'),
            selected: configuration.active == null,
            trailing: configuration.active == null
                ? const Icon(Icons.check)
                : null,
            onTap: () => Navigator.pop(context, (id: null)),
          ),
          for (final profile in configuration.profiles)
            ListTile(
              leading: const Icon(Icons.auto_awesome_outlined),
              title: Text(profile.name),
              subtitle: Text(profile.model),
              selected: configuration.activeId == profile.id,
              trailing: configuration.activeId == profile.id
                  ? const Icon(Icons.check)
                  : null,
              onTap: () => Navigator.pop(context, (id: profile.id)),
            ),
          const Divider(height: 1),
          ListTile(
            leading: const Icon(Icons.tune_rounded),
            title: const Text('管理与添加模型…'),
            onTap: onManage,
          ),
        ],
      ),
    );
  }
}

/// Displays text/code attachment contents in a scrollable dialog with copy action.
class AttachmentPreviewDialog extends StatelessWidget {
  const AttachmentPreviewDialog({super.key, required this.attachment});

  final ChatAttachment attachment;

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    return AlertDialog(
      title: Row(
        children: [
          Icon(Icons.description_outlined, size: 20, color: colors.primary),
          const SizedBox(width: 8),
          Expanded(
            child: Text(
              attachment.name,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w600),
            ),
          ),
          const SizedBox(width: 8),
          Text(
            attachment.sizeLabel,
            style: TextStyle(color: colors.onSurfaceVariant, fontSize: 12),
          ),
        ],
      ),
      content: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 520, maxHeight: 380),
        child: Container(
          padding: const EdgeInsets.all(12),
          decoration: BoxDecoration(
            color: colors.surface,
            borderRadius: BorderRadius.circular(12),
            border: Border.all(color: colors.outlineVariant),
          ),
          child: SingleChildScrollView(
            child: SelectableText(
              attachment.textContent,
              style: TextStyle(
                color: colors.onSurface,
                fontFamily: 'monospace',
                fontSize: 12.5,
                height: 1.45,
              ),
            ),
          ),
        ),
      ),
      actions: [
        TextButton.icon(
          onPressed: () {
            Clipboard.setData(ClipboardData(text: attachment.textContent));
            ScaffoldMessenger.maybeOf(context)?.showSnackBar(
              const SnackBar(
                content: Text('已复制文件内容'),
                behavior: SnackBarBehavior.floating,
              ),
            );
          },
          icon: const Icon(Icons.copy_outlined, size: 16),
          label: const Text('复制全文'),
        ),
        FilledButton(
          onPressed: () => Navigator.of(context).pop(),
          child: const Text('关闭'),
        ),
      ],
    );
  }
}

/// Renders a user message bubble with images, file chips, text, and quick actions.
class UserMessageBubble extends StatelessWidget {
  const UserMessageBubble(
    this.text, {
    super.key,
    this.images = const [],
    this.files = const [],
    this.onDelete,
  });

  final String text;
  final List<ChatImage> images;
  final List<ChatAttachment> files;
  final VoidCallback? onDelete;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    final dark = theme.brightness == Brightness.dark;
    return Padding(
      padding: const EdgeInsets.only(left: 36, bottom: 18),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.end,
        mainAxisSize: MainAxisSize.min,
        children: [
          Container(
            constraints: const BoxConstraints(maxWidth: 470),
            padding: images.isNotEmpty && text.isEmpty && files.isEmpty
                ? const EdgeInsets.all(6)
                : const EdgeInsets.symmetric(horizontal: 15, vertical: 11),
            decoration: BoxDecoration(
              color: dark
                  ? colors.surfaceContainer
                  : Color.alphaBlend(
                      colors.primary.withValues(alpha: 0.07),
                      colors.surfaceContainer,
                    ),
              borderRadius: const BorderRadius.all(Radius.circular(19)),
              border: Border.all(
                color: dark
                    ? colors.outlineVariant
                    : colors.primary.withValues(alpha: 0.18),
              ),
              boxShadow: dark
                  ? null
                  : [
                      BoxShadow(
                        color: colors.onSurface.withValues(alpha: 0.035),
                        blurRadius: 10,
                        offset: const Offset(0, 3),
                      ),
                    ],
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.end,
              mainAxisSize: MainAxisSize.min,
              children: [
                if (images.isNotEmpty)
                  Wrap(
                    spacing: 6,
                    runSpacing: 6,
                    children: [
                      for (final image in images)
                        GestureDetector(
                          onTap: () => showDialog<void>(
                            context: context,
                            builder: (context) => Dialog.fullscreen(
                              backgroundColor: Colors.black87,
                              child: Stack(
                                children: [
                                  Center(
                                    child: InteractiveViewer(
                                      child: Image.memory(image.bytes),
                                    ),
                                  ),
                                  Positioned(
                                    top: 16,
                                    right: 16,
                                    child: IconButton.filledTonal(
                                      tooltip: '关闭预览',
                                      onPressed: () => Navigator.pop(context),
                                      icon: const Icon(Icons.close_rounded),
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ),
                          child: ClipRRect(
                            borderRadius: BorderRadius.circular(12),
                            child: Image.memory(
                              image.bytes,
                              width: images.length == 1 ? 210 : 102,
                              height: images.length == 1 ? 160 : 102,
                              fit: BoxFit.cover,
                            ),
                          ),
                        ),
                    ],
                  ),
                if (files.isNotEmpty) ...[
                  if (images.isNotEmpty) const SizedBox(height: 8),
                  Wrap(
                    spacing: 6,
                    runSpacing: 6,
                    alignment: WrapAlignment.end,
                    children: [
                      for (final file in files)
                        InkWell(
                          borderRadius: BorderRadius.circular(10),
                          onTap: () => showDialog<void>(
                            context: context,
                            builder: (_) =>
                                AttachmentPreviewDialog(attachment: file),
                          ),
                          child: Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 9,
                              vertical: 5,
                            ),
                            decoration: BoxDecoration(
                              color: colors.surface.withValues(alpha: 0.72),
                              borderRadius: BorderRadius.circular(10),
                              border: Border.all(color: colors.outlineVariant),
                            ),
                            child: Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                Icon(
                                  Icons.description_outlined,
                                  size: 14,
                                  color: colors.primary,
                                ),
                                const SizedBox(width: 5),
                                ConstrainedBox(
                                  constraints: const BoxConstraints(
                                    maxWidth: 180,
                                  ),
                                  child: Text(
                                    file.name,
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    style: TextStyle(
                                      color: colors.onSurface,
                                      fontSize: 12,
                                      fontWeight: FontWeight.w500,
                                    ),
                                  ),
                                ),
                                const SizedBox(width: 5),
                                Text(
                                  file.sizeLabel,
                                  style: TextStyle(
                                    color: colors.onSurfaceVariant,
                                    fontSize: 11,
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ),
                    ],
                  ),
                ],
                if ((images.isNotEmpty || files.isNotEmpty) && text.isNotEmpty)
                  const SizedBox(height: 8),
                if (text.isNotEmpty)
                  Text(
                    text,
                    style: TextStyle(
                      color: colors.onSurface,
                      fontSize: 15,
                      height: 1.55,
                    ),
                  ),
              ],
            ),
          ),
          if (text.isNotEmpty || onDelete != null)
            Padding(
              padding: const EdgeInsets.only(top: 4, right: 4),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  if (text.isNotEmpty)
                    _MessageActionIcon(
                      icon: Icons.copy_outlined,
                      tooltip: '复制消息',
                      onTap: () {
                        Clipboard.setData(ClipboardData(text: text));
                        ScaffoldMessenger.maybeOf(context)?.showSnackBar(
                          const SnackBar(
                            content: Text('已复制消息'),
                            behavior: SnackBarBehavior.floating,
                          ),
                        );
                      },
                    ),
                  if (onDelete != null) ...[
                    const SizedBox(width: 4),
                    _MessageActionIcon(
                      icon: Icons.delete_outline_rounded,
                      tooltip: '删除消息',
                      onTap: onDelete!,
                    ),
                  ],
                ],
              ),
            ),
        ],
      ),
    );
  }
}

/// Renders an assistant turn with optional collapsible reasoning, cards, and action bar.
class AssistantMessageBubble extends StatelessWidget {
  const AssistantMessageBubble({
    super.key,
    required this.text,
    required this.narrow,
    this.reasoning,
    this.cards = const [],
    this.streaming = false,
    this.stopped = false,
    this.cardBlocks = const [],
    this.waitingCard = false,
    this.notice,
    this.onRegenerate,
    this.onDelete,
  });

  final String text;
  final bool narrow;
  final String? reasoning;
  final List<ChatCard> cards;
  final bool streaming;
  final bool stopped;
  final List<({int offset, Widget child})> cardBlocks;
  final bool waitingCard;
  final String? notice;
  final VoidCallback? onRegenerate;
  final VoidCallback? onDelete;

  String _copyPayload() {
    final buffer = StringBuffer();
    if (text.trim().isNotEmpty) {
      buffer.write(text.trim());
    }
    for (final card in cards) {
      if (buffer.isNotEmpty) buffer.write('\n\n');
      final title = card.payload['title'];
      buffer.write(
        title is String && title.isNotEmpty
            ? '[$title] ${jsonEncode(card.payload)}'
            : jsonEncode(card.payload),
      );
    }
    if (buffer.isEmpty && reasoning != null && reasoning!.trim().isNotEmpty) {
      buffer.write(reasoning!.trim());
    }
    return buffer.toString();
  }

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    final hasReasoning = reasoning != null && reasoning!.trim().isNotEmpty;
    final waiting =
        streaming &&
        text.isEmpty &&
        cardBlocks.isEmpty &&
        !waitingCard &&
        !hasReasoning;
    final blocks = <Widget>[];
    var start = 0;
    for (final block in cardBlocks) {
      final offset = block.offset.clamp(start, text.length);
      if (offset > start) blocks.add(ReplyText(text.substring(start, offset)));
      blocks.add(block.child);
      start = offset;
    }
    if (start < text.length) blocks.add(ReplyText(text.substring(start)));

    final canShowActions =
        !streaming &&
        (text.trim().isNotEmpty || cards.isNotEmpty || hasReasoning) &&
        (onRegenerate != null || onDelete != null);

    final body = Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (hasReasoning)
          Padding(
            padding: EdgeInsets.only(bottom: blocks.isEmpty && !waitingCard ? 0 : 10),
            child: _ReasoningPanel(
              reasoning: reasoning!,
              thinking: streaming && text.isEmpty && cardBlocks.isEmpty,
            ),
          ),
        if (waiting)
          Row(
            children: [
              const WaitWave(),
              const SizedBox(width: 8),
              Text(
                '正在准备回复',
                style: TextStyle(color: colors.onSurfaceVariant, fontSize: 13),
              ),
            ],
          ),
        for (final (index, block) in blocks.indexed)
          Padding(
            padding: EdgeInsets.only(top: index == 0 ? 0 : 14),
            child: block,
          ),
        if (waitingCard)
          Padding(
            padding: EdgeInsets.only(top: blocks.isEmpty ? 0 : 14),
            child: const CardSkeleton(),
          ),
        if (notice case final message?)
          Padding(
            padding: EdgeInsets.only(top: blocks.isEmpty ? 0 : 9),
            child: Text(
              message,
              style: TextStyle(color: colors.onSurfaceVariant, fontSize: 13),
            ),
          ),
        if (stopped)
          Padding(
            padding: EdgeInsets.only(top: text.isEmpty ? 0 : 9),
            child: Text(
              '已停止生成',
              style: TextStyle(color: colors.onSurfaceVariant, fontSize: 12),
            ),
          ),
        if (canShowActions)
          Padding(
            padding: const EdgeInsets.only(top: 10),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                _MessageActionIcon(
                  icon: Icons.copy_outlined,
                  tooltip: '复制回复',
                  onTap: () {
                    Clipboard.setData(ClipboardData(text: _copyPayload()));
                    ScaffoldMessenger.maybeOf(context)?.showSnackBar(
                      const SnackBar(
                        content: Text('已复制回复内容'),
                        behavior: SnackBarBehavior.floating,
                      ),
                    );
                  },
                ),
                if (onRegenerate != null) ...[
                  const SizedBox(width: 8),
                  _MessageActionIcon(
                    icon: Icons.refresh_rounded,
                    tooltip: '重新生成',
                    onTap: onRegenerate!,
                  ),
                ],
                if (onDelete != null) ...[
                  const SizedBox(width: 8),
                  _MessageActionIcon(
                    icon: Icons.delete_outline_rounded,
                    tooltip: '删除回复',
                    onTap: onDelete!,
                  ),
                ],
              ],
            ),
          ),
      ],
    );

    final header = Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Text(
          'Aura',
          style: TextStyle(
            color: colors.onSurfaceVariant,
            fontSize: 13,
            fontWeight: FontWeight.w700,
            letterSpacing: 0.3,
          ),
        ),
        const SizedBox(width: 8),
        ReplyStroke(appearing: streaming && !waiting),
      ],
    );

    return Padding(
      padding: const EdgeInsets.only(bottom: 30),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          header,
          const SizedBox(height: 8),
          Padding(
            padding: EdgeInsets.only(left: narrow ? 0 : 18),
            child: body,
          ),
        ],
      ),
    );
  }
}

class _ReasoningPanel extends StatefulWidget {
  const _ReasoningPanel({required this.reasoning, required this.thinking});

  final String reasoning;
  final bool thinking;

  @override
  State<_ReasoningPanel> createState() => _ReasoningPanelState();
}

class _ReasoningPanelState extends State<_ReasoningPanel> {
  bool? _userExpanded;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    final dark = theme.brightness == Brightness.dark;
    final expanded = _userExpanded ?? widget.thinking;

    return Container(
      decoration: BoxDecoration(
        color: Color.alphaBlend(
          colors.primary.withValues(alpha: dark ? 0.09 : 0.045),
          colors.surfaceContainer,
        ),
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: colors.outlineVariant),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          InkWell(
            borderRadius: BorderRadius.circular(14),
            onTap: () => setState(() => _userExpanded = !expanded),
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 9),
              child: Row(
                children: [
                  Icon(
                    Icons.psychology_outlined,
                    size: 16,
                    color: colors.primary,
                  ),
                  const SizedBox(width: 7),
                  Expanded(
                    child: Text(
                      widget.thinking
                          ? '正在深度思考…'
                          : '思考过程（${widget.reasoning.trim().length} 字）',
                      style: TextStyle(
                        color: colors.onSurfaceVariant,
                        fontSize: 12.5,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ),
                  Icon(
                    expanded
                        ? Icons.keyboard_arrow_up_rounded
                        : Icons.keyboard_arrow_down_rounded,
                    size: 18,
                    color: colors.onSurfaceVariant,
                  ),
                ],
              ),
            ),
          ),
          if (expanded)
            Padding(
              padding: const EdgeInsets.fromLTRB(12, 0, 12, 10),
              child: Text(
                widget.reasoning.trim(),
                style: TextStyle(
                  color: colors.onSurfaceVariant,
                  fontSize: 13,
                  height: 1.5,
                ),
              ),
            ),
        ],
      ),
    );
  }
}

class _MessageActionIcon extends StatelessWidget {
  const _MessageActionIcon({
    required this.icon,
    required this.tooltip,
    required this.onTap,
  });

  final IconData icon;
  final String tooltip;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    return Tooltip(
      message: tooltip,
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(8),
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 4),
          child: Icon(icon, size: 14, color: colors.onSurfaceVariant),
        ),
      ),
    );
  }
}

/// Renders assistant prose with Markdown support and themed tables.
class ReplyText extends StatelessWidget {
  const ReplyText(this.text, {super.key});
  final String text;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final style = TextStyle(
      color: theme.colorScheme.onSurface,
      fontSize: 16,
      height: 1.65,
    );
    if (RegExp(
      r'(^|\n)(#{1,6} |[-*] |\d+\. |>|\x60\x60\x60|\|)|\*\*|\x60|\]\(',
    ).hasMatch(text)) {
      final colors = theme.colorScheme;
      final dark = theme.brightness == Brightness.dark;
      final config = dark
          ? MarkdownConfig.darkConfig
          : MarkdownConfig.defaultConfig;
      return MarkdownBlock(
        data: text,
        selectable: false,
        config: config.copy(
          configs: [
            PConfig(textStyle: style),
            ImgConfig(
              builder: (_, attributes) =>
                  Text(attributes['alt'] ?? '图片', style: style),
            ),
            LinkConfig(style: style, onTap: (_) {}),
            TableConfig(
              border: TableBorder(
                horizontalInside: BorderSide(
                  color: colors.outlineVariant.withValues(alpha: 0.55),
                ),
              ),
              headerRowDecoration: BoxDecoration(
                color: Color.alphaBlend(
                  colors.primary.withValues(alpha: dark ? 0.18 : 0.08),
                  colors.surfaceContainer,
                ),
              ),
              bodyRowDecoration: BoxDecoration(color: colors.surfaceContainer),
              headerStyle: TextStyle(
                color: colors.onSurface,
                fontSize: 13.5,
                fontWeight: FontWeight.w600,
              ),
              bodyStyle: TextStyle(
                color: colors.onSurface,
                fontSize: 13.5,
                height: 1.4,
              ),
              headPadding: const EdgeInsets.symmetric(
                horizontal: 11,
                vertical: 9,
              ),
              bodyPadding: const EdgeInsets.symmetric(
                horizontal: 11,
                vertical: 8.5,
              ),
              wrapper: (child) => DecoratedBox(
                decoration: BoxDecoration(
                  color: colors.surfaceContainer,
                  borderRadius: BorderRadius.circular(14),
                  border: Border.all(color: colors.outlineVariant),
                  boxShadow: dark
                      ? null
                      : [
                          BoxShadow(
                            color: colors.onSurface.withValues(alpha: 0.045),
                            blurRadius: 12,
                            offset: const Offset(0, 3),
                          ),
                        ],
                ),
                child: ClipRRect(
                  borderRadius: BorderRadius.circular(14),
                  child: SingleChildScrollView(
                    scrollDirection: Axis.horizontal,
                    child: child,
                  ),
                ),
              ),
            ),
          ],
        ),
      );
    }
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        for (final (index, paragraph) in text.trim().split('\n\n').indexed)
          Padding(
            padding: EdgeInsets.only(top: index == 0 ? 0 : 11),
            child: Text(paragraph, style: style),
          ),
      ],
    );
  }
}

class WaitWave extends StatelessWidget {
  const WaitWave({super.key});

  @override
  Widget build(BuildContext context) {
    final color = Theme.of(context).colorScheme.primary;
    final reduced = MediaQuery.disableAnimationsOf(context);
    return TweenAnimationBuilder<double>(
      tween: Tween(begin: 0, end: 1),
      duration: reduced ? Duration.zero : const Duration(milliseconds: 860),
      builder: (context, progress, _) => SizedBox(
        height: 13,
        child: Row(
          children: [
            for (var index = 0; index < 4; index++)
              Container(
                width: 2,
                height: 3 + (1 + math.sin(10 * progress - index * 0.8)) * 3.5,
                margin: const EdgeInsets.only(right: 2),
                decoration: BoxDecoration(
                  color: color,
                  borderRadius: BorderRadius.circular(1),
                ),
              ),
          ],
        ),
      ),
    );
  }
}

class ReplyStroke extends StatelessWidget {
  const ReplyStroke({super.key, required this.appearing});

  final bool appearing;

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    final animate = appearing && !MediaQuery.disableAnimationsOf(context);
    return TweenAnimationBuilder<double>(
      key: ValueKey(animate),
      tween: Tween(begin: animate ? 1.0 : 0.0, end: 0.0),
      duration: animate ? const Duration(milliseconds: 640) : Duration.zero,
      curve: Curves.easeOutCubic,
      builder: (context, light, _) => SizedBox(
        width: 14,
        height: 2,
        child: DecoratedBox(
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(1),
            color: Color.lerp(colors.outline, colors.primary, light),
            boxShadow: light > 0
                ? [
                    BoxShadow(
                      color: colors.primary.withValues(alpha: light * .35),
                      blurRadius: 5,
                    ),
                  ]
                : null,
          ),
        ),
      ),
    );
  }
}

/// Vector brand mark painter matching AuraCard's layered card and sparkle emblem.
class AuraMarkPainter extends CustomPainter {
  const AuraMarkPainter({
    required this.primary,
    required this.ink,
    required this.surface,
  });

  final Color primary;
  final Color ink;
  final Color surface;

  @override
  void paint(Canvas canvas, Size size) {
    final center = Offset(size.width / 2, size.height / 2);
    final auraRect = Rect.fromCircle(center: center, radius: size.width * 0.55);
    canvas.drawCircle(
      center,
      size.width * 0.55,
      Paint()
        ..shader = RadialGradient(
          colors: [primary.withValues(alpha: 0.26), primary.withValues(alpha: 0)],
        ).createShader(auraRect),
    );

    canvas.save();
    canvas.translate(size.width * 0.40, size.height * 0.52);
    canvas.rotate(-0.20);
    final backCard = RRect.fromRectAndRadius(
      Rect.fromCenter(
        center: Offset.zero,
        width: size.width * 0.50,
        height: size.height * 0.66,
      ),
      const Radius.circular(3.2),
    );
    canvas.drawRRect(backCard, Paint()..color = primary.withValues(alpha: 0.28));
    canvas.drawRRect(
      backCard,
      Paint()
        ..color = primary.withValues(alpha: 0.45)
        ..style = PaintingStyle.stroke
        ..strokeWidth = 0.9,
    );
    canvas.restore();

    final frontRect = Rect.fromLTRB(
      size.width * 0.34,
      size.height * 0.18,
      size.width * 0.88,
      size.height * 0.86,
    );
    final frontCard = RRect.fromRectAndRadius(
      frontRect,
      const Radius.circular(3.5),
    );
    canvas.drawRRect(
      frontCard,
      Paint()
        ..shader = LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [Color.lerp(primary, ink, 0.28)!, primary],
        ).createShader(frontRect),
    );

    final sparkleCenter = frontRect.center;
    final r = size.width * 0.17;
    final q = r * 0.28;
    final sparkle = Path()
      ..moveTo(sparkleCenter.dx, sparkleCenter.dy - r)
      ..quadraticBezierTo(
        sparkleCenter.dx + q,
        sparkleCenter.dy - q,
        sparkleCenter.dx + r,
        sparkleCenter.dy,
      )
      ..quadraticBezierTo(
        sparkleCenter.dx + q,
        sparkleCenter.dy + q,
        sparkleCenter.dx,
        sparkleCenter.dy + r,
      )
      ..quadraticBezierTo(
        sparkleCenter.dx - q,
        sparkleCenter.dy + q,
        sparkleCenter.dx - r,
        sparkleCenter.dy,
      )
      ..quadraticBezierTo(
        sparkleCenter.dx - q,
        sparkleCenter.dy - q,
        sparkleCenter.dx,
        sparkleCenter.dy - r,
      )
      ..close();
    canvas.drawPath(sparkle, Paint()..color = surface);
  }

  @override
  bool shouldRepaint(covariant AuraMarkPainter oldDelegate) =>
      oldDelegate.primary != primary ||
      oldDelegate.ink != ink ||
      oldDelegate.surface != surface;
}

class SendGlintPainter extends CustomPainter {
  SendGlintPainter(this.progress, this.color) : super(repaint: progress);

  final Animation<double> progress;
  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    final t = progress.value;
    if (t <= 0 || t >= 1 || size.width < 70) return;
    final center = 26 + (size.width - 52) * Curves.easeOut.transform(t);
    final left = math.max(18.0, center - 36);
    final right = math.min(size.width - 18, center + 36);
    final peak = color.withValues(alpha: math.sin(t * math.pi) * 0.86);
    final transparent = color.withValues(alpha: 0);
    final paint = Paint()
      ..strokeWidth = 1.25
      ..shader = LinearGradient(colors: [transparent, peak, transparent])
          .createShader(Rect.fromLTRB(center - 36, 0, center + 36, 1));
    canvas.drawLine(Offset(left, 0.75), Offset(right, 0.75), paint);
  }

  @override
  bool shouldRepaint(covariant SendGlintPainter oldDelegate) =>
      oldDelegate.progress != progress || oldDelegate.color != color;
}
