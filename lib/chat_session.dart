import 'dart:convert';
import 'dart:typed_data';

import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:shared_preferences/shared_preferences.dart';

import 'card_data.dart';
import 'session_database_web.dart'
    if (dart.library.io) 'session_database_native.dart';

/// Persists chat sessions, messages, and externalized media attachments.
class ChatSessionStore {
  ChatSessionStore() : _database = kIsWeb ? null : SessionDatabase();
  ChatSessionStore.atPath(String filePath)
    : _database = kIsWeb ? null : SessionDatabase.atPath(filePath);
  ChatSessionStore.inPreferences() : _database = null;

  static const _key = 'auracard.chat_history.v2';
  static const _legacyKey = 'auracard.active_chat.v1';

  final _preferences = SharedPreferencesAsync();
  final SessionDatabase? _database;
  Future<void> _pendingWrite = Future.value();

  Future<ChatHistory> load() async {
    final database = _database;
    if (database != null) {
      final structured = await database.readStructuredHistory();
      if (structured != null) {
        final history = ChatHistory.fromJson(structured);
        return _hydrateAndMaybeUpgrade(database, history, structured);
      }
      final existing = await database.read();
      if (existing != null) {
        final decoded = jsonDecode(existing);
        final history = ChatHistory.fromJson(decoded);
        final hydrated = await _hydrateHistory(database, history);
        await _write(hydrated);
        return hydrated;
      }
    }

    final snapshot = await _preferences.getString(_key);
    if (snapshot != null) {
      final history = ChatHistory.fromJson(jsonDecode(snapshot));
      if (database != null) await _write(history);
      return history;
    }

    final legacy = await _preferences.getString(_legacyKey);
    if (legacy == null) return const ChatHistory();
    final decoded = jsonDecode(legacy);
    if (decoded is! List) throw const FormatException('Invalid chat session');
    if (decoded.isEmpty) return const ChatHistory();
    final history = ChatHistory(
      activeId: 1,
      sessions: [ChatSession(1, decoded.map(ChatMessage.fromJson).toList())],
    );
    if (database != null) await save(history);
    return history;
  }

  Future<ChatHistory> _hydrateAndMaybeUpgrade(
    SessionDatabase database,
    ChatHistory history,
    Map<String, Object?> raw,
  ) async {
    final hydrated = await _hydrateHistory(database, history);
    final hasInlineImages = hydrated.sessions.any(
      (s) => s.messages.any(
        (m) => m.images.any((img) => img.attachmentName == null && img.hasData),
      ),
    );
    if (hasInlineImages) {
      await _write(hydrated);
    }
    return hydrated;
  }

  Future<ChatHistory> _hydrateHistory(
    SessionDatabase database,
    ChatHistory history,
  ) async {
    final resolvedSessions = <ChatSession>[];
    for (final session in history.sessions) {
      final resolvedMessages = <ChatMessage>[];
      for (final message in session.messages) {
        if (message.images.isEmpty) {
          resolvedMessages.add(message);
          continue;
        }
        final resolvedImages = <ChatImage>[];
        for (final image in message.images) {
          if (image.hasData || image.attachmentName == null) {
            resolvedImages.add(image);
            continue;
          }
          final bytes = await database.readAttachment(image.attachmentName!);
          if (bytes != null && bytes.isNotEmpty) {
            resolvedImages.add(
              ChatImage.fromBytes(
                mimeType: image.mimeType,
                bytes: bytes,
                attachmentName: image.attachmentName,
              ),
            );
          }
        }
        resolvedMessages.add(message.copyWith(images: resolvedImages));
      }
      resolvedSessions.add(
        ChatSession(
          session.id,
          resolvedMessages,
          customTitle: session.customTitle,
        ),
      );
    }
    return ChatHistory(activeId: history.activeId, sessions: resolvedSessions);
  }

  Future<void> save(ChatHistory history) {
    // Keep rapid edits in order and let a new snapshot recover from a failed write.
    final next = _pendingWrite.then<void>(
      (_) => _write(history),
      onError: (Object _, StackTrace _) => _write(history),
    );
    _pendingWrite = next;
    return next;
  }

