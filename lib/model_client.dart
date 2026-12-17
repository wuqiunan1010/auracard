import 'dart:async';
import 'dart:convert';

import 'package:http/http.dart' as http;

import 'card_data.dart';
import 'chat_session.dart';
import 'model_config.dart';
import 'weather_client.dart';
import 'web_search_client.dart';

sealed class ModelEvent {}

class ModelReasoning extends ModelEvent {
  ModelReasoning(this.text);
  final String text;
}

class ModelText extends ModelEvent {
  ModelText(this.text);
  final String text;
}

class ModelCardPending extends ModelEvent {}

class ModelCard extends ModelEvent {
  ModelCard(this.card);
  final ChatCard card;
}

class ModelRequestError implements Exception {
  const ModelRequestError(this.message, {this.allowPlainRetry = false});
  final String message;
  final bool allowPlainRetry;
}

class ModelClient {
  ModelClient(this.httpClient);

  final http.Client httpClient;

  Future<void> testConnection(ModelProfile profile, String key) async {
    final response = await _request(profile, key, [
      {'role': 'user', 'content': 'Reply with OK.'},
    ], stream: false);
    final body = await response.stream.bytesToString().timeout(
      const Duration(seconds: 20),
    );
    final value = jsonDecode(body);
    if (value is! Map ||
        value['choices'] is! List ||
        (value['choices'] as List).isEmpty) {
      throw const ModelRequestError('接口未返回有效的 Chat Completions 响应。');
    }
  }

  Future<List<String>> listModels(ModelProfile profile, String key) async {
    final request = http.Request('GET', profile.modelsEndpoint)
      ..followRedirects = false
      ..headers.addAll({
        if (key.isNotEmpty) 'authorization': 'Bearer $key',
      });
    final response = await httpClient
        .send(request)
        .timeout(const Duration(seconds: 15));
    if (response.statusCode < 200 || response.statusCode >= 300) {
      throw ModelRequestError('拉取模型列表失败（HTTP ${response.statusCode}）。');
    }
    final body = await response.stream.bytesToString().timeout(
      const Duration(seconds: 15),
    );
    final decoded = jsonDecode(body);
    final items = switch (decoded) {
      {'data': final List list} => list,
      {'models': final List list} => list,
      _ => const [],
    };
    final ids = <String>{};
    for (final item in items) {
      if (item case {'id': final String id} when id.trim().isNotEmpty) {
        ids.add(id.trim());
      } else if (item case {'name': final String name} when name.trim().isNotEmpty) {
        ids.add(name.trim());
      }
    }
    if (ids.isEmpty) {
      throw const ModelRequestError('接口未返回可用的模型列表。');
    }
    return ids.toList()..sort();
  }

