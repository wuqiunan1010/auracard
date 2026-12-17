import 'dart:convert';

import 'package:http/http.dart' as http;

import 'card_data.dart';

class WebSearchClient {
  const WebSearchClient(this.client);
  final http.Client client;

  static const _headers = {
    'user-agent':
        'Mozilla/5.0 (Windows NT 10.0; Win64; x64) AppleWebKit/537.36 '
        '(KHTML, like Gecko) Chrome/131.0.0.0 Safari/537.36',
    'accept-language': 'zh-CN,zh;q=0.9,en;q=0.8',
  };

  Future<ChatCard> search(String query) async {
    final trimmed = query.trim();
    if (trimmed.length < 2 || trimmed.length > 120) {
      throw const FormatException('请输入 2–120 字的搜索关键词');
    }

    final hasCjk = RegExp(r'[\u4e00-\u9fff]').hasMatch(trimmed);
    final batches = await Future.wait([
      if (hasCjk) _searchSo(trimmed),
      _searchBing(trimmed, hasCjk: hasCjk),
      _searchDuckDuckGoHtml(trimmed),
      _searchWikipedia(
        trimmed,
        host: hasCjk ? 'zh.wikipedia.org' : 'en.wikipedia.org',
      ),
      _searchDuckDuckGoInstant(trimmed),
      _searchGithub(trimmed),
    ]);

    final seen = <String>{};
    final results = <Json>[];
    for (final batch in batches) {
      for (final item in batch) {
        final key =
            (item['url'] as String?)?.toLowerCase() ??
            (item['title'] as String).toLowerCase();
        if (!seen.add(key)) continue;
        results.add(item);
        if (results.length == 6) break;
      }
      if (results.length == 6) break;
    }

    if (results.isEmpty) {
      throw const FormatException('未检索到相关公开网页结果');
    }
    return CardRegistry.validate(CardType.search, {
      'query': trimmed,
      'results': results,
    });
  }

  Future<Json> fetchPage(String rawUrl) async {
    final uri = Uri.tryParse(rawUrl.trim());
    if (uri == null ||
        (uri.scheme != 'https' && uri.scheme != 'http') ||
        uri.host.isEmpty ||
        _isPrivateHost(uri.host)) {
      throw const FormatException('仅支持读取公开的 HTTP/HTTPS 网页地址');
    }
    if (_isSearchEnginePage(uri)) {
      throw const FormatException('请使用 web_search 工具进行关键词搜索，不要用 web_fetch 抓取搜索引擎页面');
    }

    final response = await client
        .get(
          uri,
          headers: {
            ..._headers,
            'accept':
                'text/html,application/xhtml+xml,text/plain,application/json;q=0.9',
          },
        )
        .timeout(const Duration(seconds: 10));

    if (response.statusCode < 200 || response.statusCode >= 300) {
      throw FormatException('网页返回 HTTP ${response.statusCode}');
    }
    final contentType = (response.headers['content-type'] ?? '').toLowerCase();
    if (contentType.isNotEmpty &&
        !contentType.contains('text/') &&
        !contentType.contains('html') &&
        !contentType.contains('xml') &&
        !contentType.contains('json')) {
      throw const FormatException('该链接不是可读取的文本或网页内容');
    }

    final raw = utf8.decode(response.bodyBytes, allowMalformed: true);
    if (!contentType.contains('html') && !raw.trimLeft().startsWith('<')) {
      final text = _normalizeWhitespace(raw);
      return {
        'ok': true,
        'url': uri.toString(),
        'title': uri.host,
        'content': _trim(text, 4800),
        'truncated': text.length > 4800,
      };
    }

    final titleMatch = RegExp(
      r'<title[^>]*>(.*?)</title>',
      caseSensitive: false,
      dotAll: true,
    ).firstMatch(raw);
    final title = _cleanSnippet(titleMatch?.group(1) ?? uri.host);

    final cleaned = _extractReadableText(raw);
    if (cleaned.isEmpty) {
      throw const FormatException('网页正文中没有可提取的文本内容');
    }
    return {
      'ok': true,
      'url': uri.toString(),
      'title': title,
      'content': _trim(cleaned, 4800),
      'truncated': cleaned.length > 4800,
    };
  }

