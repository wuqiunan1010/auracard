import 'package:http/http.dart' as http;
import 'package:material_ui/material_ui.dart';

import 'model_client.dart';
import 'model_config.dart';
import 'privacy_dialog.dart';

class ModelSettingsPage extends StatefulWidget {
  const ModelSettingsPage({
    super.key,
    required this.store,
    required this.configuration,
  });
  final ModelStore store;
  final ModelConfiguration configuration;

  @override
  State<ModelSettingsPage> createState() => _ModelSettingsPageState();
}

class _ModelSettingsPageState extends State<ModelSettingsPage> {
  late var _configuration = widget.configuration;
  bool _saving = false;

  Future<void> _update(ModelConfiguration next) async {
    if (_saving) return;
    setState(() => _saving = true);
    try {
      await widget.store.save(next);
      if (mounted) setState(() => _configuration = next);
    } catch (_) {
      if (mounted) {
        ScaffoldMessenger.of(context)
            .showSnackBar(const SnackBar(content: Text('未能保存模型设置。')));
      }
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  Future<void> _edit([ModelProfile? profile]) async {
    final saved = await Navigator.of(context).push<ModelProfile>(
      MaterialPageRoute(
        builder: (context) =>
            _ProfileEditor(store: widget.store, profile: profile),
      ),
    );
    if (!mounted || saved == null) return;
    await _update(
      ModelConfiguration(
        activeId: saved.id,
        profiles: [
          ..._configuration.profiles.where(
            (entry) => entry.id != profile?.id && entry.id != saved.id,
          ),
          saved,
        ],
      ),
    );
  }

  Future<void> _remove(ModelProfile profile) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('删除模型配置？'),
        content: Text('「${profile.name}」的配置和本机保存的 Key 将被删除。'),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: const Text('取消'),
          ),
          TextButton(
            onPressed: () => Navigator.pop(context, true),
            child: const Text('删除'),
          ),
        ],
      ),
    );
    if (!mounted || confirmed != true) return;
    await _update(
      ModelConfiguration(
        activeId: _configuration.activeId == profile.id
            ? null
            : _configuration.activeId,
        profiles: _configuration.profiles
            .where((entry) => entry.id != profile.id)
            .toList(),
      ),
    );
    if (_configuration.profiles.every((entry) => entry.id != profile.id)) {
      try {
        await widget.store.writeKey(profile.id, '');
      } catch (_) {
        if (mounted) {
          ScaffoldMessenger.of(
            context,
          ).showSnackBar(const SnackBar(content: Text('模型配置已删除，但未能清除本机 Key。')));
        }
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    return PopScope(
      canPop: !_saving,
      child: Scaffold(
        appBar: AppBar(
          title: const Text('模型设置'),
          leading: BackButton(
            onPressed: () => Navigator.of(context).maybePop(),
          ),
        ),
        body: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 620),
            child: ListView(
              padding: const EdgeInsets.all(16),
              children: [
                ListTile(
                  leading: const Icon(Icons.offline_bolt_outlined),
                  title: const Text('本地演示'),
                  subtitle: const Text('使用预设回复，无需 API Key'),
                  selected: _configuration.active == null,
                  onTap: _saving
                      ? null
                      : () => _update(
                          ModelConfiguration(profiles: _configuration.profiles),
                        ),
                  trailing: _configuration.active == null
                      ? const Icon(Icons.check)
                      : null,
                ),
                for (final profile in _configuration.profiles)
                  ListTile(
                    leading: const Icon(Icons.dns_outlined),
                    title: Text(profile.name),
                    subtitle: Text(profile.model),
                    selected: _configuration.activeId == profile.id,
                    onTap: _saving
                        ? null
                        : () => _update(
                            ModelConfiguration(
                              activeId: profile.id,
                              profiles: _configuration.profiles,
                            ),
                          ),
                    trailing: PopupMenuButton<bool>(
                      tooltip: '管理模型',
                      enabled: !_saving,
                      onSelected: (edit) =>
                          edit ? _edit(profile) : _remove(profile),
                      itemBuilder: (context) => const [
                        PopupMenuItem(value: true, child: Text('编辑')),
                        PopupMenuItem(value: false, child: Text('删除')),
                      ],
                    ),
                  ),
                const SizedBox(height: 12),
                Align(
                  alignment: Alignment.centerLeft,
                  child: FilledButton.icon(
                    onPressed: _saving ? null : _edit,
                    icon: const Icon(Icons.add),
                    label: const Text('添加模型'),
                  ),
                ),
                const SizedBox(height: 24),
                const Divider(height: 1),
                const SizedBox(height: 8),
                ListTile(
                  leading: const Icon(Icons.shield_outlined),
                  title: const Text('隐私政策与使用协议'),
                  subtitle: const Text('查看本地数据存储、密钥保护及联网接口说明'),
                  trailing: const Icon(Icons.chevron_right_rounded),
                  onTap: () => showDialog<void>(
                    context: context,
                    builder: (_) => const PrivacyConsentDialog(reviewOnly: true),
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

class _ProfileEditor extends StatefulWidget {
  const _ProfileEditor({required this.store, this.profile});
  final ModelStore store;
  final ModelProfile? profile;

  @override
  State<_ProfileEditor> createState() => _ProfileEditorState();
}

class _ProfileEditorState extends State<_ProfileEditor> {
  final _form = GlobalKey<FormState>();
  late final _name = TextEditingController(text: widget.profile?.name);
  late final _base = TextEditingController(text: widget.profile?.base);
  late final _model = TextEditingController(text: widget.profile?.model);
  final _key = TextEditingController();
  final _newId = DateTime.now().microsecondsSinceEpoch.toString();
  late bool _tools = widget.profile?.tools ?? true;
  bool _busy = false;
  String? _status;

  @override
  void dispose() {
    _name.dispose();
    _base.dispose();
    _model.dispose();
    _key.dispose();
    super.dispose();
  }

  ModelProfile _profile({String? id}) => ModelProfile(
    id: id ?? widget.profile?.id ?? _newId,
    name: _name.text.trim(),
    base: _base.text.trim(),
    model: _model.text.trim(),
    tools: _tools,
  );

  Future<String> _resolveKey(ModelProfile profile) async {
    final key = _key.text.trim();
    final value = key.isNotEmpty
        ? key
        : profile.id == widget.profile?.id
        ? (await widget.store.readKey(profile.id) ?? '')
        : '';
    if (value.isEmpty &&
        !{'127.0.0.1', 'localhost', '::1'}.contains(profile.endpoint.host)) {
      throw const ModelRequestError('请输入 API Key。');
    }
    return value;
  }

  Future<void> _fetchModels() async {
    if (_busy) return;
    final previous = widget.profile;
    final draft = _profile();
    final profile =
        previous != null && previous.endpoint.origin != draft.endpoint.origin
        ? _profile(id: _newId)
        : draft;
    try {
      profile.modelsEndpoint;
    } on FormatException catch (error) {
      setState(() => _status = error.message);
      return;
    }

    setState(() {
      _busy = true;
      _status = null;
    });
    final client = http.Client();
    try {
      final key = await _resolveKey(profile);
      final models = await ModelClient(client).listModels(profile, key);
      if (!mounted) return;
      final picked = await showModalBottomSheet<String>(
        context: context,
        showDragHandle: true,
        useSafeArea: true,
        constraints: const BoxConstraints(maxWidth: 520),
        builder: (context) => SafeArea(
          top: false,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Padding(
                padding: const EdgeInsets.fromLTRB(20, 0, 20, 10),
                child: Text(
                  '选择可用模型（${models.length}）',
                  style: Theme.of(context).textTheme.titleLarge,
                ),
              ),
              Flexible(
                child: ListView.builder(
                  shrinkWrap: true,
                  itemCount: models.length,
                  itemBuilder: (context, index) {
                    final id = models[index];
                    return ListTile(
                      title: Text(id),
                      selected: id == _model.text.trim(),
                      trailing: id == _model.text.trim()
                          ? const Icon(Icons.check)
                          : null,
                      onTap: () => Navigator.pop(context, id),
                    );
                  },
                ),
              ),
            ],
          ),
        ),
      );
      if (mounted && picked != null) {
        setState(() {
          _model.text = picked;
          _status = '已选择 $picked';
        });
      }
    } on ModelRequestError catch (error) {
      if (mounted) setState(() => _status = error.message);
    } catch (_) {
      if (mounted) setState(() => _status = '未能获取模型列表，请检查接口地址或跨域设置。');
    } finally {
      client.close();
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _submit({required bool test}) async {
    if (!_form.currentState!.validate() || _busy) return;
    final previous = widget.profile;
    final draft = _profile();
    final profile =
        previous != null && previous.endpoint.origin != draft.endpoint.origin
        ? _profile(id: _newId)
        : draft;
    setState(() {
      _busy = true;
      _status = null;
    });
    final key = _key.text.trim();
    final client = test ? http.Client() : null;
    try {
      final value = await _resolveKey(profile);
      if (client != null) {
        await ModelClient(client).testConnection(profile, value);
        if (mounted) setState(() => _status = '连接成功');
      } else {
        if (key.isNotEmpty) await widget.store.writeKey(profile.id, key);
        if (mounted) Navigator.pop(context, profile);
      }
    } on ModelRequestError catch (error) {
      if (mounted) setState(() => _status = error.message);
    } catch (_) {
      if (mounted) {
        setState(
          () => _status = test ? '无法连接，请检查网络、接口地址或浏览器跨域设置。' : '未能写入本机安全存储。',
        );
      }
    } finally {
      client?.close();
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    String? requiredField(String? value) =>
        value == null || value.trim().isEmpty ? '请填写此项' : null;
    return Scaffold(
      appBar: AppBar(title: Text(widget.profile == null ? '添加模型' : '编辑模型')),
      body: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 620),
          child: Form(
            key: _form,
            child: ListView(
              padding: const EdgeInsets.all(20),
              children: [
                Wrap(
                  spacing: 8,
                  children: [
                    for (final template in modelTemplates)
                      ActionChip(
                        label: Text(template.name),
                        onPressed: _busy
                            ? null
                            : () {
                                _name.text = template.name;
                                _base.text = template.base;
                                _model.text = template.model;
                              },
                      ),
                  ],
                ),
                TextFormField(
                  controller: _name,
                  enabled: !_busy,
                  decoration: const InputDecoration(labelText: '配置名称'),
                  validator: requiredField,
                ),
                TextFormField(
                  controller: _base,
                  enabled: !_busy,
                  keyboardType: TextInputType.url,
                  decoration: const InputDecoration(labelText: 'Base URL'),
                  validator: (_) {
                    try {
                      _profile().endpoint;
                      return null;
                    } on FormatException catch (error) {
                      return error.message;
                    }
                  },
                ),
                TextFormField(
                  controller: _model,
                  enabled: !_busy,
                  decoration: InputDecoration(
                    labelText: 'Model',
                    suffixIcon: IconButton(
                      tooltip: '拉取模型列表',
                      onPressed: _busy ? null : _fetchModels,
                      icon: const Icon(Icons.manage_search_rounded),
                    ),
                  ),
                  validator: requiredField,
                ),
                TextFormField(
                  controller: _key,
                  enabled: !_busy,
                  obscureText: true,
                  autocorrect: false,
                  enableSuggestions: false,
                  decoration: InputDecoration(
                    labelText: 'API Key',
                    helperText: widget.profile == null
                        ? null
                        : '留空可继续使用已保存的 Key',
                  ),
                ),
                const SizedBox(height: 12),
                SwitchListTile(
                  contentPadding: EdgeInsets.zero,
                  title: const Text('启用工具调用'),
                  subtitle: const Text('关闭后使用普通文字回复'),
                  value: _tools,
                  onChanged: _busy
                      ? null
                      : (value) => setState(() => _tools = value),
                ),
                if (_status case final status?)
                  Padding(
                    padding: const EdgeInsets.symmetric(vertical: 8),
                    child: Semantics(liveRegion: true, child: Text(status)),
                  ),
                const SizedBox(height: 12),
                Wrap(
                  spacing: 12,
                  children: [
                    OutlinedButton(
                      onPressed: _busy ? null : () => _submit(test: true),
                      child: const Text('测试连接'),
                    ),
                    FilledButton(
                      onPressed: _busy ? null : () => _submit(test: false),
                      child: Text(_busy ? '请稍候…' : '保存并启用'),
                    ),
                  ],
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