  Stream<ModelEvent> chat(
    ModelProfile profile,
    String key,
    List<ChatMessage> history, {
    bool webSearch = false,
    DateTime? now,
  }) async* {
    final current = now ?? DateTime.now();
    const weekdays = ['Mon', 'Tue', 'Wed', 'Thu', 'Fri', 'Sat', 'Sun'];
    final stamp =
        '${current.year.toString().padLeft(4, '0')}-'
        '${current.month.toString().padLeft(2, '0')}-'
        '${current.day.toString().padLeft(2, '0')} '
        '${current.hour.toString().padLeft(2, '0')}:'
        '${current.minute.toString().padLeft(2, '0')} '
        '(${weekdays[current.weekday - 1]})';
    final trimmedHistory = _trimHistoryForContext(history);
    final imageTurns = <int>{};
    for (var i = trimmedHistory.length - 1; i >= 0; i--) {
      if (trimmedHistory[i].images.isNotEmpty) {
        imageTurns.add(i);
        if (imageTurns.length >= 2) break;
      }
    }
    final messages = <Json>[
      {
        'role': 'system',
        'content':
            'Current local date & time: $stamp. Respond in the user language. Prefer pairing your answer with one or more interactive card tools whenever applicable rather than plain text alone: use checklist_card for tasks/packing, timeline_card for schedules/itineraries/plans, comparison_card for comparing options (recommendation must match an option name), chart_card for numbers/budgets/breakdowns/trends, timer_card for focus/pomodoro/countdowns, flashcard_card for study/quizzes/vocabulary, calculator_card for budget/pace/split estimates, preference_card to clarify preferences before recommending, draft_card for copywriting/emails/PR descriptions/reports, summary_card for structured takeaways/specs/meeting notes, code_card for code snippets/CLI commands/SQL/configs, table_card for structured multi-column tables/lists (avoid outputting raw Markdown tables when table_card applies), action_card for next-step quick choices, and weather_card for city weather (supports days=3..16, never invent current conditions). Always invoke real tool calls for cards and NEVER write placeholder text like [next card] or [action card].${webSearch ? ' When asked about recent news, docs, versions, or unfamiliar facts—or whenever another tool result does not cover everything the user asked—NEVER tell the user to check a website manually: proactively call web_search (use keyword queries, never pass search engine URLs to web_fetch) and web_fetch on authoritative result URLs (or user-shared URLs) to retrieve the needed details yourself.' : ''} When a card tool fails, explain in plain text.',
      },
      for (var i = 0; i < trimmedHistory.length; i++)
        {
          'role': trimmedHistory[i].fromUser ? 'user' : 'assistant',
          'content': _messageContent(
            trimmedHistory[i],
            includeImages: imageTurns.contains(i),
          ),
        },
    ];

    final enabledTools = [
      if (profile.tools) ...CardRegistry.tools,
      if (webSearch) ...[
        CardRegistry.webSearchTool,
        CardRegistry.webFetchTool,
      ],
    ];

    var useTools = enabledTools.isNotEmpty;
    var hasEmittedText = false;
    var needParagraphBreak = false;
    const maxToolRounds = 4;

    for (var round = 0; round <= maxToolRounds; round++) {
      final allowToolsThisRound = useTools && round < maxToolRounds;
      final requestMessages = allowToolsThisRound || round == 0
          ? messages
          : [
              ...messages,
              const {
                'role': 'user',
                'content': '请直接根据以上已经获取的检索与网页内容给出最终回答，不要再输出或调用任何工具。',
              },
            ];
      http.StreamedResponse response;
      try {
        response = await _request(
          profile,
          key,
          requestMessages,
          tools: allowToolsThisRound ? enabledTools : const [],
        );
      } on ModelRequestError catch (error) {
        if (!allowToolsThisRound || !error.allowPlainRetry) rethrow;
        useTools = false;
        response = await _request(profile, key, requestMessages);
      }

      final calls = <int, _ToolCall>{};
      final roundText = StringBuffer();
      final dsmlFilter = _DsmlStreamFilter();
      var pending = false;

      await for (final delta in _events(response)) {
        final reasoning = delta['reasoning_content'] ?? delta['reasoning'];
        if (reasoning is String && reasoning.isNotEmpty) {
          yield ModelReasoning(reasoning);
        }
        final text = delta['content'];
        if (text is String && text.isNotEmpty) {
          final visible = dsmlFilter.push(text);
          if (dsmlFilter.hasDsml && !pending) {
            pending = true;
            yield ModelCardPending();
          }
          if (visible.isNotEmpty) {
            final chunk = needParagraphBreak && roundText.isEmpty
                ? '\n\n$visible'
                : visible;
            needParagraphBreak = false;
            hasEmittedText = true;
            roundText.write(visible);
            yield ModelText(chunk);
          }
        }
        final fragments = delta['tool_calls'];
        if (fragments is! List) continue;
        for (final fragment in fragments.whereType<Map>()) {
          final index = fragment['index'];
          if (index is! int || index < 0 || index >= 8) {
            throw const ModelRequestError('模型返回了无效的卡片调用。');
          }
          if (!pending) {
            pending = true;
            yield ModelCardPending();
          }
          calls.putIfAbsent(index, _ToolCall.new).add(fragment);
        }
      }

      final tailVisible = dsmlFilter.flush();
      if (tailVisible.isNotEmpty) {
        final chunk = needParagraphBreak && roundText.isEmpty
            ? '\n\n$tailVisible'
            : tailVisible;
        needParagraphBreak = false;
        hasEmittedText = true;
        roundText.write(tailVisible);
        yield ModelText(chunk);
      }

      if (calls.isEmpty && dsmlFilter.dsmlText.isNotEmpty) {
        final parsed = _parseDsmlCalls(dsmlFilter.dsmlText, round);
        for (var i = 0; i < parsed.length; i++) {
          calls[i] = parsed[i];
        }
      }

      if (calls.isEmpty) return;

      final ordered = calls.keys.toList()..sort();
      final resolved = [for (final index in ordered) calls[index]!];
      if (resolved.any((call) => call.id.isEmpty || call.name.isEmpty)) {
        throw const ModelRequestError('卡片参数未完整返回。');
      }
      messages.add({
        'role': 'assistant',
        'content': roundText.isEmpty ? null : roundText.toString(),
        'tool_calls': [for (final call in resolved) call.toJson()],
      });

      for (final call in resolved) {
        String result;
        try {
          final payload = Map<String, Object?>.from(
            jsonDecode(call.arguments.toString()) as Map,
          );
          if (call.name == 'web_fetch') {
            final page = await WebSearchClient(httpClient).fetchPage(
              payload['url'] as String,
            );
            result = jsonEncode(page);
          } else {
            final ChatCard card;
            if (call.name == 'web_search') {
              card = await WebSearchClient(httpClient).search(
                payload['query'] as String,
              );
            } else {
              final type = CardRegistry.toolType(call.name);
              card = type == CardType.weather
                  ? await WeatherClient(httpClient).forecast(
                      payload['city'] as String,
                      days: (payload['days'] as num?)?.round() ?? 3,
                    )
                  : CardRegistry.validate(type, payload);
            }
            yield ModelCard(card);
            result = jsonEncode({'shown': true, ...card.toJson()});
          }
        } on FormatException catch (error) {
          result = jsonEncode({'shown': false, 'error': error.message});
        } catch (_) {
          result = jsonEncode({
            'shown': false,
            'error': '工具执行失败或目标服务暂不可用，请换个方式重试或用普通文字说明。',
          });
        }
        messages.add({
          'role': 'tool',
          'tool_call_id': call.id,
          'content': result,
        });
      }

      if (hasEmittedText) needParagraphBreak = true;
    }
  }