  Future<http.Response> _getWithCookies(
    Uri uri, {
    Map<String, String> extraHeaders = const {},
    Duration timeout = const Duration(seconds: 6),
  }) async {
    var current = uri;
    final cookies = <String, String>{};
    for (var hop = 0; hop < 5; hop++) {
      final request = http.Request('GET', current)
        ..followRedirects = false
        ..headers.addAll({
          ..._headers,
          ...extraHeaders,
          if (cookies.isNotEmpty)
            'cookie': cookies.entries
                .map((e) => '${e.key}=${e.value}')
                .join('; '),
        });
      final streamed = await client.send(request).timeout(timeout);
      final setCookie = streamed.headers['set-cookie'];
      if (setCookie != null) {
        for (final part in setCookie.split(RegExp(r',(?=[^;]+=)'))) {
          final kv = part.split(';').first.trim();
          final eq = kv.indexOf('=');
          if (eq > 0) {
            cookies[kv.substring(0, eq).trim()] = kv.substring(eq + 1).trim();
          }
        }
      }
      final location = streamed.headers['location'];
      if (streamed.statusCode >= 300 &&
          streamed.statusCode < 400 &&
          location != null &&
          location.isNotEmpty) {
        await streamed.stream.drain<void>();
        current = current.resolve(location);
        continue;
      }
      final bytes = await streamed.stream.toBytes().timeout(timeout);
      return http.Response.bytes(
        bytes,
        streamed.statusCode,
        headers: streamed.headers,
        request: request,
      );
    }
    throw const FormatException('重定向次数过多');
  }

  Future<List<Json>> _searchBing(String query, {bool hasCjk = false}) async {
    try {
      final uri = Uri.https('www.bing.com', '/search', {
        'q': query,
        'mkt': hasCjk ? 'zh-CN' : 'en-US',
        'form': 'QBLH',
      });
      final response = await _getWithCookies(
        uri,
        extraHeaders: {
          'accept':
              'text/html,application/xhtml+xml,application/xml;q=0.9,*/*;q=0.8',
        },
      );
      if (response.statusCode != 200) return const [];
      final html = utf8.decode(response.bodyBytes, allowMalformed: true);
      final chunks = html.split(RegExp(r'<li[^>]*class="[^"]*\bb_algo\b', caseSensitive: false));
      if (chunks.length <= 1) return const [];

      final queryTokens = query
          .toLowerCase()
          .split(RegExp(r'\s+'))
          .where((token) => token.length >= 2)
          .toList();
      final items = <Json>[];
      for (final rawChunk in chunks.skip(1)) {
        final endIdx = rawChunk.indexOf('</ol>');
        final chunk = endIdx > 0 ? rawChunk.substring(0, endIdx) : rawChunk;
        final linkMatch = RegExp(
          r'<h2[^>]*>.*?<a[^>]*href="([^"]+)"[^>]*>(.*?)</a>',
          caseSensitive: false,
          dotAll: true,
        ).firstMatch(chunk);
        if (linkMatch == null) continue;
        final url = _decodeEntities(linkMatch.group(1) ?? '').trim();
        final title = _cleanSnippet(linkMatch.group(2) ?? '');
        if (title.isEmpty ||
            (!url.startsWith('http://') && !url.startsWith('https://'))) {
          continue;
        }
        final snippetMatch =
            RegExp(
              r'<p[^>]*>(.*?)</p>',
              caseSensitive: false,
              dotAll: true,
            ).firstMatch(chunk) ??
            RegExp(
              r'<div[^>]*class="[^"]*b_caption[^"]*"[^>]*>(.*?)</div>',
              caseSensitive: false,
              dotAll: true,
            ).firstMatch(chunk);
        final snippet = _cleanSnippet(snippetMatch?.group(1) ?? title);
        if (hasCjk && queryTokens.isNotEmpty) {
          final combined = '$title $snippet'.toLowerCase();
          if (!queryTokens.any(combined.contains)) continue;
        }
        items.add({
          'title': _trim(title, 100),
          'snippet': snippet,
          'source': 'Bing',
          'url': url,
        });
        if (items.length >= 3) break;
      }
      return items;
    } catch (_) {
      return const [];
    }
  }