  Future<void> _write(ChatHistory history) async {
    final database = _database;
    if (database == null) {
      await _preferences.setString(_key, jsonEncode(history.toJson()));
    } else {
      final keepAttachments = <String>{};
      final externalizedSessions = <Map<String, Object?>>[];
      for (final session in history.sessions) {
        final serializedMessages = <Map<String, Object?>>[];
        for (final message in session.messages) {
          final serializedImages = <Map<String, Object?>>[];
          for (final image in message.images) {
            if (!image.hasData) continue;
            final name =
                image.attachmentName ?? _attachmentFileName(image);
            final saved = await database.saveAttachment(name, image.bytes);
            keepAttachments.add(saved);
            serializedImages.add({
              'mimeType': image.mimeType,
              'attachment': saved,
            });
          }
          serializedMessages.add(
            message.toJson(externalizedImages: serializedImages),
          );
        }
        externalizedSessions.add({
          'id': session.id,
          if (session.customTitle != null) 'title': session.customTitle,
          'messages': serializedMessages,
        });
      }
      await database.writeStructuredHistory({
        'activeId': history.activeId,
        'sessions': externalizedSessions,
      });
      await database.pruneAttachments(keepAttachments);
    }
    // A committed snapshot supersedes the old browser/native preference copies.
    try {
      if (database != null) await _preferences.remove(_key);
      await _preferences.remove(_legacyKey);
    } catch (_) {}
  }

  String _attachmentFileName(ChatImage image) {
    final bytes = image.bytes;
    var hash = 0x811c9dc5;
    for (final byte in bytes) {
      hash ^= byte;
      hash = (hash * 0x01000193) & 0xffffffff;
    }
    final ext = switch (image.mimeType.toLowerCase()) {
      'image/png' => 'png',
      'image/webp' => 'webp',
      'image/gif' => 'gif',
      _ => 'jpg',
    };
    return 'img_${hash.toRadixString(16)}_${bytes.length}.$ext';
  }
}

/// Complete collection of persisted sessions and the currently active session ID.
class ChatHistory {
  const ChatHistory({this.activeId, this.sessions = const []});

  factory ChatHistory.fromJson(Object? json) {
    if (json case {
      'activeId': final int? activeId,
      'sessions': final List sessions,
    }) {
      final parsed = <ChatSession>[];
      for (final raw in sessions) {
        if (raw is Map && (raw['messages'] is! List || (raw['messages'] as List).isEmpty)) {
          continue;
        }
        parsed.add(ChatSession.fromJson(raw));
      }
      return ChatHistory(activeId: activeId, sessions: parsed);
    }
    throw const FormatException('Invalid chat history');
  }

  final int? activeId;
  final List<ChatSession> sessions;

  Map<String, Object?> toJson() => {
    'activeId': activeId,
    'sessions': sessions.map((session) => session.toJson()).toList(),
  };

  /// Serializes self-contained JSON (with inline image data) for backup export.
  Map<String, Object?> toExportJson() => {
    'format': 'auracard.backup.v1',
    'exportedAt': DateTime.now().toUtc().toIso8601String(),
    'activeId': activeId,
    'sessions': sessions.map((session) => session.toJson()).toList(),
  };

  /// Parses an imported backup JSON payload and normalizes session IDs if needed.
  factory ChatHistory.fromBackupJson(Object? json) {
    if (json is Map<String, Object?> && json['sessions'] is List) {
      return ChatHistory.fromJson({
        'activeId': json['activeId'] is int ? json['activeId'] : null,
        'sessions': json['sessions'],
      });
    }
    throw const FormatException('备份文件格式无效');
  }

  /// Renders sessions as a readable Markdown transcript.
  String toMarkdown() {
    final buffer = StringBuffer('# AuraCard 对话导出\n\n');
    for (final session in sessions) {
      buffer.writeln('## ${session.title}');
      buffer.writeln();
      for (final msg in session.messages) {
        final role = msg.fromUser ? '用户' : 'AuraCard';
        buffer.writeln('### $role');
        if (msg.files.isNotEmpty) {
          buffer.writeln(
            '附件文件：${msg.files.map((f) => '`${f.name}` (${f.sizeLabel})').join(', ')}',
          );
        }
        if (msg.images.isNotEmpty) {
          buffer.writeln('[包含 ${msg.images.length} 张图片]');
        }
        if (msg.reasoning != null && msg.reasoning!.trim().isNotEmpty) {
          buffer.writeln();
          buffer.writeln('> 思考过程：${msg.reasoning!.trim().replaceAll('\n', ' ')}');
        }
        if (msg.text.trim().isNotEmpty) {
          buffer.writeln();
          buffer.writeln(msg.text.trim());
        }
        for (final card in msg.cards) {
          buffer.writeln();
          buffer.writeln('- [卡片 ${card.type.name}] ${jsonEncode(card.payload)}');
        }
        buffer.writeln();
      }
      buffer.writeln('---');
      buffer.writeln();
    }
    return buffer.toString();
  }
}

class ChatSession {
  const ChatSession(this.id, this.messages, {this.customTitle});

  factory ChatSession.fromJson(Object? json) {
    if (json case {'id': final int id, 'messages': final List messages}
        when messages.isNotEmpty) {
      return ChatSession(
        id,
        messages.map(ChatMessage.fromJson).toList(),
        customTitle: json['title'] as String?,
      );
    }
    throw const FormatException('Invalid saved conversation');
  }

