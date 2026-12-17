typedef Json = Map<String, Object?>;

enum CardType {
  checklist,
  weather,
  comparison,
  action,
  timeline,
  chart,
  timer,
  flashcard,
  calculator,
  preference,
  draft,
  summary,
  code,
  search,
  table,
}

class ChatCard {
  const ChatCard(this.type, this.payload);

  factory ChatCard.checklist(ChecklistData data) =>
      ChatCard(CardType.checklist, data.toJson());

  factory ChatCard.fromJson(Object? json) {
    if (json case {'card_type': final String type, 'payload': final Map data}) {
      final kind = CardType.values.byName(type);
      return CardRegistry.validate(kind, Map<String, Object?>.from(data));
    }
    throw const FormatException('无效的卡片');
  }

  final CardType type;
  final Json payload;

  Map<String, Object?> toJson() => {'card_type': type.name, 'payload': payload};
}

class CardRegistry {
  static const _string = {'type': 'string'};
  static const _number = {'type': 'number'};
  static const _strings = {
    'type': 'array',
    'items': _string,
    'minItems': 1,
    'maxItems': 8,
  };
  static const _comparisonItems = {
    'type': 'array',
    'minItems': 2,
    'maxItems': 4,
    'items': {
      'type': 'object',
      'additionalProperties': false,
      'properties': {'name': _string, 'pros': _strings, 'cons': _strings},
      'required': ['name', 'pros', 'cons'],
    },
  };
  static const _timelineItems = {
    'type': 'array',
    'minItems': 2,
    'maxItems': 8,
    'items': {
      'type': 'object',
      'additionalProperties': false,
      'properties': {
        'time': _string,
        'title': _string,
        'detail': _string,
        'tag': _string,
      },
      'required': ['time', 'title'],
    },
  };
  static const _chartSeries = {
    'type': 'array',
    'minItems': 2,
    'maxItems': 8,
    'items': {
      'type': 'object',
      'additionalProperties': false,
      'properties': {'label': _string, 'value': _number},
      'required': ['label', 'value'],
    },
  };
  static const _flashcardItems = {
    'type': 'array',
    'minItems': 2,
    'maxItems': 8,
    'items': {
      'type': 'object',
      'additionalProperties': false,
      'properties': {'front': _string, 'back': _string, 'hint': _string},
      'required': ['front', 'back'],
    },
  };
  static const _summaryHighlights = {
    'type': 'array',
    'minItems': 1,
    'maxItems': 6,
    'items': {
      'type': 'object',
      'additionalProperties': false,
      'properties': {'label': _string, 'value': _string},
      'required': ['label', 'value'],
    },
  };
  static const _tableRow = {
    'type': 'array',
    'items': _string,
    'minItems': 1,
    'maxItems': 6,
  };
  static const _tableRows = {
    'type': 'array',
    'items': _tableRow,
    'minItems': 1,
    'maxItems': 20,
  };
  static const _calculatorParams = {
    'type': 'array',
    'minItems': 1,
    'maxItems': 4,
    'items': {
      'type': 'object',
      'additionalProperties': false,
      'properties': {
        'name': _string,
        'unit': _string,
        'min': _number,
        'max': _number,
        'step': _number,
        'value': _number,
        'weight': _number,
      },
      'required': ['name', 'min', 'max', 'value'],
    },
  };

