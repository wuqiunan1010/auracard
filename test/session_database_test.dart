import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:auracard/chat_session.dart';
import 'package:auracard/session_database_native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences_platform_interface/in_memory_shared_preferences_async.dart';
import 'package:shared_preferences_platform_interface/shared_preferences_async_platform_interface.dart';

void main() {
  setUp(() {
    SharedPreferencesAsyncPlatform.instance =
        InMemorySharedPreferencesAsync.empty();
  });

  test(
    'native database retains and replaces a snapshot after reopening',
    () async {
      final folder = await Directory.systemTemp.createTemp('auracard-db-test-');
      final file = File.fromUri(folder.uri.resolve('chat.sqlite'));
      try {
        final first = SessionDatabase.atPath(file.path);
        expect(await first.read(), isNull);
        await first.write('{"activeId":1,"sessions":[{"id":1}]}');
        final reopened = SessionDatabase.atPath(file.path);
        expect(await reopened.read(), '{"activeId":1,"sessions":[{"id":1}]}');
        await reopened.write('{"activeId":null,"sessions":[]}');
        expect(await first.read(), '{"activeId":null,"sessions":[]}');
      } finally {
        if (await file.exists()) await file.delete();
        await folder.delete(recursive: true);
      }
    },
  );

  test(
    'relational store migrates legacy snapshot, externalizes images, and prunes deleted attachments',
    () async {
      final folder = await Directory.systemTemp.createTemp(
        'auracard-rel-test-',
      );
      final dbFile = File.fromUri(folder.uri.resolve('chat.sqlite'));
      try {
        const legacyImageBytes = [137, 80, 78, 71, 13, 10, 26, 10];
        final legacyImageB64 = base64Encode(legacyImageBytes);
        final legacyDb = SessionDatabase.atPath(dbFile.path);
        await legacyDb.write(
          jsonEncode({
            'activeId': 1,
            'sessions': [
              {
                'id': 1,
                'title': '旧图片会话',
                'messages': [
                  {
                    'text': '看看这张图',
                    'fromUser': true,
                    'stopped': false,
                    'images': [
                      {'mimeType': 'image/png', 'data': legacyImageB64},
                    ],
                  },
                ],
              },
            ],
          }),
        );

        final store = ChatSessionStore.atPath(dbFile.path);
        final migrated = await store.load();
        expect(migrated.activeId, 1);
        expect(migrated.sessions.single.customTitle, '旧图片会话');
        expect(migrated.sessions.single.messages.single.images.single.bytes,
            Uint8List.fromList(legacyImageBytes));

        // Legacy table was cleared once relational migration committed.
        expect(await SessionDatabase.atPath(dbFile.path).read(), isNull);

        // External attachment file was written on disk next to SQLite DB.
        final attachmentsDir = Directory.fromUri(
          folder.uri.resolve('attachments/'),
        );
        expect(await attachmentsDir.exists(), isTrue);
        final savedFiles = await attachmentsDir.list().toList();
        expect(savedFiles, hasLength(1));

        // Deleting the image message and saving prunes orphan attachment files.
        await store.save(
          ChatHistory(
            activeId: 2,
            sessions: [
              ChatSession(2, const [
                ChatMessage(
                  '附带文件',
                  fromUser: true,
                  reasoning: null,
                  files: [
                    ChatAttachment(
                      name: 'main.dart',
                      textContent: 'void main() {}',
                      sizeBytes: 14,
                    ),
                  ],
                ),
                ChatMessage('完成总结', reasoning: '先检查入口函数。'),
              ]),
            ],
          ),
        );
        expect(await attachmentsDir.list().toList(), isEmpty);

        final reloaded = await ChatSessionStore.atPath(dbFile.path).load();
        expect(reloaded.sessions.single.messages.first.files.single.name,
            'main.dart');
        expect(reloaded.sessions.single.messages.last.reasoning, '先检查入口函数。');
      } finally {
        if (await folder.exists()) await folder.delete(recursive: true);
      }
    },
  );
}
