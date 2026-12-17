import 'dart:convert';

import 'package:auracard/card_data.dart';
import 'package:auracard/chat_session.dart';
import 'package:auracard/model_client.dart';
import 'package:auracard/model_config.dart';
import 'package:auracard/weather_client.dart';
import 'package:auracard/web_search_client.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';

const _profile = ModelProfile(
  id: 'test',
  name: 'Test',
  base: 'https://example.test/v1',
  model: 'fixture',
);
const _prompt = ChatMessage('帮我规划行程', fromUser: true);

http.Response _sse(List<Map<String, Object?>> deltas) => http.Response(
  '${deltas.map((delta) => 'data: ${jsonEncode({
    'choices': [delta],
  })}\n\n').join()}data: [DONE]\n\n',
  200,
  headers: {'content-type': 'text/event-stream; charset=utf-8'},
);

void main() {
  test(
    'joins parallel tool arguments and emits text on both sides of cards',
    () async {
      var requests = 0;
      final client = MockClient((request) async {
        expect(request.url.path, '/v1/chat/completions');
        expect(request.headers['authorization'], 'Bearer test-only');
        final body = jsonDecode(request.body) as Map;
        if (++requests == 1) {
          expect(body['tools'], hasLength(CardRegistry.tools.length));
          expect(body['tools'], hasLength(14));
          return _sse([
            {
              'delta': {'content': '先看看这两张卡。'},
            },
            {
              'delta': {
                'tool_calls': [
                  {
                    'index': 0,
                    'id': 'list',
                    'function': {
                      'name': 'checklist_card',
                      'arguments': '{"title":"出行","items":[',
                    },
                  },
                  {
                    'index': 1,
                    'id': 'choices',
                    'function': {
                      'name': 'action_card',
                      'arguments': '{"title":"下一步","options":',
                    },
                  },
                ],
              },
            },
            {
              'delta': {
                'tool_calls': [
                  {
                    'index': 1,
                    'function': {'arguments': '["继续"]}'},
                  },
                  {
                    'index': 0,
                    'function': {'arguments': '"带水"]}'},
                  },
                ],
              },
              'finish_reason': 'tool_calls',
            },
          ]);
        }
        expect(body['tools'], hasLength(CardRegistry.tools.length));
        final messages = body['messages'] as List;
        expect(
          messages
              .where((row) => row['role'] == 'tool')
              .map((row) => row['tool_call_id']),
          ['list', 'choices'],
        );
        expect(
          messages
              .where((row) => row['role'] == 'tool')
              .map((row) => jsonDecode(row['content'] as String)),
          everyElement(containsPair('shown', true)),
        );
        return _sse([
          {
            'delta': {'content': '准备好了。'},
            'finish_reason': 'stop',
          },
        ]);
      });
      final events = await ModelClient(client)
          .chat(_profile, 'test-only', [_prompt])
          .toList();
      expect(events.map((event) => event.runtimeType), [
        ModelText,
        ModelCardPending,
        ModelCard,
        ModelCard,
        ModelText,
      ]);
      expect(events.whereType<ModelCard>().map((event) => event.card.type), [
        CardType.checklist,
        CardType.action,
      ]);
      expect(events.whereType<ModelText>().last.text, '\n\n准备好了。');
    },
  );

  test(
    'retries without tools when a compatible service rejects them',
    () async {
      var requests = 0;
      final client = MockClient((request) async {
        if (++requests == 1) {
          return http.Response(
            '{"error":{"message":"tools not supported"}}',
            400,
          );
        }
        expect((jsonDecode(request.body) as Map).containsKey('tools'), isFalse);
        return _sse([
          {
            'delta': {'content': '普通回复'},
            'finish_reason': 'stop',
          },
        ]);
      });
      expect(
        (await ModelClient(client).chat(_profile, '', [
          _prompt,
        ]).toList()).whereType<ModelText>().single.text,
        '普通回复',
      );
    },
  );

  test(
    'invalid function arguments are sent back as a failed tool result',
    () async {
      var requests = 0;
      final client = MockClient((request) async {
        if (++requests == 1) {
          return _sse([
            {
              'delta': {
                'tool_calls': [
                  {
                    'index': 0,
                    'id': 'bad',
                    'function': {
                      'name': 'checklist_card',
                      'arguments': '{"items":[]}',
                    },
                  },
                ],
              },
              'finish_reason': 'tool_calls',
            },
          ]);
        }
        final messages = (jsonDecode(request.body) as Map)['messages'] as List;
        expect(jsonDecode(messages.last['content'] as String)['shown'], false);
        return _sse([
          {
            'delta': {'content': '卡片暂不可用。'},
            'finish_reason': 'stop',
          },
        ]);
      });
      final events = await ModelClient(client)
          .chat(_profile, '', [_prompt])
          .toList();
      expect(events.whereType<ModelCard>(), isEmpty);
      expect(events.whereType<ModelText>().single.text, '卡片暂不可用。');
    },
  );

  test('weather uses geocoding and preserves current and daily data', () async {
    final client = MockClient((request) async {
      expect(request.headers.containsKey('authorization'), isFalse);
      if (request.url.host.startsWith('geocoding')) {
        expect(request.url.queryParameters['name'], '北京');
        return http.Response(
          jsonEncode({
            'results': [
              {'name': '北京', 'latitude': 39.9, 'longitude': 116.4},
            ],
          }),
          200,
          headers: {'content-type': 'application/json; charset=utf-8'},
        );
      }
      expect(request.url.queryParameters['latitude'], '39.9');
      return http.Response(
        jsonEncode({
          'current': {
            'temperature_2m': 19.1,
            'weather_code': 2,
            'time': '2026-12-16T10:00',
          },
          'daily': {
            'time': ['2026-12-16'],
            'temperature_2m_max': [22],
            'temperature_2m_min': [12],
          },
        }),
        200,
      );
    });
    final card = await WeatherClient(client).forecast('北京');
    expect(card.payload['temperature'], 19.1);
    final restored = ChatCard.fromJson(jsonDecode(jsonEncode(card.toJson())));
    expect(restored.payload, card.payload);

    final multiClient = MockClient((request) async {
      if (request.url.host.startsWith('geocoding')) {
        return http.Response(
          jsonEncode({
            'results': [
              {'name': '南通', 'latitude': 32.0, 'longitude': 120.9},
            ],
          }),
          200,
          headers: {'content-type': 'application/json; charset=utf-8'},
        );
      }
      expect(request.url.queryParameters['forecast_days'], '15');
      return http.Response(
        jsonEncode({
          'current': {
            'temperature_2m': 11,
            'weather_code': 1,
            'time': '2026-12-17T09:00',
          },
          'daily': {
            'time': [for (var i = 1; i <= 15; i++) '2026-12-${i.toString().padLeft(2, '0')}'],
            'weather_code': [for (var i = 0; i < 15; i++) i % 2 == 0 ? 0 : 61],
            'temperature_2m_max': [for (var i = 0; i < 15; i++) 12],
            'temperature_2m_min': [for (var i = 0; i < 15; i++) 4],
          },
        }),
        200,
      );
    });
    final fifteen = await WeatherClient(multiClient).forecast('南通', days: 15);
    expect((fifteen.payload['days'] as List), hasLength(15));
    expect(((fifteen.payload['days'] as List).first as Map)['code'], 0);
  });

  test('validates and round-trips all six new interactive card schemas', () {
    final samples = <ChatCard>[
      CardRegistry.validate(CardType.timeline, {
        'title': '周六安排',
        'steps': [
          {'time': '09:00', 'title': '出发', 'tag': '出行', 'detail': '提前出门'},
          {'time': '12:00', 'title': '午餐'},
        ],
        'done': [0],
      }),
      CardRegistry.validate(CardType.chart, {
        'title': '开销占比',
        'kind': 'donut',
        'unit': '元',
        'summary': '住宿最高',
        'series': [
          {'label': '住宿', 'value': 500},
          {'label': '餐饮', 'value': 300},
        ],
        'selectedIndex': 1,
      }),
      CardRegistry.validate(CardType.timer, {
        'title': '番茄专注',
        'minutes': 25,
        'note': '保持专注',
        'remainingSeconds': 1200,
        'completedCount': 1,
      }),
      CardRegistry.validate(CardType.flashcard, {
        'title': '英语短语',
        'cards': [
          {'front': 'hit the road', 'back': '出发上路', 'hint': '口语'},
          {'front': 'call it a day', 'back': '到此为止'},
        ],
        'index': 1,
        'mastered': [0],
      }),
      CardRegistry.validate(CardType.calculator, {
        'title': '预算试算',
        'resultLabel': '总计',
        'unit': '元',
        'formula': 'multiply',
        'params': [
          {'name': '人数', 'unit': '人', 'min': 1, 'max': 5, 'step': 1, 'value': 2},
        ],
      }),
      CardRegistry.validate(CardType.preference, {
        'title': '游玩偏好',
        'tags': ['山水', '美食', '慢节奏'],
        'selectedTags': ['美食'],
        'level': 4,
        'submitted': true,
      }),
      CardRegistry.validate(CardType.draft, {
        'title': '请假邮件',
        'category': '邮件',
        'tone': '正式',
        'content': '您好，本周五因个人事务申请调休一天，工作已提前交接。',
      }),
      CardRegistry.validate(CardType.summary, {
        'title': '架构评审',
        'headline': '采用客户端直连 + 本地 SQLite 存储。',
        'highlights': [
          {'label': '存储', 'value': 'SQLite 持久化'},
        ],
        'tags': ['Flutter'],
      }),
      CardRegistry.validate(CardType.code, {
        'title': '查看最近提交',
        'language': 'bash',
        'code': 'git log --oneline -n 5',
        'note': '简洁查看提交历史',
      }),
      CardRegistry.validate(CardType.search, {
        'query': 'Flutter',
        'results': [
          {
            'title': 'Flutter',
            'snippet': 'Google UI toolkit',
            'source': 'Wikipedia',
            'url': 'https://en.wikipedia.org/wiki/Flutter',
          },
        ],
      }),
      CardRegistry.validate(CardType.table, {
        'title': '天气明细',
        'headers': ['日期', '天气', '气温'],
        'rows': [
          ['12/17', '多云', '1~7°C'],
          ['12/18', '小雨', '3~8°C'],
        ],
        'note': '来源：公开预报',
      }),
    ];

    for (final card in samples) {
      final restored = ChatCard.fromJson(jsonDecode(jsonEncode(card.toJson())));
      expect(restored.type, card.type);
      expect(restored.payload, card.payload);
    }
  });

  test('lists models, encodes vision images, and executes web_search tool', () async {
    const sampleBase64 =
        'iVBORw0KGgoAAAANSUhEUgAAAAEAAAABCAYAAAAfFcSJAAAADUlEQVR42mP8z8BQDwAEhQGAhKmMIQAAAABJRU5ErkJggg==';
    var step = 0;
    final client = MockClient((request) async {
      if (request.method == 'GET' && request.url.path == '/v1/models') {
        return http.Response(
          jsonEncode({
            'data': [
              {'id': 'gpt-4.1-mini'},
              {'id': 'deepseek-chat'},
            ],
          }),
          200,
          headers: {'content-type': 'application/json; charset=utf-8'},
        );
      }
      if (request.url.host.endsWith('wikipedia.org')) {
        return http.Response(
          jsonEncode({
            'query': {
              'search': [
                {'title': 'Flutter', 'snippet': '<b>Flutter</b> SDK'},
              ],
            },
          }),
          200,
          headers: {'content-type': 'application/json; charset=utf-8'},
        );
      }
      if (request.url.host == 'api.duckduckgo.com') {
        return http.Response(jsonEncode({}), 200);
      }
      if (request.url.host == 'api.github.com') {
        return http.Response(
          jsonEncode({
            'items': [
              {
                'full_name': 'flutter/flutter',
                'description': 'Flutter framework',
                'stargazers_count': 170000,
                'html_url': 'https://github.com/flutter/flutter',
              },
            ],
          }),
          200,
          headers: {'content-type': 'application/json; charset=utf-8'},
        );
      }
      final body = jsonDecode(request.body) as Map;
      if (++step == 1) {
        final tools = body['tools'] as List;
        expect(
          tools.any((tool) => tool['function']['name'] == 'web_search'),
          isTrue,
        );
        final userContent = (body['messages'] as List)[1]['content'] as List;
        expect(userContent[1]['type'], 'image_url');
        expect(
          userContent[1]['image_url']['url'],
          'data:image/png;base64,$sampleBase64',
        );
        return _sse([
          {
            'delta': {
              'tool_calls': [
                {
                  'index': 0,
                  'id': 'ws1',
                  'function': {
                    'name': 'web_search',
                    'arguments': '{"query":"Flutter"}',
                  },
                },
              ],
            },
            'finish_reason': 'tool_calls',
          },
        ]);
      }
      return _sse([
        {
          'delta': {'content': '结合图片与检索结果，这是最新资料。'},
          'finish_reason': 'stop',
        },
      ]);
    });

    final models = await ModelClient(client).listModels(_profile, 'k');
    expect(models, ['deepseek-chat', 'gpt-4.1-mini']);

    final events = await ModelClient(client).chat(
      _profile,
      'k',
      const [
        ChatMessage(
          '这是什么框架',
          fromUser: true,
          images: [ChatImage(mimeType: 'image/png', dataBase64: sampleBase64)],
        ),
      ],
      webSearch: true,
    ).toList();

    final searchCard = events.whereType<ModelCard>().single.card;
    expect(searchCard.type, CardType.search);
    expect((searchCard.payload['results'] as List).first['title'], 'Flutter');
    expect(events.whereType<ModelText>().single.text, '结合图片与检索结果，这是最新资料。');

    final direct = await WebSearchClient(client).search('Flutter');
    expect(direct.type, CardType.search);
  });

  test(
    'supports multi-turn web_search -> web_fetch -> summary_card loop and SSRF guard',
    () async {
      var step = 0;
      final client = MockClient((request) async {
        if (request.url.host == 'www.bing.com') {
          return http.Response(
            '<ol id="b_results"><li class="b_algo"><h2><a href="https://docs.example.test/release">Flutter 3.50 Release</a></h2><p>Highlights and notes.</p></li></ol>',
            200,
            headers: {'content-type': 'text/html; charset=utf-8'},
          );
        }
        if (request.url.host == 'html.duckduckgo.com') {
          return http.Response(
            '<a class="result__a" href="//duckduckgo.com/l/?uddg=https%3A%2F%2Fblog.example.test%2Fpost">Blog Post</a><a class="result__snippet">Deep dive</a>',
            200,
            headers: {'content-type': 'text/html; charset=utf-8'},
          );
        }
        if (request.url.host == 'docs.example.test') {
          return http.Response(
            '<html><head><title>Flutter 3.50 Notes</title><style>body{}</style></head><body><nav>Menu</nav><main><h1>Release 3.50</h1><p>Impeller enabled and faster builds.</p></main></body></html>',
            200,
            headers: {'content-type': 'text/html; charset=utf-8'},
          );
        }
        if (request.url.host.endsWith('wikipedia.org') ||
            request.url.host == 'api.duckduckgo.com' ||
            request.url.host == 'api.github.com') {
          return http.Response('{}', 200);
        }

        final body = jsonDecode(request.body) as Map;
        step++;
        if (step == 1) {
          final tools = body['tools'] as List;
          expect(
            tools.any((t) => t['function']['name'] == 'web_fetch'),
            isTrue,
          );
          return _sse([
            {
              'delta': {
                'tool_calls': [
                  {
                    'index': 0,
                    'id': 's1',
                    'function': {
                      'name': 'web_search',
                      'arguments': '{"query":"Flutter 3.50"}',
                    },
                  },
                ],
              },
              'finish_reason': 'tool_calls',
            },
          ]);
        }
        if (step == 2) {
          return _sse([
            {
              'delta': {
                'tool_calls': [
                  {
                    'index': 0,
                    'id': 'f1',
                    'function': {
                      'name': 'web_fetch',
                      'arguments': '{"url":"https://docs.example.test/release"}',
                    },
                  },
                ],
              },
              'finish_reason': 'tool_calls',
            },
          ]);
        }
        if (step == 3) {
          final messages = body['messages'] as List;
          final fetched = jsonDecode(messages.last['content'] as String) as Map;
          expect(fetched['ok'], isTrue);
          expect(fetched['title'], 'Flutter 3.50 Notes');
          expect(fetched['content'], contains('Impeller enabled'));
          expect(fetched['content'], isNot(contains('Menu')));
          return _sse([
            {
              'delta': {
                'tool_calls': [
                  {
                    'index': 0,
                    'id': 'c1',
                    'function': {
                      'name': 'summary_card',
                      'arguments': jsonEncode({
                        'title': 'Flutter 3.50 更新',
                        'headline': 'Impeller 与构建速度升级',
                        'highlights': [
                          {'label': '渲染', 'value': 'Impeller enabled'},
                        ],
                      }),
                    },
                  },
                ],
              },
              'finish_reason': 'tool_calls',
            },
          ]);
        }
        return _sse([
          {
            'delta': {'content': '已读取官网全文并整理摘要。'},
            'finish_reason': 'stop',
          },
        ]);
      });

      final events = await ModelClient(client).chat(
        _profile,
        'k',
        const [ChatMessage('Flutter 3.50 有什么更新？', fromUser: true)],
        webSearch: true,
      ).toList();

      expect(step, 4);
      final cards = events.whereType<ModelCard>().map((e) => e.card).toList();
      expect(cards.map((c) => c.type), [CardType.search, CardType.summary]);
      expect(
        (cards.first.payload['results'] as List).first['source'],
        'Bing',
      );
      expect(
        (cards.first.payload['results'] as List)[1]['url'],
        'https://blog.example.test/post',
      );
      expect(events.whereType<ModelText>().single.text, '已读取官网全文并整理摘要。');

      expect(
        () => WebSearchClient(client).fetchPage('http://127.0.0.1:8080/secret'),
        throwsFormatException,
      );
    },
  );

  test(
    'suppresses DeepSeek DSML markup, executes parsed tool calls, and parses 360 search',
    () async {
      var step = 0;
      final client = MockClient((request) async {
        if (request.url.host == 'www.so.com') {
          return http.Response(
            '<ul><li class="res-list"><h3 class="res-title"><a href="https://www.so.com/link?m=1" data-mdurl="https://news.example.test/pork">东北猪肉市场动态</a></h3><span class="res-list-summary">农业部门发布最新抽检结果&ensp;&#0183;&ensp;市场供应平稳。</span></li></ul>',
            200,
            headers: {'content-type': 'text/html; charset=utf-8'},
          );
        }
        if (request.url.host == 'www.bing.com' ||
            request.url.host == 'html.duckduckgo.com' ||
            request.url.host.endsWith('wikipedia.org') ||
            request.url.host == 'api.duckduckgo.com' ||
            request.url.host == 'api.github.com') {
          return http.Response('{}', 200);
        }

        step++;
        if (step == 1) {
          final systemPrompt =
              ((jsonDecode(request.body) as Map)['messages'] as List).first['content']
                  as String;
          expect(systemPrompt, contains('2026-12-17 09:25 (Thu)'));
          return _sse([
            {
              'delta': {'content': '我来查一下相关报道。'},
            },
            {
              'delta': {'content': '<\uFF5C\uFF5CDS'},
            },
            {
              'delta': {
                'content':
                    'ML\uFF5C\uFF5Ccalls><\uFF5C\uFF5CDSML\uFF5C\uFF5Cinvoke name="web_search"><\uFF5C\uFF5CDSML\uFF5C\uFF5Cparameter name="query" string="true">东北猪肉</\uFF5C\uFF5CDSML\uFF5C\uFF5Cparameter></\uFF5C\uFF5CDSML\uFF5C\uFF5Cinvoke></\uFF5C\uFF5CDSML\uFF5C\uFF5Ccalls>',
              },
              'finish_reason': 'stop',
            },
          ]);
        }
        return _sse([
          {
            'delta': {'content': '根据检索结果，市场供应平稳。'},
            'finish_reason': 'stop',
          },
        ]);
      });

      final events = await ModelClient(client).chat(
        _profile,
        'k',
        const [ChatMessage('东北猪肉什么情况', fromUser: true)],
        webSearch: true,
        now: DateTime(2026, 12, 17, 9, 25),
      ).toList();

      final texts = events.whereType<ModelText>().map((e) => e.text).join();
      expect(texts, isNot(contains('DSML')));
      expect(texts, contains('我来查一下相关报道。'));
      expect(texts, contains('根据检索结果，市场供应平稳。'));

      final card = events.whereType<ModelCard>().single.card;
      expect(card.type, CardType.search);
      final item = (card.payload['results'] as List).first as Map;
      expect(item['source'], '360搜索');
      expect(item['url'], 'https://news.example.test/pork');
      expect(item['snippet'], contains('·'));

      expect(
        () => WebSearchClient(client)
            .fetchPage('https://www.bing.com/search?q=test'),
        throwsFormatException,
      );
    },
  );

  test(
    'streams reasoning deltas, trims stale image turns, and encodes file attachments',
    () async {
      const tinyPngBase64 =
          'iVBORw0KGgoAAAANSUhEUgAAAAEAAAABCAYAAAAfFcSJAAAADUlEQVR42mP8z8BQDwAEhQGAhKmMIQAAAABJRU5ErkJggg==';
      late Map capturedBody;
      final client = MockClient((request) async {
        capturedBody = jsonDecode(request.body) as Map;
        return _sse([
          {
            'delta': {'reasoning_content': '先分析文件结构'},
          },
          {
            'delta': {'reasoning': '再组织简洁答案'},
          },
          {
            'delta': {'content': '已完成代码梳理。'},
            'finish_reason': 'stop',
          },
        ]);
      });

      final history = <ChatMessage>[
        for (var i = 0; i < 30; i++)
          ChatMessage(
            'turn $i',
            fromUser: i.isEven,
            images: i.isEven && i < 10
                ? const [
                    ChatImage(mimeType: 'image/png', dataBase64: tinyPngBase64),
                  ]
                : const [],
          ),
        const ChatMessage(
          '最新图片与代码问题',
          fromUser: true,
          images: [ChatImage(mimeType: 'image/png', dataBase64: tinyPngBase64)],
          files: [
            ChatAttachment(
              name: 'app.dart',
              textContent: 'int add(int a, int b) => a + b;',
              sizeBytes: 32,
            ),
          ],
        ),
      ];

      final events = await ModelClient(client).chat(
        _profile,
        'k',
        history,
      ).toList();

      expect(
        events.whereType<ModelReasoning>().map((e) => e.text).join(),
        '先分析文件结构再组织简洁答案',
      );
      expect(events.whereType<ModelText>().single.text, '已完成代码梳理。');

      final sentMessages = capturedBody['messages'] as List;
      // 1 system prompt + bounded history (<= 24 messages)
      expect(sentMessages.length, lessThanOrEqualTo(25));
      final lastContent = sentMessages.last['content'] as List;
      expect(
        lastContent.first['text'],
        allOf(contains('[附件文件: app.dart (32 B)]'), contains('int add')),
      );
      final sentImagePayloads = sentMessages
          .skip(1)
          .where((m) => m['content'] is List)
          .length;
      expect(sentImagePayloads, 2);
    },
  );

  test(
    'strips leaked [next card] placeholders across chunks while keeping normal brackets',
    () async {
      final client = MockClient((request) async {
        final messages = (jsonDecode(request.body) as Map)['messages'] as List;
        expect(jsonEncode(messages), isNot(contains('[Shown cards]')));
        return _sse([
          {
            'delta': {'content': '参考 [1] 和 [官网](https://example.test)。\n[next'},
          },
          {
            'delta': {'content': ' card]'},
            'finish_reason': 'stop',
          },
        ]);
      });

      final events = await ModelClient(client).chat(
        _profile,
        'k',
        [
          ChatMessage(
            '之前卡片',
            cards: [
              ChatCard(CardType.action, const {
                'title': '下一步',
                'options': ['继续写', '换个方向'],
              }),
            ],
          ),
          const ChatMessage('继续', fromUser: true),
        ],
      ).toList();

      final output = events.whereType<ModelText>().map((e) => e.text).join();
      expect(output.trim(), '参考 [1] 和 [官网](https://example.test)。');
    },
  );
}
