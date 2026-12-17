import 'package:material_ui/material_ui.dart';

import 'chat_session.dart';
import 'chat_widgets.dart';

enum ComposerAttachmentChoice { gallery, camera, file }

/// Bottom message composer featuring model/search chips, media/file attachments,
/// animated focus outline, and send/stop controls.
class ComposerBar extends StatelessWidget {
  const ComposerBar({
    super.key,
    required this.motion,
    required this.input,
    required this.inputFocus,
    required this.sendGlint,
    required this.activeModelName,
    required this.hasActiveModel,
    required this.webSearch,
    required this.generating,
    required this.pendingImages,
    required this.pendingFiles,
    required this.onShowModelPicker,
    required this.onToggleWebSearch,
    required this.onPickAttachment,
    required this.onRemoveImage,
    required this.onRemoveFile,
    required this.onSend,
    required this.onStop,
  });

  final Duration motion;
  final TextEditingController input;
  final FocusNode inputFocus;
  final Animation<double> sendGlint;
  final String activeModelName;
  final bool hasActiveModel;
  final bool webSearch;
  final bool generating;
  final List<ChatImage> pendingImages;
  final List<ChatAttachment> pendingFiles;
  final VoidCallback onShowModelPicker;
  final VoidCallback onToggleWebSearch;
  final ValueChanged<ComposerAttachmentChoice> onPickAttachment;
  final ValueChanged<int> onRemoveImage;
  final ValueChanged<int> onRemoveFile;
  final VoidCallback onSend;
  final VoidCallback onStop;

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    final dark = Theme.of(context).brightness == Brightness.dark;
    final canAddImage = !generating && pendingImages.length < 4;
    final canAddFile = !generating && pendingFiles.length < 3;

