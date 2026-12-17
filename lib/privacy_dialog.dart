import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// Tracks whether the user has accepted AuraCard's privacy policy and terms.
class PrivacyConsentStore {
  const PrivacyConsentStore();

  static const _key = 'auracard.privacy_accepted.v1';

  Future<bool> isAccepted() async =>
      await SharedPreferencesAsync().getBool(_key) ?? false;

  Future<void> markAccepted() =>
      SharedPreferencesAsync().setBool(_key, true);

  Future<void> reset() => SharedPreferencesAsync().remove(_key);
}

/// First-launch consent and settings review dialog explaining AuraCard's
/// local-first storage and BYOK network behavior.
class PrivacyConsentDialog extends StatefulWidget {
  const PrivacyConsentDialog({super.key, this.reviewOnly = false});

  final bool reviewOnly;

  @override
  State<PrivacyConsentDialog> createState() => _PrivacyConsentDialogState();
}

class _PrivacyConsentDialogState extends State<PrivacyConsentDialog> {
  bool _declinedWarning = false;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    final dark = theme.brightness == Brightness.dark;

    return PopScope(
      canPop: widget.reviewOnly,
      child: AlertDialog(
        titlePadding: const EdgeInsets.fromLTRB(22, 20, 22, 8),
        contentPadding: const EdgeInsets.fromLTRB(22, 4, 22, 12),
        actionsPadding: const EdgeInsets.fromLTRB(16, 4, 16, 16),
        title: Row(
          children: [
            Container(
              width: 34,
              height: 34,
              decoration: BoxDecoration(
                color: colors.primary.withValues(alpha: dark ? 0.22 : 0.12),
                borderRadius: BorderRadius.circular(10),
              ),
              child: Icon(
                Icons.shield_outlined,
                color: colors.primary,
                size: 19,
              ),
            ),
            const SizedBox(width: 10),
            const Expanded(
              child: Text(
                '隐私政策与使用协议',
                style: TextStyle(fontSize: 18, fontWeight: FontWeight.w700),
              ),
            ),
          ],
        ),
        content: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 420, maxHeight: 360),
          child: SingleChildScrollView(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(
                  '感谢使用 AuraCard！在您开始体验前，请阅读并确认以下数据与权限说明：',
                  style: TextStyle(
                    color: colors.onSurface,
                    fontSize: 13.5,
                    height: 1.5,
                  ),
                ),
                const SizedBox(height: 12),
                const _PolicySection(
                  icon: Icons.storage_outlined,
                  title: '1. 本地优先的数据存储',
                  body:
                      '您的会话记录、交互卡片状态、图片附件及代码/文本文件均保存在本地设备应用数据目录（SQLite 数据库及本地附件目录）中，我们不设自有云端账号，也不会私自收集或上传您的聊天内容。',
                ),
                const _PolicySection(
                  icon: Icons.key_outlined,
                  title: '2. 模型接口与密钥安全（BYOK）',
                  body:
                      '您填写的模型 API Key 会通过系统安全存储（Android Keystore / iOS Keychain / 系统凭据库）加密保存。仅当您发送消息或点击测试连接时，应用才会直接向您配置的模型服务地址发起加密传输请求。',
                ),
                const _PolicySection(
                  icon: Icons.public_outlined,
                  title: '3. 联网搜索与实时气象能力',
                  body:
                      '当您主动开启“联网搜索”或触发天气卡片时，检索关键词、网页 URL 或城市名将分别请求公开检索站点及 Open-Meteo 公共天气接口，用于为您生成实时准确的回答。',
                ),
                const _PolicySection(
                  icon: Icons.perm_media_outlined,
                  title: '4. 设备权限用途',
                  body:
                      '相册、相机及本地文件读取权限仅在您主动点击输入框左下角“+”添加图片、拍照识图或附加文档时触发；未操作时不会后台访问。',
                ),
                if (_declinedWarning) ...[
                  const SizedBox(height: 6),
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 10,
                      vertical: 8,
                    ),
                    decoration: BoxDecoration(
                      color: colors.errorContainer.withValues(alpha: 0.65),
                      borderRadius: BorderRadius.circular(10),
                    ),
                    child: Text(
                      '需要同意《隐私政策与使用协议》后方可继续使用 AuraCard。',
                      style: TextStyle(
                        color: colors.onErrorContainer,
                        fontSize: 12.5,
                      ),
                    ),
                  ),
                ],
              ],
            ),
          ),
        ),
        actions: widget.reviewOnly
            ? [
                FilledButton(
                  onPressed: () => Navigator.of(context).pop(true),
                  child: const Text('我知道了'),
                ),
              ]
            : [
                TextButton(
                  onPressed: () {
                    setState(() => _declinedWarning = true);
                    SystemNavigator.pop();
                  },
                  child: Text(
                    '不同意并退出',
                    style: TextStyle(color: colors.onSurfaceVariant),
                  ),
                ),
                FilledButton(
                  onPressed: () => Navigator.of(context).pop(true),
                  child: const Text('同意并继续'),
                ),
              ],
      ),
    );
  }
}

class _PolicySection extends StatelessWidget {
  const _PolicySection({
    required this.icon,
    required this.title,
    required this.body,
  });

  final IconData icon;
  final String title;
  final String body;

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    return Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Padding(
            padding: const EdgeInsets.only(top: 2),
            child: Icon(icon, size: 16, color: colors.primary),
          ),
          const SizedBox(width: 8),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  title,
                  style: TextStyle(
                    color: colors.onSurface,
                    fontSize: 13.5,
                    fontWeight: FontWeight.w600,
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  body,
                  style: TextStyle(
                    color: colors.onSurfaceVariant,
                    fontSize: 12.5,
                    height: 1.48,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