  static final tools = [
    _tool(CardType.checklist, 'Show an interactive to-do checklist', {
      'title': _string,
      'items': _strings,
    }),
    _tool(
      CardType.weather,
      'Fetch current conditions and a 3 to 16 day weather forecast for a named city',
      {
        'city': _string,
        'days': {'type': 'integer', 'minimum': 3, 'maximum': 16},
      },
      required: ['city'],
    ),
    _tool(
      CardType.comparison,
      'Compare two to four options with pros and cons',
      {
        'title': _string,
        'options': _comparisonItems,
        'recommendation': _string,
      },
    ),
    _tool(
      CardType.action,
      'Offer follow-up choices the user may send by tapping',
      {'title': _string, 'options': _strings},
    ),
    _tool(
      CardType.timeline,
      'Show an interactive schedule, itinerary, or step-by-step timeline',
      {'title': _string, 'steps': _timelineItems},
    ),
    _tool(
      CardType.chart,
      'Render an interactive bar, line, or donut chart for budgets, trends, or breakdowns',
      {
        'title': _string,
        'kind': {
          'type': 'string',
          'enum': ['bar', 'line', 'donut'],
        },
        'unit': _string,
        'summary': _string,
        'series': _chartSeries,
      },
      required: ['title', 'kind', 'series'],
    ),
    _tool(
      CardType.timer,
      'Start an interactive countdown timer for focus sessions, workouts, cooking, or breaks',
      {'title': _string, 'minutes': _number, 'note': _string},
      required: ['title', 'minutes'],
    ),
    _tool(
      CardType.flashcard,
      'Show interactive 3D-flip flashcards for language learning, quizzes, or key concepts',
      {'title': _string, 'cards': _flashcardItems},
    ),
    _tool(
      CardType.calculator,
      'Provide an interactive slider calculator for budgets, splits, pace, or estimates',
      {
        'title': _string,
        'resultLabel': _string,
        'unit': _string,
        'formula': {
          'type': 'string',
          'enum': ['multiply', 'sum', 'divide_first'],
        },
        'params': _calculatorParams,
      },
      required: ['title', 'resultLabel', 'formula', 'params'],
    ),
    _tool(
      CardType.preference,
      'Collect user preferences with multi-select tags and a 1-5 intensity scale',
      {
        'title': _string,
        'tags': {
          'type': 'array',
          'items': _string,
          'minItems': 2,
          'maxItems': 10,
        },
        'scaleLabel': _string,
        'scaleLow': _string,
        'scaleHigh': _string,
      },
      required: ['title', 'tags'],
    ),
    _tool(
      CardType.draft,
      'Present an editable/copyable copywriting, email, PR description, or message draft with tone-rewrite actions',
      {
        'title': _string,
        'category': _string,
        'tone': _string,
        'content': _string,
      },
      required: ['title', 'content'],
    ),
    _tool(
      CardType.summary,
      'Present a structured summary with a core takeaway, key-value specs/highlights, and topic tags',
      {
        'title': _string,
        'headline': _string,
        'highlights': _summaryHighlights,
        'tags': _strings,
      },
      required: ['title', 'headline', 'highlights'],
    ),
    _tool(
      CardType.code,
      'Show a copyable monospace code snippet, shell/git command, SQL query, or config block with dev actions',
      {
        'title': _string,
        'language': _string,
        'code': _string,
        'note': _string,
      },
      required: ['title', 'language', 'code'],
    ),
    _tool(
      CardType.table,
      'Render a structured multi-column table card instead of a plain Markdown table',
      {
        'title': _string,
        'headers': {
          'type': 'array',
          'items': _string,
          'minItems': 2,
          'maxItems': 6,
        },
        'rows': _tableRows,
        'note': _string,
      },
      required: ['title', 'headers', 'rows'],
    ),
  ];

  static final webSearchTool = {
    'type': 'function',
    'function': {
      'name': 'web_search',
      'description':
          'Search the web for up-to-date news, facts, docs, releases, or repositories',
      'parameters': {
        'type': 'object',
        'properties': {'query': _string},
        'required': ['query'],
        'additionalProperties': false,
      },
    },
  };

  static final webFetchTool = {
    'type': 'function',
    'function': {
      'name': 'web_fetch',
      'description':
          'Fetch and extract readable main text from a specific article, documentation, or webpage URL. Do NOT pass search engine URLs like bing.com/search or google.com/search; use web_search for keyword queries instead.',
      'parameters': {
        'type': 'object',
        'properties': {'url': _string},
        'required': ['url'],
        'additionalProperties': false,
      },
    },
  };

  static Json _tool(
    CardType type,
    String description,
    Json properties, {
    List<String>? required,
  }) => {
    'type': 'function',
    'function': {
      'name': '${type.name}_card',
      'description': description,
      'parameters': {
        'type': 'object',
        'properties': properties,
        'required': required ?? properties.keys.toList(),
        'additionalProperties': false,
      },
    },
  };

  static CardType toolType(String name) => CardType.values.firstWhere(
    (type) => name == '${type.name}_card',
    orElse: () => throw const FormatException('未知卡片'),
  );