  Future<List<Json>> _searchSo(String query) async {
    try {
      final uri = Uri.https('www.so.com', '/s', {'q': query});
      final response = await _getWithCookies(
        uri,
        extraHeaders: {
          'accept':
              'text/html,application/xhtml+xml,application/xml;q=0.9,*/*;q=0.8',
        },
      );
      if (response.statusCode != 200) return const [];
      final html = utf8.decode(response.bodyBytes, allowMalformed: true);
      final chunks = html.split(RegExp(r'<li[^>]*class="[^"]*\bres-list\b', caseSensitive: false));
      if (chunks.length <= 1) return const [];

      final items = <Json>[];
      for (final chunk in chunks.skip(1)) {
        final h3Match = RegExp(
          r'<h3[^>]*>.*?<a[^>]*>(.*?)</a>',
          caseSensitive: false,
          dotAll: true,
        ).firstMatch(chunk);
        if (h3Match == null) continue;
        final anchorTag = h3Match.group(0) ?? '';
        final mdurl = RegExp(
          r'data-mdurl="([^"]+)"',
          caseSensitive: false,
        ).firstMatch(anchorTag)?.group(1);
        final href = RegExp(
          r'href="([^"]+)"',
          caseSensitive: false,
        ).firstMatch(anchorTag)?.group(1);
        final url = _decodeEntities((mdurl ?? href ?? '').trim());
        final title = _cleanSnippet(h3Match.group(1) ?? '');
        if (title.isEmpty ||
            (!url.startsWith('http://') && !url.startsWith('https://'))) {
          continue;
        }
        final summaryMatch =
            RegExp(
              r'<span[^>]*class="[^"]*res-list-summary[^"]*"[^>]*>(.*?)</span>',
              caseSensitive: false,
              dotAll: true,
            ).firstMatch(chunk) ??
            RegExp(
              r'<p[^>]*class="[^"]*res-desc[^"]*"[^>]*>(.*?)</p>',
              caseSensitive: false,
              dotAll: true,
            ).firstMatch(chunk);
        final snippet = _cleanSnippet(summaryMatch?.group(1) ?? title);
        items.add({
          'title': _trim(title, 100),
          'snippet': snippet,
          'source': '360搜索',
          'url': url,
        });
        if (items.length >= 5) break;
      }
      return items;
    } catch (_) {
      return const [];
    }
  }

  Future<List<Json>> _searchDuckDuckGoHtml(String query) async {
    try {
      final uri = Uri.https('html.duckduckgo.com', '/html/', {'q': query});
      final response = await client
          .get(uri, headers: {..._headers, 'accept': 'text/html'})
          .timeout(const Duration(seconds: 6));
      if (response.statusCode != 200) return const [];
      final html = utf8.decode(response.bodyBytes, allowMalformed: true);
      final linkMatches = RegExp(
        r'<a[^>]*class="[^"]*result__a[^"]*"[^>]*href="([^"]+)"[^>]*>(.*?)</a>',
        caseSensitive: false,
        dotAll: true,
      ).allMatches(html).toList();
      final snippetMatches = RegExp(
        r'<a[^>]*class="[^"]*result__snippet[^"]*"[^>]*>(.*?)</a>',
        caseSensitive: false,
        dotAll: true,
      ).allMatches(html).toList();

      final items = <Json>[];
      for (var i = 0; i < linkMatches.length; i++) {
        final rawHref = _decodeEntities(linkMatches[i].group(1) ?? '').trim();
        final url = _unwrapDuckDuckGoUrl(rawHref);
        final title = _cleanSnippet(linkMatches[i].group(2) ?? '');
        if (title.isEmpty || url == null) continue;
        final snippet = i < snippetMatches.length
            ? _cleanSnippet(snippetMatches[i].group(1) ?? '')
            : title;
        items.add({
          'title': _trim(title, 100),
          'snippet': snippet,
          'source': 'Web',
          'url': url,
        });
        if (items.length >= 3) break;
      }
      return items;
    } catch (_) {
      return const [];
    }
  }