    return Padding(
      padding: const EdgeInsets.fromLTRB(20, 4, 20, 12),
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 740),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Padding(
              padding: const EdgeInsets.only(bottom: 7),
              child: SingleChildScrollView(
                scrollDirection: Axis.horizontal,
                child: Row(
                  children: [
                    ComposerChip(
                      icon: hasActiveModel
                          ? Icons.auto_awesome_outlined
                          : Icons.offline_bolt_outlined,
                      label: activeModelName,
                      trailingIcon: Icons.keyboard_arrow_down_rounded,
                      active: hasActiveModel,
                      dark: dark,
                      onTap: generating ? null : onShowModelPicker,
                    ),
                    const SizedBox(width: 8),
                    ComposerChip(
                      icon: Icons.language_rounded,
                      label: '联网搜索',
                      active: webSearch,
                      dark: dark,
                      onTap: generating ? null : onToggleWebSearch,
                    ),
                  ],
                ),
              ),
            ),
            CustomPaint(
              foregroundPainter: SendGlintPainter(sendGlint, colors.primary),
              child: ListenableBuilder(
                listenable: Listenable.merge([input, inputFocus]),
                builder: (context, _) {
                  final canSubmit =
                      input.text.trim().isNotEmpty ||
                      pendingImages.isNotEmpty ||
                      pendingFiles.isNotEmpty;
                  return AnimatedContainer(
                    duration: motion,
                    decoration: BoxDecoration(
                      color: colors.surfaceContainer,
                      borderRadius: BorderRadius.circular(18),
                      border: Border.all(
                        color: inputFocus.hasFocus
                            ? colors.outline
                            : colors.outlineVariant,
                      ),
                      boxShadow: dark
                          ? null
                          : [
                              BoxShadow(
                                color: colors.onSurface.withValues(alpha: 0.05),
                                blurRadius: 16,
                                offset: const Offset(0, 4),
                              ),
                              BoxShadow(
                                color: colors.onSurface.withValues(alpha: 0.03),
                                blurRadius: 3,
                                offset: const Offset(0, 1),
                              ),
                            ],
                    ),
                    padding: const EdgeInsets.fromLTRB(8, 7, 8, 7),
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        if (pendingImages.isNotEmpty)
                          Padding(
                            padding: const EdgeInsets.fromLTRB(8, 4, 8, 8),
                            child: SizedBox(
                              height: 64,
                              child: ListView.separated(
                                scrollDirection: Axis.horizontal,
                                itemCount: pendingImages.length,
                                separatorBuilder: (_, _) =>
                                    const SizedBox(width: 8),
                                itemBuilder: (context, index) => PendingThumb(
                                  image: pendingImages[index],
                                  onRemove: () => onRemoveImage(index),
                                ),
                              ),
                            ),
                          ),
                        if (pendingFiles.isNotEmpty)
                          Padding(
                            padding: const EdgeInsets.fromLTRB(8, 2, 8, 8),
                            child: Wrap(
                              spacing: 8,
                              runSpacing: 6,
                              children: [
                                for (var i = 0; i < pendingFiles.length; i++)
                                  PendingFileChip(
                                    file: pendingFiles[i],
                                    onTap: () => showDialog<void>(
                                      context: context,
                                      builder: (_) => AttachmentPreviewDialog(
                                        attachment: pendingFiles[i],
                                      ),
                                    ),
                                    onRemove: () => onRemoveFile(i),
                                  ),
                              ],
                            ),
                          ),
                        Row(
                          crossAxisAlignment: CrossAxisAlignment.end,
                          children: [
                            PopupMenuButton<ComposerAttachmentChoice>(
                              tooltip: '添加图片或文件',
                              enabled: canAddImage || canAddFile,
                              onSelected: onPickAttachment,
                              icon: Icon(
                                Icons.add_circle_outline_rounded,
                                size: 22,
                                color: (canAddImage || canAddFile)
                                    ? colors.onSurfaceVariant
                                    : colors.outline,
                              ),
                              itemBuilder: (context) => [
                                PopupMenuItem(
                                  value: ComposerAttachmentChoice.gallery,
                                  enabled: canAddImage,
                                  child: const Row(
                                    children: [
                                      Icon(
                                        Icons.photo_library_outlined,
                                        size: 18,
                                      ),
                                      SizedBox(width: 8),
                                      Text('从相册选择图片'),
                                    ],
                                  ),
                                ),
                                PopupMenuItem(
                                  value: ComposerAttachmentChoice.camera,
                                  enabled: canAddImage,
                                  child: const Row(
                                    children: [
                                      Icon(
                                        Icons.photo_camera_outlined,
                                        size: 18,
                                      ),
                                      SizedBox(width: 8),
                                      Text('拍照识图'),
                                    ],
                                  ),
                                ),
                                PopupMenuItem(
                                  value: ComposerAttachmentChoice.file,
                                  enabled: canAddFile,
                                  child: const Row(
                                    children: [
                                      Icon(
                                        Icons.attach_file_rounded,
                                        size: 18,
                                      ),
                                      SizedBox(width: 8),
                                      Text('添加代码或文档'),
                                    ],
                                  ),
                                ),
                              ],
                            ),
                            Expanded(
                              child: TextField(
                                controller: input,
                                focusNode: inputFocus,
                                minLines: 1,
                                maxLines: 5,
                                textInputAction: TextInputAction.send,
                                onSubmitted: (_) => onSend(),
                                style: TextStyle(
                                  color: colors.onSurface,
                                  fontSize: 15,
                                ),
                                decoration: InputDecoration(
                                  border: InputBorder.none,
                                  hintText: generating
                                      ? 'Aura 正在回复…'
                                      : (pendingImages.isNotEmpty ||
                                            pendingFiles.isNotEmpty)
                                      ? '针对附件加点说明，或直接发送'
                                      : '给 Aura 发消息',
                                  hintStyle: TextStyle(
                                    color: colors.onSurfaceVariant,
                                  ),
                                  contentPadding: const EdgeInsets.symmetric(
                                    vertical: 13,
                                  ),
                                ),
                              ),
                            ),
                            const SizedBox(width: 8),
                            IconButton.filled(
                              tooltip: generating ? '停止生成' : '发送',
                              onPressed: generating
                                  ? onStop
                                  : !canSubmit
                                  ? null
                                  : onSend,
                              style: IconButton.styleFrom(
                                backgroundColor: generating
                                    ? colors.outlineVariant
                                    : colors.onSurface,
                                foregroundColor: generating
                                    ? colors.onSurface
                                    : colors.surface,
                                disabledBackgroundColor: dark
                                    ? colors.outlineVariant
                                    : colors.onSurface.withValues(alpha: 0.08),
                                disabledForegroundColor:
                                    colors.onSurfaceVariant,
                              ),
                              icon: AnimatedSwitcher(
                                duration: motion,
                                child: Icon(
                                  generating
                                      ? Icons.stop_rounded
                                      : Icons.arrow_upward,
                                  key: ValueKey(generating),
                                ),
                              ),
                            ),
                          ],
                        ),
                      ],
                    ),
                  );
                },
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class ComposerChip extends StatelessWidget {
  const ComposerChip({
    super.key,
    required this.icon,
    required this.label,
    required this.active,
    required this.dark,
    required this.onTap,
    this.trailingIcon,
  });

  final IconData icon;
  final String label;
  final bool active;
  final bool dark;
  final VoidCallback? onTap;
  final IconData? trailingIcon;

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    final radius = BorderRadius.circular(999);
    return DecoratedBox(
      decoration: BoxDecoration(
        borderRadius: radius,
        boxShadow: dark
            ? null
            : [
                BoxShadow(
                  color: colors.onSurface.withValues(alpha: 0.04),
                  blurRadius: 8,
                  offset: const Offset(0, 2),
                ),
              ],
      ),
      child: Material(
        color: active
            ? Color.alphaBlend(
                colors.primary.withValues(alpha: dark ? 0.22 : 0.10),
                colors.surfaceContainer,
              )
            : colors.surfaceContainer,
        shape: RoundedRectangleBorder(
          borderRadius: radius,
          side: BorderSide(
            color: active
                ? colors.primary.withValues(alpha: 0.55)
                : colors.outlineVariant,
          ),
        ),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: onTap,
          borderRadius: radius,
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 11, vertical: 6),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Icon(
                  icon,
                  size: 14,
                  color: active ? colors.primary : colors.onSurfaceVariant,
                ),
                const SizedBox(width: 5),
                Text(
                  label,
                  style: TextStyle(
                    color: active ? colors.primary : colors.onSurface,
                    fontSize: 12,
                    fontWeight: active ? FontWeight.w600 : FontWeight.w500,
                  ),
                ),
                if (trailingIcon != null) ...[
                  const SizedBox(width: 2),
                  Icon(
                    trailingIcon,
                    size: 15,
                    color: active ? colors.primary : colors.onSurfaceVariant,
                  ),
                ],
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class PendingThumb extends StatelessWidget {
  const PendingThumb({super.key, required this.image, required this.onRemove});

  final ChatImage image;
  final VoidCallback onRemove;

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    return Stack(
      clipBehavior: Clip.none,
      children: [
        ClipRRect(
          borderRadius: BorderRadius.circular(10),
          child: Image.memory(
            image.bytes,
            width: 60,
            height: 60,
            fit: BoxFit.cover,
          ),
        ),
        Positioned(
          top: -4,
          right: -4,
          child: GestureDetector(
            onTap: onRemove,
            child: Tooltip(
              message: '移除图片',
              child: Container(
                width: 20,
                height: 20,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  color: colors.onSurface,
                  border: Border.all(color: colors.surface, width: 1.5),
                ),
                child: Icon(
                  Icons.close_rounded,
                  size: 12,
                  color: colors.surface,
                ),
              ),
            ),
          ),
        ),
      ],
    );
  }
}

class PendingFileChip extends StatelessWidget {
  const PendingFileChip({
    super.key,
    required this.file,
    required this.onTap,
    required this.onRemove,
  });

  final ChatAttachment file;
  final VoidCallback onTap;
  final VoidCallback onRemove;

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    return Material(
      color: colors.surface,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(10),
        side: BorderSide(color: colors.outlineVariant),
      ),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(9, 5, 4, 5),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(Icons.description_outlined, size: 15, color: colors.primary),
              const SizedBox(width: 5),
              ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 160),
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
              const SizedBox(width: 4),
              Text(
                file.sizeLabel,
                style: TextStyle(color: colors.onSurfaceVariant, fontSize: 11),
              ),
              const SizedBox(width: 2),
              InkWell(
                onTap: onRemove,
                borderRadius: BorderRadius.circular(999),
                child: Padding(
                  padding: const EdgeInsets.all(2),
                  child: Icon(
                    Icons.close_rounded,
                    size: 14,
                    color: colors.onSurfaceVariant,
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
