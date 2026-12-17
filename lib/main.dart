import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:math' as math;

import 'package:file_selector/file_selector.dart';
import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:flutter/rendering.dart' show ScrollDirection;
import 'package:flutter/services.dart';
import 'package:http/http.dart' as http;
import 'package:image_picker/image_picker.dart';
import 'package:material_ui/material_ui.dart';
import 'package:path_provider/path_provider.dart';

import 'aura_hero_showcase.dart';
import 'card_catalog.dart';
import 'card_data.dart';
import 'chat_session.dart';
import 'chat_widgets.dart';
import 'composer_bar.dart';
import 'demo_cards.dart';
import 'history_sheet.dart';
import 'model_client.dart';
import 'model_config.dart';
import 'model_settings.dart';
import 'privacy_dialog.dart';
import 'weather_client.dart';
import 'web_search_client.dart';

typedef ChatImagePicker = Future<ChatImage?> Function(ImageSource source);
typedef ChatFilePicker = Future<ChatAttachment?> Function();
typedef ChatBackupPicker = Future<String?> Function();

void main() => runApp(const AuraCardApp());

class AuraCardApp extends StatefulWidget {
  const AuraCardApp({
    super.key,
    this.sessionStore,
    this.loopHero = true,
    this.requirePrivacyConsent = true,
    this.pickImage,
    this.pickFile,
    this.pickBackupJson,
  });

  final ChatSessionStore? sessionStore;
  final bool loopHero;
  final bool requirePrivacyConsent;
  final ChatImagePicker? pickImage;
  final ChatFilePicker? pickFile;
  final ChatBackupPicker? pickBackupJson;

  @override
  State<AuraCardApp> createState() => _AuraCardAppState();
}

class _AuraCardAppState extends State<AuraCardApp> {
  ThemeMode _mode = ThemeMode.system;

  static ThemeData _theme(Brightness brightness) {
    final dark = brightness == Brightness.dark;
    final colors =
        ColorScheme.fromSeed(
          seedColor: const Color(0xFF766183),
          brightness: brightness,
        ).copyWith(
          surface: dark ? const Color(0xFF181817) : const Color(0xFFF4F3F6),
          surfaceContainer: dark
              ? const Color(0xFF222220)
              : const Color(0xFFFFFFFF),
          surfaceContainerHighest: dark
              ? const Color(0xFF2E2D2A)
              : const Color(0xFFEBE8F0),
          outlineVariant: dark
              ? const Color(0xFF383734)
              : const Color(0xFFE2DFE8),
          outline: dark ? const Color(0xFF77716D) : const Color(0xFF918B99),
          onSurface: dark ? const Color(0xFFF0EDE7) : const Color(0xFF1D1B22),
          onSurfaceVariant: dark
              ? const Color(0xFFAAA6A0)
              : const Color(0xFF666170),
          primary: dark ? const Color(0xFFC1B5D4) : const Color(0xFF6B5387),
        );

    return ThemeData(
      colorScheme: colors,
      scaffoldBackgroundColor: colors.surface,
      popupMenuTheme: PopupMenuThemeData(color: colors.surfaceContainer),
    );
  }

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'AuraCard',
      debugShowCheckedModeBanner: false,
      theme: _theme(Brightness.light),
      darkTheme: _theme(Brightness.dark),
      themeMode: _mode,
      themeAnimationDuration:
          MediaQuery.maybeDisableAnimationsOf(context) == true
          ? Duration.zero
          : const Duration(milliseconds: 220),
      home: ChatPage(
        mode: _mode,
        sessionStore: widget.sessionStore,
        loopHero: widget.loopHero,
        requirePrivacyConsent: widget.requirePrivacyConsent,
        pickImage: widget.pickImage,
        pickFile: widget.pickFile,
        pickBackupJson: widget.pickBackupJson,
        onModeChanged: (mode) => setState(() => _mode = mode),
      ),
    );
  }
}

class ChatPage extends StatefulWidget {
  const ChatPage({
    super.key,
    this.sessionStore,
    this.loopHero = true,
    this.requirePrivacyConsent = true,
    this.pickImage,
    this.pickFile,
    this.pickBackupJson,
    required this.mode,
    required this.onModeChanged,
  });

  final ChatSessionStore? sessionStore;
  final bool loopHero;
  final bool requirePrivacyConsent;
  final ChatImagePicker? pickImage;
  final ChatFilePicker? pickFile;
  final ChatBackupPicker? pickBackupJson;
  final ThemeMode mode;
  final ValueChanged<ThemeMode> onModeChanged;

  @override
  State<ChatPage> createState() => _ChatPageState();
}