  List<ChatMessage> _trimHistoryForContext(List<ChatMessage> history) {
    const maxMessages = 24;
    const maxChars = 24000;
    final nonEmpty = [
      for (final message in history)
        if (message.text.isNotEmpty ||
            message.cards.isNotEmpty ||
            message.images.isNotEmpty ||
            message.files.isNotEmpty)
          message,
    ];
    if (nonEmpty.isEmpty) return const [];
    final kept = <ChatMessage>[];
    var totalChars = 0;
    for (var i = nonEmpty.length - 1; i >= 0; i--) {
      if (kept.length >= maxMessages) break;
      final message = nonEmpty[i];
      final weight = _estimateMessageChars(message);
      if (kept.isNotEmpty && totalChars + weight > maxChars) break;
      kept.add(message);
      totalChars += weight;
    }
    return kept.reversed.toList();
  }

  int _estimateMessageChars(ChatMessage message) {
    var count = message.text.length + (message.cards.length * 220);
    for (final file in message.files) {
      count += file.textContent.length.clamp(0, 12000) + file.name.length;
    }
    return count;
  }

  Object _messageContent(ChatMessage message, {bool includeImages = true}) {
    final buffer = StringBuffer(message.text);
    for (final file in message.files) {
      if (buffer.isNotEmpty) buffer.writeln('\n');
      final body = file.textContent.length > 12000
          ? '${file.textContent.substring(0, 12000)}\n...(内容已截断)'
          : file.textContent;
      buffer.writeln('[附件文件: ${file.name} (${file.sizeLabel})]');
      buffer.writeln('```');
      buffer.writeln(body);
      buffer.write('```');
    }
    if (!includeImages && message.images.isNotEmpty) {
      if (buffer.isNotEmpty) buffer.write('\n');
      buffer.write('[历史图片 × ${message.images.length}]');
    }
    if (message.cards.isNotEmpty) {
      if (buffer.isNotEmpty) buffer.write('\n');
      buffer.write(
        '（已向用户展示交互卡片：${jsonEncode(message.cards.map((card) => card.toJson()).toList())}）',
      );
    }
    final text = buffer.toString();
    if (!includeImages || message.images.isEmpty) return text;
    return [
      {'type': 'text', 'text': text.isEmpty ? '请结合图片内容回答。' : text},
      for (final image in message.images)
        {
          'type': 'image_url',
          'image_url': {'url': image.dataUri},
        },
    ];
  }