  static ChatCard validate(CardType type, Json payload) {
    switch (type) {
      case CardType.checklist:
        if (payload['completed'] != null) {
          return ChatCard.checklist(ChecklistData.fromJson(payload));
        }
        return ChatCard.checklist(
          ChecklistData(_text(payload['title']), _list(payload['items'])),
        );
      case CardType.action:
        final options = _list(payload['options'], max: 5);
        return ChatCard(type, {
          'title': _text(payload['title']),
          'options': options,
          if (options.contains(payload['selected']))
            'selected': payload['selected'],
        });
      case CardType.comparison:
        final rows = payload['options'];
        if (rows is! List || rows.length < 2 || rows.length > 4) {
          throw const FormatException('需要 2–4 个对比选项');
        }
        final options = [
          for (final row in rows)
            if (row is Map)
              {
                'name': _text(row['name']),
                'pros': _list(row['pros'], max: 5),
                'cons': _list(row['cons'], max: 5),
              }
            else
              throw const FormatException('无效的对比选项'),
        ];
        final recommended = _text(payload['recommendation']);
        final selected = payload['selected'];
        return ChatCard(type, {
          'title': _text(payload['title']),
          'options': options,
          'recommendation': options.any((row) => row['name'] == recommended)
              ? recommended
              : '',
          if (selected is String &&
              options.any((row) => row['name'] == selected))
            'selected': selected,
        });
      case CardType.weather:
        final current = payload['temperature'];
        final days = payload['days'];
        if (current is! num ||
            !current.isFinite ||
            days is! List ||
            days.isEmpty ||
            days.length > 16) {
          throw const FormatException('无效的天气数据');
        }
        return ChatCard(type, {
          'city': _text(payload['city']),
          'temperature': current,
          'code': payload['code'] is int ? payload['code'] : 0,
          'time': _text(payload['time']),
          'demo': payload['demo'] == true,
          'days': [
            for (final day in days)
              if (day
                  case {
                    'date': final String date,
                    'high': final num high,
                    'low': final num low,
                  }
                  when high.isFinite && low.isFinite)
                {'date': _text(date), 'high': high, 'low': low, 'code': ?(day['code'] is int ? day['code'] as int : null)}
              else
                throw const FormatException('无效的预报日期'),
          ],
        });
      case CardType.timeline:
        final rawSteps = payload['steps'];
        if (rawSteps is! List || rawSteps.length < 2 || rawSteps.length > 8) {
          throw const FormatException('需要 2–8 个时间节点');
        }
        final steps = [
          for (final row in rawSteps)
            if (row is Map)
              {
                'time': _text(row['time']),
                'title': _text(row['title']),
                'detail': ?_optionalText(row['detail']),
                'tag': ?_optionalText(row['tag']),
              }
            else
              throw const FormatException('无效的时间节点'),
        ];
        final done = _indices(payload['done'], steps.length);
        return ChatCard(type, {
          'title': _text(payload['title']),
          'steps': steps,
          if (done.isNotEmpty) 'done': done,
        });
      case CardType.chart:
        final rawSeries = payload['series'];
        if (rawSeries is! List || rawSeries.length < 2 || rawSeries.length > 8) {
          throw const FormatException('需要 2–8 个数据项');
        }
        final series = [
          for (final row in rawSeries)
            if (row is Map && row['value'] is num && (row['value'] as num).isFinite)
              {'label': _text(row['label']), 'value': row['value'] as num}
            else
              throw const FormatException('无效的数据项'),
        ];
        final kind = switch (payload['kind']) {
          'line' => 'line',
          'donut' => 'donut',
          _ => 'bar',
        };
        final selectedIndex = payload['selectedIndex'];
        return ChatCard(type, {
          'title': _text(payload['title']),
          'kind': kind,
          'unit': _optionalText(payload['unit']) ?? '',
          'summary': ?_optionalText(payload['summary']),
          'series': series,
          if (selectedIndex is int &&
              selectedIndex >= 0 &&
              selectedIndex < series.length)
            'selectedIndex': selectedIndex,
        });
      case CardType.timer:
        final minutes = payload['minutes'];
        if (minutes is! num || !minutes.isFinite || minutes <= 0 || minutes > 180) {
          throw const FormatException('计时时长需在 0–180 分钟之间');
        }
        final totalSeconds = (minutes * 60).round().clamp(10, 10800);
        final remaining = payload['remainingSeconds'];
        final completedCount = payload['completedCount'];
        final endAtEpochMs = payload['endAtEpochMs'];
        return ChatCard(type, {
          'title': _text(payload['title']),
          'minutes': minutes,
          'note': ?_optionalText(payload['note']),
          'remainingSeconds': remaining is int
              ? remaining.clamp(0, totalSeconds)
              : totalSeconds,
          if (completedCount is int && completedCount > 0)
            'completedCount': completedCount,
          if (endAtEpochMs is int && endAtEpochMs > 0)
            'endAtEpochMs': endAtEpochMs,
        });
      case CardType.flashcard:
        final rawCards = payload['cards'];
        if (rawCards is! List || rawCards.length < 2 || rawCards.length > 8) {
          throw const FormatException('需要 2–8 张知识闪卡');
        }
        final cards = [
          for (final row in rawCards)
            if (row is Map)
              {
                'front': _text(row['front']),
                'back': _text(row['back']),
                'hint': ?_optionalText(row['hint']),
              }
            else
              throw const FormatException('无效的闪卡内容'),
        ];
        final index = payload['index'];
        final mastered = _indices(payload['mastered'], cards.length);
        return ChatCard(type, {
          'title': _text(payload['title']),
          'cards': cards,
          'index': index is int ? index.clamp(0, cards.length - 1) : 0,
          if (mastered.isNotEmpty) 'mastered': mastered,
        });
      case CardType.calculator:
        final rawParams = payload['params'];
        if (rawParams is! List || rawParams.isEmpty || rawParams.length > 4) {
          throw const FormatException('需要 1–4 个试算参数');
        }
        final params = <Json>[];
        for (final row in rawParams) {
          if (row is! Map) throw const FormatException('无效的试算参数');
          final min = row['min'];
          final max = row['max'];
          final value = row['value'];
          final step = row['step'];
          final weight = row['weight'];
          if (min is! num ||
              max is! num ||
              value is! num ||
              !min.isFinite ||
              !max.isFinite ||
              !value.isFinite ||
              min >= max) {
            throw const FormatException('无效的参数范围');
          }
          final safeStep =
              step is num && step.isFinite && step > 0 && step <= (max - min)
              ? step
              : (max - min) / 20;
          final safeWeight = weight is num && weight.isFinite ? weight : 1;
          params.add({
            'name': _text(row['name']),
            'unit': _optionalText(row['unit']) ?? '',
            'min': min,
            'max': max,
            'step': safeStep,
            'value': value.clamp(min, max),
            if (safeWeight != 1) 'weight': safeWeight,
          });
        }
        final formula = switch (payload['formula']) {
          'multiply' => 'multiply',
          'divide_first' => 'divide_first',
          _ => 'sum',
        };
        return ChatCard(type, {
          'title': _text(payload['title']),
          'resultLabel': _text(payload['resultLabel']),
          'unit': _optionalText(payload['unit']) ?? '',
          'formula': formula,
          'params': params,
        });
      case CardType.preference:
        final tags = _list(payload['tags'], min: 2, max: 10);
        final selected = {
          if (payload['selectedTags'] case final List rawSelected)
            for (final tag in rawSelected)
              if (tag is String && tags.contains(tag)) tag,
        }.toList();
        final level = payload['level'];
        return ChatCard(type, {
          'title': _text(payload['title']),
          'tags': tags,
          'scaleLabel': _optionalText(payload['scaleLabel']) ?? '偏好程度',
          'scaleLow': _optionalText(payload['scaleLow']) ?? '偏保守',
          'scaleHigh': _optionalText(payload['scaleHigh']) ?? '偏高配',
          if (selected.isNotEmpty) 'selectedTags': selected,
          'level': level is int ? level.clamp(1, 5) : 3,
          if (payload['submitted'] == true) 'submitted': true,
        });
      case CardType.draft:
        return ChatCard(type, {
          'title': _text(payload['title']),
          'category': ?_optionalText(payload['category']),
          'tone': ?_optionalText(payload['tone']),
          'content': _text(payload['content'], max: 2000),
        });
      case CardType.summary:
        final rawHighlights = payload['highlights'];
        if (rawHighlights is! List ||
            rawHighlights.isEmpty ||
            rawHighlights.length > 6) {
          throw const FormatException('需要 1–6 条核心要点');
        }
        final highlights = [
          for (final row in rawHighlights)
            if (row is Map)
              {
                'label': _text(row['label']),
                'value': _text(row['value'], max: 400),
              }
            else
              throw const FormatException('无效的摘要条目'),
        ];
        final tags = payload['tags'] == null
            ? null
            : _list(payload['tags'], max: 6);
        return ChatCard(type, {
          'title': _text(payload['title']),
          'headline': _text(payload['headline'], max: 400),
          'highlights': highlights,
          'tags': ?tags,
        });
      case CardType.code:
        return ChatCard(type, {
          'title': _text(payload['title']),
          'language': _text(payload['language'], max: 32),
          'code': _text(payload['code'], max: 4000, trim: false),
          'note': ?_optionalText(payload['note'], max: 400),
        });
      case CardType.search:
        final rawItems = payload['results'];
        if (rawItems is! List || rawItems.isEmpty || rawItems.length > 6) {
          throw const FormatException('需要 1–6 条搜索结果');
        }
        final results = [
          for (final row in rawItems)
            if (row is Map)
              {
                'title': _text(row['title']),
                'snippet': _text(row['snippet'], max: 500),
                'source': _text(row['source'], max: 60),
                'url': ?_optionalText(row['url'], max: 400),
              }
            else
              throw const FormatException('无效的搜索条目'),
        ];
        return ChatCard(type, {
          'query': _text(payload['query']),
          'results': results,
        });
      case CardType.table:
        final headers = _list(payload['headers'], min: 2, max: 6);
        final rawRows = payload['rows'];
        if (rawRows is! List || rawRows.isEmpty || rawRows.length > 20) {
          throw const FormatException('需要 1–20 行表格数据');
        }
        final rows = <List<String>>[];
        for (final rawRow in rawRows) {
          if (rawRow is! List) throw const FormatException('无效的表格行');
          final cells = [for (final cell in rawRow) _cellText(cell)];
          while (cells.length < headers.length) {
            cells.add('—');
          }
          rows.add(cells.take(headers.length).toList());
        }
        return ChatCard(type, {
          'title': _text(payload['title']),
          'headers': headers,
          'rows': rows,
          'note': ?_optionalText(payload['note'], max: 400),
        });
    }
  }