class _ChatPageState extends State<ChatPage>
    with SingleTickerProviderStateMixin {
  final _input = TextEditingController();
  final _inputFocus = FocusNode();
  final _scroll = ScrollController();
  final _messages = <ChatMessage>[];
  final _sessions = <ChatSession>[];
  final _enteredMessages = <int>{};
  final _enteredCards = <int>{};
  final _draft = ValueNotifier('');
  final _draftReasoning = ValueNotifier('');
  late final _sessionStore = widget.sessionStore ?? ChatSessionStore();
  final _modelStore = ModelStore();
  final _imagePicker = ImagePicker();
  final _pendingImages = <ChatImage>[];
  final _pendingFiles = <ChatAttachment>[];
  final _draftCards = <ChatCard>[];
  final _draftCardOffsets = <int>[];
  ModelConfiguration _models = const ModelConfiguration();
  bool _webSearch = false;
  http.Client? _requestClient;
  bool _awaitingCard = false;
  late final AnimationController _sendGlint;
  Timer? _replyTimer;
  bool _generating = false;
  bool _followLatest = true;
  bool _scrollScheduled = false;
  bool _showLatest = false;
  bool _restoring = true;
  bool _restoreFailed = false;
  bool _saveFailed = false;
  int? _activeId;

  static const _prompts = [
    (Icons.cloud_outlined, '聊聊天气', '为什么下雨前会觉得闷热？'),
    (Icons.auto_stories_outlined, '写个故事', '写一个关于深夜书店的短故事。'),
    (Icons.checklist_rounded, '做个清单', '帮我列一份周末徒步装备清单。'),
  ];

  static const _acceptedDocExtensions = [
    'txt',
    'md',
    'markdown',
    'json',
    'yaml',
    'yml',
    'dart',
    'py',
    'js',
    'jsx',
    'ts',
    'tsx',
    'java',
    'kt',
    'swift',
    'go',
    'rs',
    'c',
    'cpp',
    'h',
    'css',
    'html',
    'xml',
    'csv',
    'sql',
    'log',
    'sh',
    'ps1',
    'toml',
    'ini',
  ];

  @override
  void initState() {
    super.initState();
    _sendGlint = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 460),
      value: 1,
    );
    unawaited(_restoreSession());
    unawaited(_loadModels());
    if (widget.requirePrivacyConsent) {
      unawaited(_checkPrivacyConsent());
    }
  }

  Future<void> _checkPrivacyConsent() async {
    try {
      const store = PrivacyConsentStore();
      if (await store.isAccepted() || !mounted) return;
      WidgetsBinding.instance.addPostFrameCallback((_) async {
        if (!mounted) return;
        final accepted = await showDialog<bool>(
          context: context,
          barrierDismissible: false,
          builder: (_) => const PrivacyConsentDialog(),
        );
        if (accepted == true) {
          await store.markAccepted();
        }
      });
    } catch (_) {}
  }

  Future<void> _loadModels() async {
    try {
      final config = await _modelStore.load();
      final webSearch = await _modelStore.loadWebSearch();
      if (mounted) {
        setState(() {
          _models = config;
          _webSearch = webSearch;
        });
      }
    } catch (_) {
      // A settings read failure does not prevent local demo chat.
    }
  }

  Future<void> _selectActiveModel(String? activeId) async {
    final next = ModelConfiguration(
      activeId: activeId,
      profiles: _models.profiles,
    );
    setState(() => _models = next);
    try {
      await _modelStore.save(next);
    } catch (_) {}
  }

  Future<void> _toggleWebSearch() async {
    final next = !_webSearch;
    setState(() => _webSearch = next);
    try {
      await _modelStore.saveWebSearch(next);
    } catch (_) {}
  }

  Future<void> _showModelPicker() async {
    _inputFocus.unfocus();
    final selected = await showModalBottomSheet<({String? id})>(
      context: context,
      showDragHandle: true,
      useSafeArea: true,
      constraints: const BoxConstraints(maxWidth: 520),
      builder: (context) => ModelPickerSheet(
        configuration: _models,
        onManage: () {
          Navigator.pop(context);
          unawaited(_showModels());
        },
      ),
    );
    if (!mounted || selected == null || selected.id == _models.activeId) return;
    await _selectActiveModel(selected.id);
  }

  Future<void> _pickAttachmentChoice(ComposerAttachmentChoice choice) async {
    if (choice == ComposerAttachmentChoice.file) {
      await _pickDocumentFile();
      return;
    }
    final source = choice == ComposerAttachmentChoice.camera
        ? ImageSource.camera
        : ImageSource.gallery;
    await _pickImageAttachment(source);
  }

  Future<void> _pickImageAttachment(ImageSource source) async {
    if (_generating || _pendingImages.length >= 4) return;
    try {
      ChatImage? image;
      if (widget.pickImage case final picker?) {
        image = await picker(source);
      } else {
        final file = await _imagePicker.pickImage(
          source: source,
          maxWidth: 1280,
          maxHeight: 1280,
          imageQuality: 82,
        );
        if (file == null) return;
        final bytes = await file.readAsBytes();
        if (bytes.isEmpty) return;
        final lower = file.name.toLowerCase();
        final mime = lower.endsWith('.png')
            ? 'image/png'
            : lower.endsWith('.webp')
            ? 'image/webp'
            : 'image/jpeg';
        image = ChatImage.fromBytes(mimeType: mime, bytes: bytes);
      }
      if (!mounted || image == null) return;
      setState(() => _pendingImages.add(image!));
    } catch (_) {
      if (mounted) {
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(const SnackBar(content: Text('未能读取所选图片，请重试或检查权限。')));
      }
    }
  }

  Future<void> _pickDocumentFile() async {
    if (_generating || _pendingFiles.length >= 3) return;
    try {
      ChatAttachment? attachment;
      if (widget.pickFile case final picker?) {
        attachment = await picker();
      } else {
        final xFile = await openFile(
          acceptedTypeGroups: const [
            XTypeGroup(label: '代码与文本文档', extensions: _acceptedDocExtensions),
          ],
        );
        if (xFile == null) return;
        final bytes = await xFile.readAsBytes();
        if (bytes.isEmpty) return;
        if (bytes.length > 256 * 1024) {
          if (mounted) {
            ScaffoldMessenger.of(context).showSnackBar(
              const SnackBar(content: Text('单个文档暂支持不超过 256 KB，请精简后重试。')),
            );
          }
          return;
        }
        final decoded = utf8.decode(bytes, allowMalformed: true);
        attachment = ChatAttachment(
          name: xFile.name,
          textContent: decoded,
          sizeBytes: bytes.length,
          mimeType: xFile.mimeType,
        );
      }
      if (!mounted || attachment == null) return;
      setState(() => _pendingFiles.add(attachment!));
    } catch (_) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('未能读取所选文件，请确认为 UTF-8 文本或代码文件。')),
        );
      }
    }
  }

  Future<void> _showModels() async {
    _inputFocus.unfocus();
    await Navigator.of(context).push<void>(
      MaterialPageRoute(
        builder: (context) =>
            ModelSettingsPage(store: _modelStore, configuration: _models),
      ),
    );
    if (mounted) await _loadModels();
  }

  Future<void> _restoreSession() async {
    try {
      final history = await _sessionStore.load();
      if (!mounted) return;
      setState(() {
        _sessions.addAll(history.sessions);
        _applySession(
          _sessions
              .where((session) => session.id == history.activeId)
              .firstOrNull,
        );
        _restoring = false;
        _restoreFailed = false;
      });
      _scrollToLatest();
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _restoring = false;
        _restoreFailed = true;
      });
    }
  }

  Future<void> _saveHistory() async {
    try {
      await _sessionStore.save(
        ChatHistory(activeId: _activeId, sessions: _sessions),
      );
      if (mounted && _saveFailed) setState(() => _saveFailed = false);
    } catch (_) {
      if (mounted && !_saveFailed) setState(() => _saveFailed = true);
    }
  }

  void _saveCurrentSession() {
    final id = _activeId!;
    final existing = _sessions.where((session) => session.id == id).firstOrNull;
    _sessions.removeWhere((session) => session.id == id);
    _sessions.insert(
      0,
      ChatSession(
        id,
        List.unmodifiable(_messages),
        customTitle: existing?.customTitle,
      ),
    );
    unawaited(_saveHistory());
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (MediaQuery.disableAnimationsOf(context)) {
      _sendGlint.value = 1;
    }
  }

  @override
  void dispose() {
    _replyTimer?.cancel();
    _cancelRequest();
    _sendGlint.dispose();
    _input.dispose();
    _inputFocus.dispose();
    _scroll.dispose();
    _draft.dispose();
    _draftReasoning.dispose();
    super.dispose();
  }

  void _cancelRequest() {
    final client = _requestClient;
    _requestClient = null;
    client?.close();
  }

  void _scrollToLatest() {
    if (!_followLatest || _scrollScheduled) return;
    _scrollScheduled = true;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      _scrollScheduled = false;
      if (!mounted || !_scroll.hasClients || !_followLatest) return;
      final position = _scroll.position;
      if (position.extentAfter > 0.5) _scroll.jumpTo(position.maxScrollExtent);
    });
    WidgetsBinding.instance.ensureVisualUpdate();
  }

  void _setFollowing(bool following) {
    _followLatest = following;
    if (_showLatest == following) {
      setState(() => _showLatest = !following);
    }
  }

  void _returnToLatest() {
    _setFollowing(true);
    if (!_scroll.hasClients) return;
    if (MediaQuery.disableAnimationsOf(context)) {
      _scrollToLatest();
    } else {
      _scroll.animateTo(
        _scroll.position.maxScrollExtent,
        duration: const Duration(milliseconds: 220),
        curve: Curves.easeOutCubic,
      );
    }
  }

  void _send(String value, {String? followUp}) {
    final prompt = value.trim();
    final attachedImages = followUp == null
        ? List<ChatImage>.of(_pendingImages)
        : const <ChatImage>[];
    final attachedFiles = followUp == null
        ? List<ChatAttachment>.of(_pendingFiles)
        : const <ChatAttachment>[];
    if ((prompt.isEmpty && attachedImages.isEmpty && attachedFiles.isEmpty) ||
        _generating) {
      return;
    }
    _input.clear();
    if (followUp == null) {
      _pendingImages.clear();
      _pendingFiles.clear();
    }
    _draft.value = '';
    _draftReasoning.value = '';
    _draftCards.clear();
    _draftCardOffsets.clear();
    _setFollowing(true);
    setState(() {
      _activeId ??=
          _sessions.fold(
            0,
            (largest, session) => math.max(largest, session.id),
          ) +
          1;
      _messages.add(
        ChatMessage(
          prompt,
          fromUser: true,
          images: attachedImages,
          files: attachedFiles,
        ),
      );
      _generating = true;
    });
    _saveCurrentSession();
    _scrollToLatest();

    final reducedMotion = MediaQuery.disableAnimationsOf(context);
    if (!reducedMotion) _sendGlint.forward(from: 0);
    _dispatchReply(
      prompt,
      followUp: followUp,
      attachedImages: attachedImages,
      attachedFiles: attachedFiles,
      reducedMotion: reducedMotion,
    );
  }

  void _dispatchReply(
    String prompt, {
    String? followUp,
    List<ChatImage> attachedImages = const [],
    List<ChatAttachment> attachedFiles = const [],
    required bool reducedMotion,
  }) {
    if (RegExp(r'^查询\s*(.{2,40}?)\s*实时天气[。！!？?]?$').firstMatch(prompt)
        case final match?) {
      unawaited(_sendWeather(match.group(1)!));
      return;
    }
    if (_models.active case final profile?) {
      unawaited(_sendToModel(profile));
      return;
    }
    final checklist = followUp == null ? _demoChecklist(prompt) : null;
    final matchedCards = [
      if (checklist != null) ChatCard.checklist(checklist),
      if (followUp == null) ...demoCards(prompt, files: attachedFiles),
    ];
    if (_webSearch &&
        followUp == null &&
        attachedImages.isEmpty &&
        attachedFiles.isEmpty &&
        matchedCards.isEmpty &&
        prompt.length >= 2) {
      final urlMatch = RegExp(r'https?://[^\s]+').firstMatch(prompt);
      if (urlMatch != null) {
        unawaited(_sendWebFetch(urlMatch.group(0)!));
      } else {
        unawaited(_sendWebSearch(prompt));
      }
      return;
    }
    final cards = [
      ...matchedCards,
      if (attachedImages.isNotEmpty && matchedCards.isEmpty && followUp == null)
        ..._demoImageCards(attachedImages.length, prompt),
    ];
    final reply =
        followUp ??
        (attachedFiles.isNotEmpty
            ? '已读取 ${attachedFiles.length} 个附件文档（${attachedFiles.map((f) => f.name).join('、')}）${prompt.isEmpty ? '' : '，并结合「$prompt」整理好概览'}。接通大模型后可直接针对全文代码或文档做深入问答与改写。'
            : attachedImages.isNotEmpty && matchedCards.isEmpty
            ? '已收到你发送的 ${attachedImages.length} 张图片${prompt.isEmpty ? '' : '（$prompt）'}。本地演示模式为你整理了一张识图示例卡；接通视觉大模型后可分析真实画面并自动出卡。'
            : checklist != null
            ? '我把「${checklist.title}」整理成了可以勾选的清单。准备好一项就勾一项，剩下的可以继续一起看。'
            : cards.isNotEmpty
            ? '我把信息整理成卡片，方便你接着查看或选择。'
            : _demoReply(prompt));
    final units = reply.runes.toList();
    _replyTimer = Timer(Duration(milliseconds: reducedMotion ? 200 : 780), () {
      if (reducedMotion) {
        _draft.value = reply;
        _finishReply(cards: cards);
        return;
      }

      var offset = 0;
      _replyTimer = Timer.periodic(const Duration(milliseconds: 25), (_) {
        final count = offset < 12 ? 1 : 3;
        final end = math.min(units.length, offset + count);
        _draft.value += String.fromCharCodes(units, offset, end);
        offset = end;
        if (cards.isNotEmpty &&
            !_awaitingCard &&
            offset >= units.length * 0.55) {
          setState(() => _awaitingCard = true);
        }
        _scrollToLatest();
        if (offset == units.length) _finishReply(cards: cards);
      });
    });
  }

  void _regenerateMessage(int index) {
    if (_generating || index < 0 || index >= _messages.length) return;
    if (_messages[index].fromUser) return;

    ChatMessage? userTurn;
    for (var i = index - 1; i >= 0; i--) {
      if (_messages[i].fromUser) {
        userTurn = _messages[i];
        break;
      }
    }
    if (userTurn == null) return;

    _draft.value = '';
    _draftReasoning.value = '';
    _draftCards.clear();
    _draftCardOffsets.clear();
    _setFollowing(true);
    setState(() {
      _messages.removeRange(index, _messages.length);
      _generating = true;
    });
    _saveCurrentSession();
    _scrollToLatest();

    final reducedMotion = MediaQuery.disableAnimationsOf(context);
    if (!reducedMotion) _sendGlint.forward(from: 0);
    _dispatchReply(
      userTurn.text,
      attachedImages: userTurn.images,
      attachedFiles: userTurn.files,
      reducedMotion: reducedMotion,
    );
  }

  void _deleteMessage(int index) {
    if (_generating || index < 0 || index >= _messages.length) return;
    setState(() {
      _messages.removeAt(index);
      _enteredMessages.clear();
      _enteredCards.clear();
      for (var i = 0; i < _messages.length; i++) {
        _enteredMessages.add(i);
        if (_messages[i].cards.isNotEmpty) _enteredCards.add(i);
      }
    });
    if (_messages.isEmpty) {
      if (_activeId case final id?) {
        setState(() {
          _sessions.removeWhere((session) => session.id == id);
          _activeId = null;
        });
        unawaited(_saveHistory());
      }
    } else {
      _saveCurrentSession();
    }
  }

  Future<void> _sendToModel(ModelProfile profile) async {
    final client = http.Client();
    _requestClient = client;
    try {
      final key = await _modelStore.readKey(profile.id) ?? '';
      if (!identical(_requestClient, client)) return;
      await for (final event in ModelClient(
        client,
      ).chat(profile, key, List.of(_messages), webSearch: _webSearch)) {
        if (!identical(_requestClient, client)) return;
        switch (event) {
          case ModelReasoning(:final text):
            _draftReasoning.value += text;
          case ModelText(:final text):
            if (_awaitingCard) setState(() => _awaitingCard = false);
            _draft.value += text;
          case ModelCardPending():
            setState(() => _awaitingCard = true);
          case ModelCard(:final card):
            setState(() {
              _awaitingCard = false;
              _draftCards.add(card);
              _draftCardOffsets.add(_draft.value.length);
            });
        }
        _scrollToLatest();
      }
      if (identical(_requestClient, client)) {
        _finishReply(
          notice:
              _draft.value.isEmpty &&
                  _draftCards.isEmpty &&
                  _draftReasoning.value.isEmpty
              ? '模型没有返回可显示的内容。'
              : null,
        );
      }
    } catch (error) {
      if (identical(_requestClient, client)) {
        _finishReply(
          notice: error is ModelRequestError
              ? error.message
              : '连接模型失败，请检查网络或模型设置。',
        );
      }
    } finally {
      client.close();
    }
  }

  Future<void> _sendWebSearch(String query) async {
    final client = http.Client();
    _requestClient = client;
    setState(() => _awaitingCard = true);
    try {
      final card = await WebSearchClient(client).search(query);
      if (!identical(_requestClient, client)) return;
      _draft.value = '已为你联网检索到以下公开网页结果，点击条目可继续展开提问。';
      _finishReply(cards: [card]);
    } catch (_) {
      if (identical(_requestClient, client)) {
        _finishReply(notice: '未能获取到公开检索结果，请换个关键词或检查网络后重试。');
      }
    } finally {
      client.close();
    }
  }

  Future<void> _sendWebFetch(String url) async {
    final client = http.Client();
    _requestClient = client;
    setState(() => _awaitingCard = true);
    try {
      final page = await WebSearchClient(client).fetchPage(url);
      if (!identical(_requestClient, client)) return;
      final content = page['content'] as String;
      final preview = content.length <= 280
          ? content
          : '${content.substring(0, 279)}…';
      final card = CardRegistry.validate(CardType.summary, {
        'title': '网页正文抓取',
        'headline': page['title'] as String,
        'highlights': [
          {'label': '来源链接', 'value': page['url'] as String},
          {'label': '正文摘录', 'value': preview},
        ],
        'tags': const ['WebFetch', '正文提取'],
      });
      _draft.value = '已提取该网页的正文内容。接通大模型后可根据完整正文做深度分析与问答。';
      _finishReply(cards: [card]);
    } on FormatException catch (error) {
      if (identical(_requestClient, client)) {
        _finishReply(notice: error.message);
      }
    } catch (_) {
      if (identical(_requestClient, client)) {
        _finishReply(notice: '未能读取该网页内容，请检查链接或网络后重试。');
      }
    } finally {
      client.close();
    }
  }

  List<ChatCard> _demoImageCards(int count, String prompt) => [
    CardRegistry.validate(CardType.summary, {
      'title': '图片识图分析示例',
      'headline':
          '当前为本地演示模式，共收到 $count 张图片${prompt.isEmpty ? '' : '，已结合文字一起预览'}。',
      'highlights': [
        {'label': '视觉能力', 'value': '接入支持图片的大模型后可直接识别截图、文档与实物'},
        {'label': '卡片联动', 'value': '可自动生成摘要卡、代码卡或方案对比卡'},
      ],
      'tags': ['多模态识图', '本地演示'],
    }),
    CardRegistry.validate(CardType.action, {
      'title': '想对这张图做什么？',
      'options': ['总结图中要点', '提取代码或文本', '做对比决策'],
    }),
  ];

  Future<void> _sendWeather(String city) async {
    final client = http.Client();
    _requestClient = client;
    setState(() => _awaitingCard = true);
    try {
      final card = await WeatherClient(client).forecast(city);
      if (!identical(_requestClient, client)) return;
      _draft.value = '这是查询到的最新天气和三天预报。';
      _finishReply(cards: [card]);
    } catch (_) {
      if (identical(_requestClient, client)) {
        _finishReply(notice: '未能获取实时天气，请检查城市名称和网络后重试。');
      }
    } finally {
      client.close();
    }
  }

  void _finishReply({
    bool stopped = false,
    List<ChatCard>? cards,
    String? notice,
  }) {
    _replyTimer?.cancel();
    _cancelRequest();
    final reply = _draft.value.trimRight();
    final reasoning = _draftReasoning.value;
    final finalCards = cards ?? List<ChatCard>.of(_draftCards);
    setState(() {
      if (reply.isNotEmpty ||
          reasoning.isNotEmpty ||
          stopped ||
          finalCards.isNotEmpty ||
          notice != null) {
        if (_draftCards.isNotEmpty) _enteredCards.add(_messages.length);
        _messages.add(
          ChatMessage(
            reply,
            stopped: stopped,
            reasoning: reasoning.isEmpty ? null : reasoning,
            cards: finalCards,
            cardOffsets: List.of(_draftCardOffsets),
            notice: notice,
          ),
        );
      }
      _generating = false;
      _awaitingCard = false;
      _draftCards.clear();
      _draftCardOffsets.clear();
    });
    _draft.value = '';
    _draftReasoning.value = '';
    _saveCurrentSession();
    _scrollToLatest();
  }

  void _updateCard(int messageIndex, int cardIndex, ChatCard card) {
    final message = _messages[messageIndex];
    setState(() {
      _messages[messageIndex] = message.copyWith(
        cards: [...message.cards]..[cardIndex] = card,
      );
    });
    _saveCurrentSession();
  }

  void _applySession(ChatSession? session) {
    _activeId = session?.id;
    _messages.clear();
    if (session != null) _messages.addAll(session.messages);
    _enteredMessages.clear();
    _enteredCards.clear();
    for (final (index, message) in _messages.indexed) {
      _enteredMessages.add(index);
      if (message.cards.isNotEmpty) _enteredCards.add(index);
    }
    _followLatest = true;
    _showLatest = false;
  }

  void _openSession(ChatSession? session) {
    if (session?.id == _activeId) return;
    if (_generating) _finishReply(stopped: true);
    _inputFocus.unfocus();
    _input.clear();
    setState(() => _applySession(session));
    _sendGlint.value = 1;
    _scrollToLatest();
    unawaited(_saveHistory());
  }

  Future<void> _showHistory() async {
    _inputFocus.unfocus();
    final selected = await showModalBottomSheet<int>(
      context: context,
      isScrollControlled: true,
      showDragHandle: true,
      useSafeArea: true,
      constraints: const BoxConstraints(maxWidth: 520),
      builder: (context) => HistorySheet(
        sessions: _sessions,
        activeId: _activeId,
        onRename: _renameSession,
        onDelete: _deleteSession,
        onBackupAction: _handleBackupAction,
      ),
    );
    if (!mounted || selected == null || selected == _activeId) return;
    final session = _sessions
        .where((entry) => entry.id == selected)
        .firstOrNull;
    if (session != null) _openSession(session);
  }

  Future<void> _handleBackupAction(HistoryBackupAction action) async {
    switch (action) {
      case HistoryBackupAction.exportJson:
        final jsonText = const JsonEncoder.withIndent(
          '  ',
        ).convert(ChatHistory(activeId: _activeId, sessions: _sessions).toExportJson());
        unawaited(Clipboard.setData(ClipboardData(text: jsonText)));
        final saved = await _tryWriteBackupFile(
          'auracard-backup-${DateTime.now().millisecondsSinceEpoch}.json',
          jsonText,
        );
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(
              content: Text(
                saved == null
                    ? '已复制完整 JSON 备份到剪贴板'
                    : '已复制 JSON 备份并保存到 $saved',
              ),
              behavior: SnackBarBehavior.floating,
            ),
          );
        }
      case HistoryBackupAction.exportMarkdown:
        final md = ChatHistory(
          activeId: _activeId,
          sessions: _sessions,
        ).toMarkdown();
        unawaited(Clipboard.setData(ClipboardData(text: md)));
        final saved = await _tryWriteBackupFile(
          'auracard-export-${DateTime.now().millisecondsSinceEpoch}.md',
          md,
        );
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(
              content: Text(
                saved == null
                    ? '已复制 Markdown 导出内容到剪贴板'
                    : '已复制 Markdown 并保存到 $saved',
              ),
              behavior: SnackBarBehavior.floating,
            ),
          );
        }
      case HistoryBackupAction.importJson:
        await _importBackup();
    }
  }

  Future<String?> _tryWriteBackupFile(String fileName, String content) async {
    if (kIsWeb || widget.sessionStore != null) return null;
    try {
      final dir = await getApplicationDocumentsDirectory();
      final file = File.fromUri(dir.uri.resolve(fileName));
      await file.writeAsString(content, flush: true);
      return file.path;
    } catch (_) {
      return null;
    }
  }

  Future<void> _importBackup() async {
    try {
      String? raw;
      if (widget.pickBackupJson case final picker?) {
        raw = await picker();
      } else {
        final file = await openFile(
          acceptedTypeGroups: const [
            XTypeGroup(label: 'JSON 备份文件', extensions: ['json']),
          ],
        );
        if (file == null) return;
        raw = utf8.decode(await file.readAsBytes(), allowMalformed: true);
      }
      if (!mounted || raw == null || raw.trim().isEmpty) return;
      final imported = ChatHistory.fromBackupJson(jsonDecode(raw));
      if (imported.sessions.isEmpty) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('备份文件中没有可导入的会话。')),
        );
        return;
      }
      var nextId = _sessions.fold(0, (maxId, s) => math.max(maxId, s.id));
      final merged = <ChatSession>[
        for (final s in imported.sessions)
          ChatSession(++nextId, s.messages, customTitle: s.customTitle),
      ];
      setState(() {
        _sessions.insertAll(0, merged);
        if (_messages.isEmpty) {
          _applySession(merged.first);
        }
      });
      await _saveHistory();
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('已导入 ${merged.length} 个历史会话'),
            behavior: SnackBarBehavior.floating,
          ),
        );
      }
    } catch (_) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('导入失败，请确认选择的是有效的 AuraCard JSON 备份。')),
        );
      }
    }
  }

  void _renameSession(int id, String title) {
    final index = _sessions.indexWhere((session) => session.id == id);
    if (index < 0) return;
    final session = _sessions[index];
    setState(
      () => _sessions[index] = ChatSession(
        id,
        session.messages,
        customTitle: title,
      ),
    );
    unawaited(_saveHistory());
  }

  void _deleteSession(int id) {
    setState(() {
      _sessions.removeWhere((session) => session.id == id);
      if (_activeId == id) {
        _replyTimer?.cancel();
        _cancelRequest();
        _generating = false;
        _awaitingCard = false;
        _draftCards.clear();
        _draftCardOffsets.clear();
        _draft.value = '';
        _draftReasoning.value = '';
        _input.clear();
        _applySession(null);
      }
    });
    unawaited(_saveHistory());
  }

  @override
  Widget build(BuildContext context) {
    final motion = MediaQuery.disableAnimationsOf(context)
        ? Duration.zero
        : const Duration(milliseconds: 230);
    if (_restoring || _restoreFailed) {
      return Scaffold(
        body: Center(
          child: _restoreFailed
              ? Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    const Text('无法读取本地会话'),
                    TextButton(
                      onPressed: () {
                        setState(() {
                          _restoring = true;
                          _restoreFailed = false;
                        });
                        unawaited(_restoreSession());
                      },
                      child: const Text('重试'),
                    ),
                  ],
                )
              : const CircularProgressIndicator(semanticsLabel: '正在恢复会话'),
        ),
      );
    }
    return Scaffold(
      body: SafeArea(
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 1040),
            child: Column(
              children: [
                _buildHeader(),
                if (_saveFailed)
                  MaterialBanner(
                    content: const Text('本地会话保存失败'),
                    actions: [
                      TextButton(
                        onPressed: _saveHistory,
                        child: const Text('重试'),
                      ),
                    ],
                  ),
                Expanded(
                  child: _messages.isEmpty
                      ? _buildWelcome()
                      : _buildTimeline(motion),
                ),
                ComposerBar(
                  motion: motion,
                  input: _input,
                  inputFocus: _inputFocus,
                  sendGlint: _sendGlint,
                  activeModelName: _models.active?.name ?? '本地演示',
                  hasActiveModel: _models.active != null,
                  webSearch: _webSearch,
                  generating: _generating,
                  pendingImages: _pendingImages,
                  pendingFiles: _pendingFiles,
                  onShowModelPicker: _showModelPicker,
                  onToggleWebSearch: _toggleWebSearch,
                  onPickAttachment: _pickAttachmentChoice,
                  onRemoveImage: (i) =>
                      setState(() => _pendingImages.removeAt(i)),
                  onRemoveFile: (i) =>
                      setState(() => _pendingFiles.removeAt(i)),
                  onSend: () => _send(_input.text),
                  onStop: () => _finishReply(stopped: true),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildHeader() {
    final colors = Theme.of(context).colorScheme;
    return LayoutBuilder(
      builder: (context, constraints) {
        final compact = constraints.maxWidth < 420;
        return Padding(
          padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 14),
          child: Row(
            children: [
              if (constraints.maxWidth >= 350) ...[
                CustomPaint(
                  size: const Size(22, 22),
                  painter: AuraMarkPainter(
                    primary: colors.primary,
                    ink: colors.onSurface,
                    surface: colors.surface,
                  ),
                ),
                const SizedBox(width: 9),
              ],
              Expanded(
                child: Text(
                  'AuraCard',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    color: colors.onSurface,
                    fontSize: 18,
                    fontWeight: FontWeight.w700,
                    letterSpacing: -0.4,
                  ),
                ),
              ),
              if (constraints.maxWidth >= 520)
                Text(
                  _models.active?.name ?? '本地演示',
                  style: TextStyle(
                    color: colors.onSurfaceVariant,
                    fontSize: 11,
                  ),
                ),
              IconButton(
                tooltip: '模型设置',
                icon: const Icon(Icons.tune_rounded, size: 20),
                onPressed: _showModels,
              ),
              IconButton(
                tooltip: '会话历史',
                onPressed: _showHistory,
                icon: const Icon(Icons.history_rounded, size: 21),
              ),
              PopupMenuButton<ThemeMode>(
                tooltip: '外观',
                initialValue: widget.mode,
                onSelected: widget.onModeChanged,
                icon: Icon(switch (widget.mode) {
                  ThemeMode.system => Icons.brightness_auto_outlined,
                  ThemeMode.light => Icons.light_mode_outlined,
                  ThemeMode.dark => Icons.dark_mode_outlined,
                }, size: 19),
                itemBuilder: (context) => const [
                  PopupMenuItem(value: ThemeMode.system, child: Text('跟随系统')),
                  PopupMenuItem(value: ThemeMode.light, child: Text('浅色')),
                  PopupMenuItem(value: ThemeMode.dark, child: Text('深色')),
                ],
              ),
              if (compact)
                IconButton(
                  tooltip: '新对话',
                  onPressed: _activeId == null
                      ? null
                      : () => _openSession(null),
                  icon: const Icon(Icons.add_rounded, size: 22),
                )
              else
                TextButton.icon(
                  onPressed: _activeId == null
                      ? null
                      : () => _openSession(null),
                  icon: const Icon(Icons.add, size: 18),
                  label: const Text('新对话'),
                ),
            ],
          ),
        );
      },
    );
  }

  Widget _buildWelcome() {
    final colors = Theme.of(context).colorScheme;
    return LayoutBuilder(
      builder: (context, constraints) {
        final wide = constraints.maxWidth >= 600;
        final bottomSpace = math.min(64.0, constraints.maxHeight * 0.10);
        return SingleChildScrollView(
          key: const ValueKey('welcome'),
          padding: EdgeInsets.fromLTRB(20, 16, 20, 16 + bottomSpace),
          child: Center(
            child: ConstrainedBox(
              constraints: BoxConstraints(
                maxWidth: 740,
                minHeight: math.max(
                  0,
                  constraints.maxHeight - 32 - bottomSpace,
                ),
              ),
              child: SizedBox(
                width: double.infinity,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    Text(
                      '今天想聊点什么？',
                      style: TextStyle(
                        color: colors.onSurface,
                        fontSize: wide
                            ? 56
                            : (constraints.maxWidth < 350 ? 32 : 39),
                        fontWeight: FontWeight.w500,
                        letterSpacing: wide ? -1.2 : -0.7,
                        height: 1.18,
                      ),
                    ),
                    const SizedBox(height: 13),
                    Text(
                      '从一个问题，或一点灵感开始。',
                      style: TextStyle(
                        color: colors.onSurfaceVariant,
                        fontSize: 15,
                        height: 1.55,
                      ),
                    ),
                    SizedBox(
                      height: constraints.maxHeight < 440
                          ? 16
                          : (wide ? 24 : 18),
                    ),
                    AuraHeroShowcase(
                      height: math.min(
                        wide ? 210.0 : 184.0,
                        math.max(128.0, constraints.maxHeight * 0.40),
                      ),
                      loop: widget.loopHero,
                      onSelectPrompt: _send,
                    ),
                    const SizedBox(height: 9),
                    Wrap(
                      spacing: 12,
                      children: [
                        for (final (icon, label, prompt) in _prompts)
                          PromptButton(
                            icon: icon,
                            label: label,
                            onPressed: () => _send(prompt),
                          ),
                      ],
                    ),
                  ],
                ),
              ),
            ),
          ),
        );
      },
    );
  }

  Widget _buildTimeline(Duration motion) {
    return LayoutBuilder(
      key: ValueKey(_activeId),
      builder: (context, constraints) {
        final narrow = constraints.maxWidth < 600;
        final gutter = math.max(20.0, (constraints.maxWidth - 740) / 2);
        return Stack(
          children: [
            Positioned.fill(
              child: NotificationListener<ScrollMetricsNotification>(
                onNotification: (notification) {
                  if (notification.depth == 0 &&
                      _followLatest &&
                      (_generating || _inputFocus.hasFocus)) {
                    _scrollToLatest();
                  }
                  return false;
                },
                child: NotificationListener<ScrollNotification>(
                  onNotification: (notification) {
                    if (notification.depth != 0) return false;
                    if (notification is UserScrollNotification &&
                        notification.direction == ScrollDirection.forward) {
                      _setFollowing(false);
                    } else if (notification is ScrollUpdateNotification) {
                      final delta = notification.scrollDelta ?? 0;
                      if (delta < -0.5) {
                        _setFollowing(false);
                      } else if (delta > 0.5 &&
                          notification.metrics.extentAfter < 24) {
                        _setFollowing(true);
                      }
                    } else if (notification is ScrollEndNotification) {
                      _setFollowing(notification.metrics.extentAfter < 24);
                    }
                    return false;
                  },
                  child: SelectionArea(
                    child: ListView.builder(
                      controller: _scroll,
                      keyboardDismissBehavior:
                          ScrollViewKeyboardDismissBehavior.onDrag,
                      padding: EdgeInsets.fromLTRB(gutter, 22, gutter, 22),
                      itemCount: _messages.length + (_generating ? 1 : 0),
                      itemBuilder: (context, index) =>
                          _timelineMessage(index, narrow, motion),
                    ),
                  ),
                ),
              ),
            ),
            const Positioned(
              left: 0,
              right: 0,
              top: 0,
              child: TimelineFade(top: true),
            ),
            const Positioned(
              left: 0,
              right: 0,
              bottom: 0,
              child: TimelineFade(top: false),
            ),
            if (_showLatest)
              Positioned(
                right: gutter,
                bottom: 8,
                child: IconButton.filledTonal(
                  tooltip: '回到最新消息',
                  onPressed: _returnToLatest,
                  icon: const Icon(Icons.arrow_downward_rounded),
                ),
              ),
          ],
        );
      },
    );
  }

  Widget _timelineMessage(int index, bool narrow, Duration motion) {
    final entrance = _enteredMessages.add(index) ? motion : Duration.zero;
    if (index == _messages.length) {
      return MessageEntrance(
        key: ValueKey(index),
        duration: entrance,
        child: ListenableBuilder(
          listenable: Listenable.merge([_draft, _draftReasoning]),
          builder: (context, _) => AssistantMessageBubble(
            text: _draft.value,
            reasoning: _draftReasoning.value,
            narrow: narrow,
            streaming: true,
            waitingCard: _awaitingCard,
            cardBlocks: [
              for (final (position, card) in _draftCards.indexed)
                (
                  offset: _draftCardOffsets[position],
                  child: MessageEntrance(
                    key: ValueKey(position),
                    duration: motion,
                    spring: true,
                    child: CardView(
                      card: card,
                      onChanged: null,
                      onAction: (_, _) {},
                      canSend: false,
                    ),
                  ),
                ),
            ],
          ),
        ),
      );
    }
    final message = _messages[index];
    final cardMotion = message.cards.isNotEmpty && _enteredCards.add(index)
        ? motion
        : Duration.zero;
    return MessageEntrance(
      key: ValueKey(index),
      duration: entrance,
      child: message.fromUser
          ? UserMessageBubble(
              message.text,
              images: message.images,
              files: message.files,
              onDelete: _generating ? null : () => _deleteMessage(index),
            )
          : AssistantMessageBubble(
              text: message.text,
              reasoning: message.reasoning,
              cards: message.cards,
              narrow: narrow,
              stopped: message.stopped,
              notice: message.notice,
              onRegenerate: _generating ||
                      !_messages.take(index).any((m) => m.fromUser)
                  ? null
                  : () => _regenerateMessage(index),
              onDelete: _generating ? null : () => _deleteMessage(index),
              cardBlocks: [
                for (final (position, card) in message.cards.indexed)
                  (
                    offset: position < message.cardOffsets.length
                        ? message.cardOffsets[position]
                        : message.text.length,
                    child: MessageEntrance(
                      duration: cardMotion,
                      spring: true,
                      child: CardView(
                        card: card,
                        onChanged: (data) => _updateCard(index, position, data),
                        onAction: (prompt, demo) =>
                            _send(prompt, followUp: demo),
                        canSend: !_generating,
                      ),
                    ),
                  ),
              ],
            ),
    );
  }
}