  Future<http.StreamedResponse> _request(
    ModelProfile profile,
    String key,
    List<Json> messages, {
    bool stream = true,
    List<Json> tools = const [],
  }) async {
    final request = http.Request('POST', profile.endpoint)
      ..followRedirects = false
      ..headers.addAll({
        'content-type': 'application/json',
        if (key.isNotEmpty) 'authorization': 'Bearer $key',
      })
      ..body = jsonEncode({
        'model': profile.model,
        'messages': messages,
        'stream': stream,
        if (tools.isNotEmpty) 'tools': tools,
      });
    final response = await httpClient
        .send(request)
        .timeout(const Duration(seconds: 25));
    if (response.statusCode >= 200 && response.statusCode < 300) {
      return response;
    }
    final code = response.statusCode;
    final body = (await response.stream.bytesToString().timeout(
      const Duration(seconds: 8),
    )).toLowerCase();
    final imageRejected =
        (code == 400 || code == 422) &&
        (body.contains('image') ||
            body.contains('vision') ||
            body.contains('multimodal'));
    throw ModelRequestError(
      imageRejected
          ? '当前模型不支持图片输入，请切换支持视觉的模型或仅发送文字。'
          : switch (code) {
              401 || 403 => '模型服务拒绝访问，请检查 API Key 和权限。',
              429 => '模型服务请求太频繁或额度已用完，请稍后再试。',
              _ => '模型服务返回 HTTP $code，请检查接口地址和模型名称。',
            },
      allowPlainRetry:
          (code == 400 || code == 422) &&
          (body.contains('tool') || body.contains('function')),
    );
  }

  Stream<Map> _events(http.StreamedResponse response) async* {
    final sse = response.headers['content-type'] ?? '';
    if (sse.contains('application/json') && !sse.contains('event-stream')) {
      final json = jsonDecode(
        await response.stream.bytesToString().timeout(
          const Duration(seconds: 30),
        ),
      );
      if (json case {'choices': [{'message': final Map message}, ...]}) {
        final tools = message['tool_calls'];
        yield {
          ...message,
          if (tools is List)
            'tool_calls': [
              for (final (index, call) in tools.indexed)
                if (call is Map) {...call, 'index': index},
            ],
        };
        return;
      }
      throw const ModelRequestError('接口未返回有效的模型回复。');
    }
    final data = <String>[];
    var finished = false;
    await for (final line
        in response.stream
            .transform(utf8.decoder)
            .transform(const LineSplitter())
            .timeout(const Duration(seconds: 40))) {
      if (line.startsWith('data:')) {
        data.add(line.substring(5).trimLeft());
        if (data.singleOrNull == '[DONE]') return;
      } else if (line.isEmpty && data.isNotEmpty) {
        final decoded = jsonDecode(data.join('\n'));
        data.clear();
        if (decoded is Map && decoded['error'] != null) {
          throw const ModelRequestError('模型服务中断了回复。');
        }
        if (decoded case {'choices': [final Map choice, ...]}) {
          finished = choice['finish_reason'] != null;
          final delta = choice['delta'];
          if (delta is Map) yield delta;
        }
      }
    }
    if (!finished) throw const ModelRequestError('连接提前结束，已保留收到的内容。');
  }
}

class _ToolCall {
  String id = '';
  String name = '';
  final arguments = StringBuffer();

  void add(Map fragment) {
    if (fragment['id'] case final String value) id = value;
    if (fragment['function'] case final Map function) {
      if (function['name'] case final String part) name += part;
      if (function['arguments'] case final String part) arguments.write(part);
    }
  }

  Json toJson() => {
    'id': id,
    'type': 'function',
    'function': {'name': name, 'arguments': arguments.toString()},
  };
}