  Future<List<Json>> _searchWikipedia(
    String query, {
    required String host,
  }) async {
    try {
      final uri = Uri.https(host, '/w/api.php', {
        'action': 'query',
        'list': 'search',
        'srsearch': query,
        'srlimit': '2',
        'format': 'json',
        'utf8': '1',
        'origin': '*',
      });
      final response = await client
          .get(uri, headers: _headers)
          .timeout(const Duration(seconds: 6));
      if (response.statusCode != 200) return const [];
      final decoded = jsonDecode(utf8.decode(response.bodyBytes));
      final list = ((decoded as Map)['query'] as Map?)?['search'];
      if (list is! List) return const [];
      return [
        for (final row in list.whereType<Map>())
          if (row['title'] case final String title)
            {
              'title': title,
              'snippet': _cleanSnippet('${row['snippet'] ?? ''}'),
              'source': 'Wikipedia',
              'url':
                  'https://$host/wiki/${Uri.encodeComponent(title.replaceAll(' ', '_'))}',
            },
      ];
    } catch (_) {
      return const [];
    }
  }

  Future<List<Json>> _searchDuckDuckGoInstant(String query) async {
    try {
      final uri = Uri.https('api.duckduckgo.com', '/', {
        'q': query,
        'format': 'json',
        'no_html': '1',
        'skip_disambig': '1',
      });
      final response = await client
          .get(uri, headers: _headers)
          .timeout(const Duration(seconds: 6));
      if (response.statusCode != 200) return const [];
      final decoded = jsonDecode(utf8.decode(response.bodyBytes));
      if (decoded is! Map) return const [];
      final items = <Json>[];
      final abstractText = '${decoded['AbstractText'] ?? ''}'.trim();
      final heading = '${decoded['Heading'] ?? query}'.trim();
      final abstractUrl = '${decoded['AbstractURL'] ?? ''}'.trim();
      if (abstractText.isNotEmpty) {
        items.add({
          'title': heading.isEmpty ? query : heading,
          'snippet': _trim(abstractText, 240),
          'source': '${decoded['AbstractSource'] ?? 'DuckDuckGo'}',
          if (abstractUrl.isNotEmpty) 'url': abstractUrl,
        });
      }
      if (decoded['RelatedTopics'] case final List topics) {
        for (final topic in topics.whereType<Map>()) {
          final text = '${topic['Text'] ?? ''}'.trim();
          final firstUrl = '${topic['FirstURL'] ?? ''}'.trim();
          if (text.isEmpty) continue;
          items.add({
            'title': _trim(text.split(' - ').first, 80),
            'snippet': _trim(text, 240),
            'source': 'DuckDuckGo',
            if (firstUrl.isNotEmpty) 'url': firstUrl,
          });
          if (items.length >= 2) break;
        }
      }
      return items;
    } catch (_) {
      return const [];
    }
  }

  Future<List<Json>> _searchGithub(String query) async {
    try {
      final uri = Uri.https('api.github.com', '/search/repositories', {
        'q': query,
        'per_page': '2',
      });
      final response = await client
          .get(
            uri,
            headers: {..._headers, 'accept': 'application/vnd.github+json'},
          )
          .timeout(const Duration(seconds: 6));
      if (response.statusCode != 200) return const [];
      final decoded = jsonDecode(utf8.decode(response.bodyBytes));
      final items = (decoded as Map)['items'];
      if (items is! List) return const [];
      return [
        for (final repo in items.whereType<Map>())
          if (repo['full_name'] case final String name)
            {
              'title': name,
              'snippet': _trim(
                '${repo['description'] ?? 'GitHub 开源项目'}'
                '${repo['stargazers_count'] != null ? '（★ ${repo['stargazers_count']}）' : ''}',
                240,
              ),
              'source': 'GitHub',
              if (repo['html_url'] case final String url) 'url': url,
            },
      ];
    } catch (_) {
      return const [];
    }
  }

  static String? _unwrapDuckDuckGoUrl(String href) {
    if (href.startsWith('//')) href = 'https:$href';
    final uri = Uri.tryParse(href);
    if (uri == null) return null;
    if (uri.host.contains('duckduckgo.com') &&
        uri.queryParameters['uddg'] != null) {
      final target = uri.queryParameters['uddg']!;
      if (target.startsWith('http://') || target.startsWith('https://')) {
        return target;
      }
    }
    if (uri.scheme == 'http' || uri.scheme == 'https') return uri.toString();
    return null;
  }