  static String _cellText(Object? value) {
    if (value == null) return '—';
    final text = '$value'.trim();
    if (text.isEmpty) return '—';
    return text.length > 160 ? '${text.substring(0, 159)}…' : text;
  }

  static String? _optionalText(Object? value, {int max = 240}) {
    if (value is! String) return null;
    final trimmed = value.trim();
    if (trimmed.isEmpty || trimmed.length > max) return null;
    return trimmed;
  }

  static List<int> _indices(Object? value, int length) {
    if (value is! List) return const [];
    return value
        .whereType<int>()
        .where((index) => index >= 0 && index < length)
        .toSet()
        .toList()
      ..sort();
  }

  static String _text(Object? value, {int max = 240, bool trim = true}) {
    if (value is! String || value.trim().isEmpty || value.length > max) {
      throw const FormatException('无效的卡片文字');
    }
    return trim ? value.trim() : value;
  }

  static List<String> _list(Object? value, {int min = 1, int max = 8}) {
    if (value is! List || value.length < min || value.length > max) {
      throw const FormatException('无效的卡片条目');
    }
    return value.map(_text).toList();
  }
}

class ChecklistData {
  const ChecklistData(this.title, this.items, {this.completed = const {}});

  factory ChecklistData.fromJson(Object? json) {
    if (json
        case {
          'title': final String title,
          'items': final List items,
          'completed': final List completed,
        }
        when items.isNotEmpty && items.every((item) => item is String)) {
      return ChecklistData(
        title,
        List<String>.unmodifiable(items),
        completed: Set<int>.unmodifiable(
          completed.whereType<int>().where(
            (index) => index >= 0 && index < items.length,
          ),
        ),
      );
    }
    throw const FormatException('Invalid checklist');
  }

  final String title;
  final List<String> items;
  final Set<int> completed;

  Iterable<String> get remaining sync* {
    for (final (index, item) in items.indexed) {
      if (!completed.contains(index)) yield item;
    }
  }

  ChecklistData withItem(int index, bool checked) {
    final next = {...completed};
    if (checked) {
      next.add(index);
    } else {
      next.remove(index);
    }
    return ChecklistData(title, items, completed: Set.unmodifiable(next));
  }

  Map<String, Object?> toJson() => {
    'title': title,
    'items': items,
    'completed': completed.toList()..sort(),
  };
}