class _DsmlStreamFilter {
  static final _startTag = RegExp(r'<\s*[｜|]+\s*DSML\s*[｜|]+');
  static final _endTag = RegExp(
    r'</\s*[｜|]+\s*DSML\s*[｜|]+\s*(?:function_)?calls\s*>',
  );
  static final _possiblePrefix = RegExp(r'^<\s*[｜|]*[DSML\s｜|]*$');
  static final _cardPlaceholder = RegExp(
    r'(?:\r?\n)?\[\s*(?:next[\s_]*card|action[\s_]*card|(?:checklist|weather|comparison|chart|timer|flashcard|calculator|preference|draft|summary|code|table|search)[\s_]+card)\s*\]',
    caseSensitive: false,
  );
  static final _possibleBracketPrefix = RegExp(r'^\[\s*[a-z_\s]*$', caseSensitive: false);

  final _dsml = StringBuffer();
  String _pending = '';
  bool inDsml = false;

  String get dsmlText => _dsml.toString();
  bool get hasDsml => inDsml || _dsml.isNotEmpty;

  String push(String chunk) {
    if (inDsml) {
      _dsml.write(chunk);
      return _drainAfterEnd();
    }
    var combined = '$_pending$chunk';
    _pending = '';
    final match = _startTag.firstMatch(combined);
    if (match != null) {
      inDsml = true;
      _dsml.write(combined.substring(match.start));
      final before = combined
          .substring(0, match.start)
          .replaceAll(_cardPlaceholder, '');
      final after = _drainAfterEnd();
      return '$before$after';
    }
    combined = combined.replaceAll(_cardPlaceholder, '');
    final lastLt = combined.lastIndexOf('<');
    if (lastLt >= 0 && combined.length - lastLt <= 20) {
      final tail = combined.substring(lastLt);
      if (_possiblePrefix.hasMatch(tail)) {
        _pending = tail;
        return combined.substring(0, lastLt);
      }
    }
    final lastBracket = combined.lastIndexOf('[');
    if (lastBracket >= 0 && combined.length - lastBracket <= 28) {
      final tail = combined.substring(lastBracket);
      if (!tail.contains(']') && _possibleBracketPrefix.hasMatch(tail)) {
        _pending = tail;
        return combined.substring(0, lastBracket);
      }
    }
    return combined;
  }

  String _drainAfterEnd() {
    final content = _dsml.toString();
    final end = _endTag.firstMatch(content);
    if (end == null) return '';
    inDsml = false;
    final trailing = content.substring(end.end).replaceAll(_cardPlaceholder, '');
    _dsml
      ..clear()
      ..write(content.substring(0, end.end));
    return trailing.trim().isEmpty ? '' : trailing;
  }

  String flush() {
    final out = _pending.replaceAll(_cardPlaceholder, '');
    _pending = '';
    return out;
  }
}

List<_ToolCall> _parseDsmlCalls(String text, int round) {
  final invokePattern = RegExp(
    r'<\s*[｜|]+\s*DSML\s*[｜|]+\s*invoke\s+name="([^"]+)"[^>]*>(.*?)</\s*[｜|]+\s*DSML\s*[｜|]+\s*invoke\s*>',
    dotAll: true,
  );
  final paramPattern = RegExp(
    r'<\s*[｜|]+\s*DSML\s*[｜|]+\s*parameter\s+name="([^"]+)"([^>]*)>(.*?)</\s*[｜|]+\s*DSML\s*[｜|]+\s*parameter\s*>',
    dotAll: true,
  );

  final results = <_ToolCall>[];
  for (final (index, match) in invokePattern.allMatches(text).indexed) {
    final name = match.group(1)?.trim() ?? '';
    final body = match.group(2) ?? '';
    if (name.isEmpty) continue;
    final args = <String, Object?>{};
    for (final param in paramPattern.allMatches(body)) {
      final key = param.group(1)?.trim() ?? '';
      final attrs = param.group(2) ?? '';
      final raw = param.group(3) ?? '';
      if (key.isEmpty) continue;
      final trimmed = raw.trim();
      if (attrs.contains('string="false"') ||
          (!attrs.contains('string="true"') &&
              (trimmed.startsWith('{') ||
                  trimmed.startsWith('[') ||
                  trimmed == 'true' ||
                  trimmed == 'false' ||
                  num.tryParse(trimmed) != null))) {
        try {
          args[key] = jsonDecode(trimmed);
          continue;
        } catch (_) {}
      }
      args[key] = raw;
    }
    final call = _ToolCall()
      ..id = 'dsml_${round}_$index'
      ..name = name;
    call.arguments.write(jsonEncode(args));
    results.add(call);
  }
  return results;
}