  static bool _isSearchEnginePage(Uri uri) {
    final host = uri.host.toLowerCase();
    final path = uri.path.toLowerCase();
    if (host.contains('bing.com') && path.startsWith('/search')) return true;
    if (host.contains('google.') && path.startsWith('/search')) return true;
    if (host.contains('baidu.com') && path == '/s') return true;
    if (host.contains('so.com') && path == '/s') return true;
    if (host.contains('sogou.com') && path == '/web') return true;
    return false;
  }

  static bool _isPrivateHost(String host) {
    final lower = host.toLowerCase();
    if (lower == 'localhost' ||
        lower == '::1' ||
        lower.endsWith('.local') ||
        lower.startsWith('127.') ||
        lower.startsWith('10.') ||
        lower.startsWith('192.168.') ||
        lower.startsWith('169.254.')) {
      return true;
    }
    final match = RegExp(r'^172\.(\d{1,3})\.').firstMatch(lower);
    if (match != null) {
      final second = int.tryParse(match.group(1)!) ?? 0;
      if (second >= 16 && second <= 31) return true;
    }
    return false;
  }

  static String _extractReadableText(String html) {
    final scoped =
        RegExp(
          r'<(article|main)\b[^>]*>(.*?)</\1>',
          caseSensitive: false,
          dotAll: true,
        ).firstMatch(html)?.group(2);
    final candidate = scoped != null ? _stripHtmlToText(scoped) : '';
    if (candidate.length >= 160) return candidate;
    return _stripHtmlToText(html);
  }

  static String _stripHtmlToText(String html) {
    var text = html
        .replaceAll(RegExp(r'<!--.*?-->', dotAll: true), ' ')
        .replaceAll(
          RegExp(
            r'<(script|style|noscript|svg|nav|footer|header|aside)[^>]*>.*?</\1>',
            caseSensitive: false,
            dotAll: true,
          ),
          ' ',
        )
        .replaceAll(
          RegExp(
            r'</?(p|div|li|h[1-6]|tr|blockquote|pre|section|article|br)[^>]*>',
            caseSensitive: false,
          ),
          '\n',
        )
        .replaceAll(RegExp(r'<[^>]+>'), ' ');
    text = _decodeEntities(text);
    return _normalizeWhitespace(text);
  }

  static String _normalizeWhitespace(String raw) {
    final lines = [
      for (final line in raw.split('\n'))
        if (line.replaceAll(RegExp(r'\s+'), ' ').trim().isNotEmpty)
          line.replaceAll(RegExp(r'\s+'), ' ').trim(),
    ];
    return lines.join('\n');
  }

  static String _decodeEntities(String raw) {
    var out = raw
        .replaceAll('&quot;', '"')
        .replaceAll('&#34;', '"')
        .replaceAll('&apos;', "'")
        .replaceAll('&#39;', "'")
        .replaceAll('&amp;', '&')
        .replaceAll('&lt;', '<')
        .replaceAll('&gt;', '>')
        .replaceAll('&nbsp;', ' ')
        .replaceAll('&ensp;', ' ')
        .replaceAll('&emsp;', ' ')
        .replaceAll('&middot;', '·');
    out = out.replaceAllMapped(RegExp(r'&#(\d+);'), (m) {
      final code = int.tryParse(m.group(1)!);
      return code != null && code > 0 && code <= 0x10FFFF
          ? String.fromCharCode(code)
          : m.group(0)!;
    });
    return out;
  }

  static String _cleanSnippet(String raw) {
    final plain = _decodeEntities(
      raw.replaceAll(RegExp(r'<[^>]+>'), ' '),
    ).replaceAll(RegExp(r'\s+'), ' ').trim();
    return plain.isEmpty ? '查看网页详情' : _trim(plain, 240);
  }

  static String _trim(String value, int max) =>
      value.length <= max ? value : '${value.substring(0, max - 1)}…';
}