  final int id;
  final List<ChatMessage> messages;
  final String? customTitle;

  String get title {
    if (customTitle != null) return customTitle!;
    final first = messages.first;
    if (first.text.isNotEmpty) return first.text;
    if (first.files.isNotEmpty) return '[文件] ${first.files.first.name}';
    if (first.images.isNotEmpty) return '[图片]';
    return '新对话';
  }

  String get preview {
    final last = messages.last;
    if (last.text.isNotEmpty) return last.text;
    if (last.files.isNotEmpty) return '[文件 × ${last.files.length}]';
    if (last.images.isNotEmpty) return '[图片 × ${last.images.length}]';
    return '';
  }

  String? matchExcerpt(String query) {
    final needle = query.trim().toLowerCase();
    if (needle.isEmpty) return null;
    if (title.toLowerCase().contains(needle)) {
      return preview == title ? '' : preview;
    }
    for (final message in messages) {
      if (_excerpt(message.text, needle) case final hit?) return hit;
      if (message.reasoning case final reasoning?) {
        if (_excerpt(reasoning, needle) case final hit?) return hit;
      }
      for (final file in message.files) {
        if (_excerpt(file.name, needle) case final hit?) return hit;
        if (_excerpt(file.textContent, needle) case final hit?) return hit;
      }
      for (final card in message.cards) {
        for (final text in _cardStrings(card.payload)) {
          if (_excerpt(text, needle) case final hit?) return hit;
        }
      }
    }
    return null;
  }

  static String? _excerpt(String text, String needle) {
    if (text.isEmpty) return null;
    final idx = text.toLowerCase().indexOf(needle);
    if (idx < 0) return null;
    final clean = text.replaceAll(RegExp(r'\s+'), ' ').trim();
    final cleanIdx = clean.toLowerCase().indexOf(needle);
    if (cleanIdx < 0) return clean;
    final start = (cleanIdx - 14).clamp(0, clean.length);
    final end = (cleanIdx + needle.length + 28).clamp(0, clean.length);
    final prefix = start > 0 ? '…' : '';
    final suffix = end < clean.length ? '…' : '';
    return '$prefix${clean.substring(start, end)}$suffix';
  }

  static Iterable<String> _cardStrings(Object? value) sync* {
    if (value is String) {
      if (value.isNotEmpty) yield value;
    } else if (value is List) {
      for (final item in value) {
        yield* _cardStrings(item);
      }
    } else if (value is Map) {
      for (final entry in value.values) {
        yield* _cardStrings(entry);
      }
    }
  }

  Map<String, Object?> toJson() => {
    'id': id,
    if (customTitle != null) 'title': customTitle,
    'messages': messages.map((message) => message.toJson()).toList(),
  };
}

/// Image attached to a user message, with cached raw bytes and optional external filename.
class ChatImage {
  const ChatImage({
    required this.mimeType,
    required String dataBase64,
    this.attachmentName,
  }) : _rawBase64 = dataBase64,
       _rawBytes = null;

  const ChatImage.fromBytes({
    required this.mimeType,
    required Uint8List bytes,
    this.attachmentName,
  }) : _rawBase64 = null,
       _rawBytes = bytes;

  const ChatImage._external({
    required this.mimeType,
    required String this.attachmentName,
  }) : _rawBase64 = null,
       _rawBytes = null;

  factory ChatImage.fromJson(Object? json) {
    if (json case {'mimeType': final String mime, 'data': final String data}
        when mime.startsWith('image/') && data.isNotEmpty) {
      return ChatImage(mimeType: mime, dataBase64: data);
    }
    if (json case {
      'mimeType': final String mime,
      'attachment': final String attachment,
    } when mime.startsWith('image/') && attachment.isNotEmpty) {
      return ChatImage._external(mimeType: mime, attachmentName: attachment);
    }
    throw const FormatException('Invalid chat image');
  }

  static final _decodedCache = Expando<Uint8List>();
  static final _encodedCache = Expando<String>();

  final String mimeType;
  final String? attachmentName;
  final String? _rawBase64;
  final Uint8List? _rawBytes;

  bool get hasData =>
      _rawBytes != null || (_rawBase64 != null && _rawBase64.isNotEmpty);

  Uint8List get bytes =>
      _rawBytes ?? (_decodedCache[this] ??= base64Decode(_rawBase64!));

  String get dataBase64 =>
      _rawBase64 ?? (_encodedCache[this] ??= base64Encode(_rawBytes!));

  String get dataUri => 'data:$mimeType;base64,$dataBase64';

