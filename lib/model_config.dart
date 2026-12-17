import 'dart:convert';

import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:shared_preferences/shared_preferences.dart';

typedef ModelTemplate = ({String name, String base, String model});

const modelTemplates = <ModelTemplate>[
  (name: 'OpenAI', base: 'https://api.openai.com/v1', model: 'gpt-4.1-mini'),
  (
    name: 'DeepSeek',
    base: 'https://api.deepseek.com/v1',
    model: 'deepseek-chat',
  ),
  (name: '火山方舟', base: 'https://ark.cn-beijing.volces.com/api/v3', model: ''),
  (name: 'Ollama', base: 'http://localhost:11434/v1', model: ''),
];

class ModelProfile {
  const ModelProfile({
    required this.id,
    required this.name,
    required this.base,
    required this.model,
    this.tools = true,
  });

  factory ModelProfile.fromJson(Map json) => ModelProfile(
    id: json['id'] as String,
    name: json['name'] as String,
    base: json['base'] as String,
    model: json['model'] as String,
    tools: json['tools'] != false,
  );

  final String id;
  final String name;
  final String base;
  final String model;
  final bool tools;

  Uri get endpoint => _resolve('/chat/completions');

  Uri get modelsEndpoint => _resolve('/models');

  Uri _resolve(String suffix) {
    final uri = Uri.tryParse(base.trim());
    const loopback = {'localhost', '127.0.0.1', '::1'};
    if (uri == null ||
        uri.host.isEmpty ||
        uri.userInfo.isNotEmpty ||
        uri.hasQuery ||
        uri.hasFragment ||
        (uri.scheme != 'https' &&
            !(uri.scheme == 'http' && loopback.contains(uri.host)))) {
      throw const FormatException('Base URL 必须使用 HTTPS，本机 Ollama 可用 HTTP');
    }
    var path = uri.path.replaceFirst(RegExp(r'/+$'), '');
    if (path.endsWith('/chat/completions')) {
      path = path.substring(0, path.length - '/chat/completions'.length);
    }
    return uri.replace(path: '$path$suffix');
  }

  Map<String, Object> toJson() => {
    'id': id,
    'name': name,
    'base': base,
    'model': model,
    'tools': tools,
  };
}

class ModelConfiguration {
  const ModelConfiguration({this.activeId, this.profiles = const []});
  final String? activeId;
  final List<ModelProfile> profiles;

  ModelProfile? get active =>
      profiles.where((profile) => profile.id == activeId).firstOrNull;
}

class ModelStore {
  static const _configurationKey = 'auracard.models.v1';
  static const _webSearchKey = 'auracard.web_search.v1';

  final _preferences = SharedPreferencesAsync();
  final _secrets = const FlutterSecureStorage();

  Future<bool> loadWebSearch() async =>
      await _preferences.getBool(_webSearchKey) ?? false;

  Future<void> saveWebSearch(bool enabled) =>
      _preferences.setBool(_webSearchKey, enabled);

  Future<ModelConfiguration> load() async {
    final stored = await _preferences.getString(_configurationKey);
    if (stored == null) return const ModelConfiguration();
    final json = jsonDecode(stored) as Map;
    return ModelConfiguration(
      activeId: json['activeId'] as String?,
      profiles: (json['profiles'] as List)
          .map((profile) => ModelProfile.fromJson(profile as Map))
          .toList(),
    );
  }

  Future<void> save(ModelConfiguration config) => _preferences.setString(
    _configurationKey,
    jsonEncode({
      'activeId': config.activeId,
      'profiles': config.profiles.map((profile) => profile.toJson()).toList(),
    }),
  );

  Future<String?> readKey(String id) =>
      _secrets.read(key: 'auracard.api-key.$id');

  Future<void> writeKey(String id, String key) => key.isEmpty
      ? _secrets.delete(key: 'auracard.api-key.$id')
      : _secrets.write(key: 'auracard.api-key.$id', value: key);
}