ChecklistData? _demoChecklist(String prompt) {
  if (!prompt.contains('清单') && !prompt.contains('待办')) return null;
  if (prompt.contains('徒步') || prompt.contains('爬山')) {
    return const ChecklistData('周末徒步装备', [
      '确认路线和返程时间',
      '查看天气并下载离线地图',
      '准备饮用水和补给',
      '带上薄外套和简易急救包',
    ]);
  }
  if (prompt.contains('旅行') || prompt.contains('出差')) {
    return const ChecklistData('出发前准备', [
      '确认交通和住宿信息',
      '整理证件及随身物品',
      '给手机和充电宝充电',
      '检查目的地天气',
    ]);
  }
  return const ChecklistData('待办起步', [
    '写下要完成的目标',
    '把目标拆成几件小事',
    '选一件今天就能做的事',
    '为剩下的事安排时间',
  ]);
}

String _demoReply(String prompt) {
  if (prompt.contains('天气') || prompt.contains('下雨')) {
    return '下雨前觉得闷，通常和湿度有关。\n\n'
        '空气里的水汽多了，皮肤上的汗就蒸发得慢。身体少了一条散热途径，即使温度没升高，你也会觉得更热。\n\n'
        '如果那时恰好没什么风，湿热的感觉会更明显。你可以留意一下：风起来之后，往往会先觉得凉快一点。';
  }
  if (prompt.contains('故事') || prompt.contains('书店')) {
    return '深夜十一点四十七分，巷口的书店还亮着一盏灯。\n\n'
        '林夏进去躲雨，随手抽出一本没有书名的小说。第一页写着：“她在十一点四十七分推开书店的门，鞋尖滴着水。”\n\n'
        '她翻到最后一页，那里夹着一张干燥的车票，出发时间是明天。柜台后的老人抬起头：“如果你想换个结局，现在还来得及。”';
  }
  if (prompt.contains('周末') || prompt.contains('灵感')) {
    return '想要一个松弛点的周末，可以只安排一件值得期待的小事。\n\n'
        '试着找一家没去过的早餐店，带上耳机，吃完沿着附近的街随便走走。给自己一个小任务：拍下三个平时会忽略的颜色。\n\n'
        '如果更想待在家，就挑一部一直想看的电影，把手机留在另一个房间，给自己留一个完整的晚上。';
  }
  return '我们从「$prompt」聊起吧。\n\n'
      '我想先听听它怎么来到你脑子里的。是今天发生了什么，让你突然想到它，还是你已经琢磨了一阵？\n\n'
      '从一个具体的小细节说起就好。';
}