  Map<String, Object?> toJson() => {
    'mimeType': mimeType,
    if (hasData) 'data': dataBase64,
    if (!hasData && attachmentName != null) 'attachment': attachmentName,
  };
}

/// Text, code, or structured document attached to a chat message.
class ChatAttachment {
  const ChatAttachment({
    required this.name,
    required this.textContent,
    required this.sizeBytes,
    this.mimeType,
  });

  factory ChatAttachment.fromJson(Object? json) {
    if (json case {
      'name': final String name,
      'textContent': final String textContent,
      'sizeBytes': final int sizeBytes,
    }) {
      return ChatAttachment(
        name: name,
        textContent: textContent,
        sizeBytes: sizeBytes,
        mimeType: json['mimeType'] as String?,
      );
    }
    throw const FormatException('Invalid chat attachment');
  }

  final String name;
  final String textContent;
  final int sizeBytes;
  final String? mimeType;

  String get sizeLabel {
    if (sizeBytes < 1024) return '$sizeBytes B';
    if (sizeBytes < 1024 * 1024) {
      return '${(sizeBytes / 1024).toStringAsFixed(1)} KB';
    }
    return '${(sizeBytes / (1024 * 1024)).toStringAsFixed(1)} MB';
  }

  Map<String, Object?> toJson() => {
    'name': name,
    'textContent': textContent,
    'sizeBytes': sizeBytes,
    if (mimeType != null) 'mimeType': mimeType,
  };
}

class ChatMessage {
  const ChatMessage(
    this.text, {
    this.fromUser = false,
    this.stopped = false,
    this.reasoning,
    this.images = const [],
    this.files = const [],
    this.cards = const [],
    this.cardOffsets = const [],
    this.notice,
  });

  factory ChatMessage.fromJson(Object? json) {
    if (json case {
      'text': final String text,
      'fromUser': final bool fromUser,
      'stopped': final bool stopped,
    }) {
      final images = json['images'];
      final files = json['files'];
      final cards = json['cards'];
      final legacy = json['checklist'];
      final offsets = json['cardOffsets'];
      return ChatMessage(
        text,
        fromUser: fromUser,
        stopped: stopped,
        reasoning: json['reasoning'] as String?,
        notice: json['notice'] as String?,
        images: [
          if (images is List)
            for (final image in images) ChatImage.fromJson(image),
        ],
        files: [
          if (files is List)
            for (final file in files) ChatAttachment.fromJson(file),
        ],
        cardOffsets: offsets is List
            ? offsets.whereType<int>().toList()
            : const [],
        cards: [
          if (legacy != null)
            ChatCard.checklist(ChecklistData.fromJson(legacy)),
          if (cards is List)
            for (final card in cards) ChatCard.fromJson(card),
        ],
      );
    }
    throw const FormatException('Invalid chat message');
  }

  final String text;
  final bool fromUser;
  final bool stopped;
  final String? reasoning;
  final List<ChatImage> images;
  final List<ChatAttachment> files;
  final List<ChatCard> cards;
  final List<int> cardOffsets;
  final String? notice;

  ChatMessage copyWith({
    String? text,
    bool? fromUser,
    bool? stopped,
    String? reasoning,
    bool clearReasoning = false,
    List<ChatImage>? images,
    List<ChatAttachment>? files,
    List<ChatCard>? cards,
    List<int>? cardOffsets,
    String? notice,
    bool clearNotice = false,
  }) => ChatMessage(
    text ?? this.text,
    fromUser: fromUser ?? this.fromUser,
    stopped: stopped ?? this.stopped,
    reasoning: clearReasoning ? null : (reasoning ?? this.reasoning),
    images: images ?? this.images,
    files: files ?? this.files,
    cards: cards ?? this.cards,
    cardOffsets: cardOffsets ?? this.cardOffsets,
    notice: clearNotice ? null : (notice ?? this.notice),
  );

  Map<String, Object?> toJson({
    List<Map<String, Object?>>? externalizedImages,
  }) => {
    'text': text,
    'fromUser': fromUser,
    'stopped': stopped,
    if (reasoning != null && reasoning!.isNotEmpty) 'reasoning': reasoning,
    if (externalizedImages != null && externalizedImages.isNotEmpty)
      'images': externalizedImages
    else if (externalizedImages == null && images.isNotEmpty)
      'images': images.map((image) => image.toJson()).toList(),
    if (files.isNotEmpty) 'files': files.map((file) => file.toJson()).toList(),
    if (cards.isNotEmpty) 'cards': cards.map((card) => card.toJson()).toList(),
    if (cardOffsets.isNotEmpty) 'cardOffsets': cardOffsets,
    if (notice != null) 'notice': notice,
  };
}
