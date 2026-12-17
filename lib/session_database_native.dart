import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:path_provider/path_provider.dart';
import 'package:sqlite3/sqlite3.dart';

/// Native SQLite persistence for AuraCard sessions, messages, and file attachments.
class SessionDatabase {
  SessionDatabase() : _file = null;
  SessionDatabase.atPath(this._file);

  final String? _file;
  late final _path = _databasePath();

  Future<String> _databasePath() async {
    if (_file case final file?) return file;
    final directory = await getApplicationSupportDirectory();
    await directory.create(recursive: true);
    return directory.uri.resolve('auracard.sqlite').toFilePath();
  }

  Future<Directory> _attachmentsDirectory() async {
    final dbFile = File(await _path);
    final dir = Directory.fromUri(dbFile.parent.uri.resolve('attachments/'));
    if (!await dir.exists()) {
      await dir.create(recursive: true);
    }
    return dir;
  }

  String _safeAttachmentName(String fileName) =>
      fileName.replaceAll(RegExp(r'[^A-Za-z0-9._-]'), '_');

  Future<Database> _database() async {
    final database = sqlite3.open(await _path);
    try {
      database.execute('PRAGMA foreign_keys = ON');
      database.execute(
        'CREATE TABLE IF NOT EXISTS chat_history '
        '(id INTEGER PRIMARY KEY CHECK (id = 1), snapshot TEXT NOT NULL)',
      );
      database.execute(
        'CREATE TABLE IF NOT EXISTS meta '
        '(key TEXT PRIMARY KEY, value TEXT)',
      );
      database.execute(
        'CREATE TABLE IF NOT EXISTS sessions ('
        'id INTEGER PRIMARY KEY, '
        'position INTEGER NOT NULL, '
        'title TEXT, '
        'updated_at INTEGER NOT NULL'
        ')',
      );
      database.execute(
        'CREATE TABLE IF NOT EXISTS messages ('
        'session_id INTEGER NOT NULL, '
        'position INTEGER NOT NULL, '
        'from_user INTEGER NOT NULL, '
        'stopped INTEGER NOT NULL, '
        'text TEXT NOT NULL, '
        'reasoning TEXT, '
        'notice TEXT, '
        'images_json TEXT, '
        'files_json TEXT, '
        'cards_json TEXT, '
        'card_offsets_json TEXT, '
        'PRIMARY KEY (session_id, position), '
        'FOREIGN KEY (session_id) REFERENCES sessions(id) ON DELETE CASCADE'
        ')',
      );
      return database;
    } catch (_) {
      database.close();
      rethrow;
    }
  }

  /// Reads the legacy single-row snapshot JSON if present.
  Future<String?> read() async {
    final database = await _database();
    try {
      final rows = database.select(
        'SELECT snapshot FROM chat_history WHERE id = 1',
      );
      return rows.isEmpty ? null : rows.first['snapshot'] as String;
    } finally {
      database.close();
    }
  }

  /// Writes a raw snapshot JSON string into the legacy single-row table.
  Future<void> write(String snapshot) async {
    final database = await _database();
    try {
      database.execute(
        'INSERT INTO chat_history (id, snapshot) VALUES (1, ?) '
        'ON CONFLICT (id) DO UPDATE SET snapshot = excluded.snapshot',
        [snapshot],
      );
    } finally {
      database.close();
    }
  }

  /// Reads structured session history from relational tables, falling back to
  /// legacy `chat_history` snapshots when upgrading from schema v1.
  Future<Map<String, Object?>?> readStructuredHistory() async {
    final database = await _database();
    try {
      final metaRows = database.select('SELECT key, value FROM meta');
      final meta = {
        for (final row in metaRows)
          row['key'] as String: row['value'] as String?,
      };
      if (meta['schema_version'] == '2') {
        final activeRaw = meta['active_id'];
        final activeId = activeRaw == null ? null : int.tryParse(activeRaw);
        final sessionRows = database.select(
          'SELECT id, title FROM sessions ORDER BY position ASC',
        );
        final sessions = <Map<String, Object?>>[];
        final messageStmt = database.prepare(
          'SELECT from_user, stopped, text, reasoning, notice, '
          'images_json, files_json, cards_json, card_offsets_json '
          'FROM messages WHERE session_id = ? ORDER BY position ASC',
        );
        try {
          for (final sessionRow in sessionRows) {
            final sessionId = sessionRow['id'] as int;
            final messageRows = messageStmt.select([sessionId]);
            final messages = <Map<String, Object?>>[];
            for (final msgRow in messageRows) {
              messages.add({
                'text': msgRow['text'] as String,
                'fromUser': (msgRow['from_user'] as int) != 0,
                'stopped': (msgRow['stopped'] as int) != 0,
                if (msgRow['reasoning'] case final String reasoning)
                  'reasoning': reasoning,
                if (msgRow['notice'] case final String notice) 'notice': notice,
                if (msgRow['images_json'] case final String imagesJson)
                  'images': jsonDecode(imagesJson),
                if (msgRow['files_json'] case final String filesJson)
                  'files': jsonDecode(filesJson),
                if (msgRow['cards_json'] case final String cardsJson)
                  'cards': jsonDecode(cardsJson),
                if (msgRow['card_offsets_json'] case final String offsetsJson)
                  'cardOffsets': jsonDecode(offsetsJson),
              });
            }
            if (messages.isEmpty) continue;
            sessions.add({
              'id': sessionId,
              if (sessionRow['title'] case final String title) 'title': title,
              'messages': messages,
            });
          }
        } finally {
          messageStmt.close();
        }
        return {'activeId': activeId, 'sessions': sessions};
      }

      final legacyRows = database.select(
        'SELECT snapshot FROM chat_history WHERE id = 1',
      );
      if (legacyRows.isEmpty) return null;
      final decoded = jsonDecode(legacyRows.first['snapshot'] as String);
      return decoded is Map<String, Object?> ? decoded : null;
    } finally {
      database.close();
    }
  }

  /// Writes all sessions and messages atomically into relational tables.
  Future<void> writeStructuredHistory(Map<String, Object?> historyJson) async {
    final database = await _database();
    try {
      final nowMs = DateTime.now().millisecondsSinceEpoch;
      final activeId = historyJson['activeId'];
      final sessions = historyJson['sessions'] as List? ?? const [];

      database.execute('BEGIN IMMEDIATE');
      try {
        database.execute(
          'INSERT INTO meta (key, value) VALUES (?, ?) '
          'ON CONFLICT (key) DO UPDATE SET value = excluded.value',
          ['schema_version', '2'],
        );
        if (activeId is int) {
          database.execute(
            'INSERT INTO meta (key, value) VALUES (?, ?) '
            'ON CONFLICT (key) DO UPDATE SET value = excluded.value',
            ['active_id', activeId.toString()],
          );
        } else {
          database.execute('DELETE FROM meta WHERE key = ?', ['active_id']);
        }

        database.execute('DELETE FROM messages');
        database.execute('DELETE FROM sessions');

        final sessionStmt = database.prepare(
          'INSERT INTO sessions (id, position, title, updated_at) '
          'VALUES (?, ?, ?, ?)',
        );
        final messageStmt = database.prepare(
          'INSERT INTO messages ('
          'session_id, position, from_user, stopped, text, reasoning, notice, '
          'images_json, files_json, cards_json, card_offsets_json'
          ') VALUES (?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?)',
        );
        try {
          for (var sIdx = 0; sIdx < sessions.length; sIdx++) {
            final session = sessions[sIdx] as Map<String, Object?>;
            final sessionId = session['id'] as int;
            final title = session['title'] as String?;
            sessionStmt.execute([sessionId, sIdx, title, nowMs]);

            final messages = session['messages'] as List? ?? const [];
            for (var mIdx = 0; mIdx < messages.length; mIdx++) {
              final msg = messages[mIdx] as Map<String, Object?>;
              messageStmt.execute([
                sessionId,
                mIdx,
                (msg['fromUser'] as bool? ?? false) ? 1 : 0,
                (msg['stopped'] as bool? ?? false) ? 1 : 0,
                msg['text'] as String? ?? '',
                msg['reasoning'] as String?,
                msg['notice'] as String?,
                msg['images'] != null ? jsonEncode(msg['images']) : null,
                msg['files'] != null ? jsonEncode(msg['files']) : null,
                msg['cards'] != null ? jsonEncode(msg['cards']) : null,
                msg['cardOffsets'] != null
                    ? jsonEncode(msg['cardOffsets'])
                    : null,
              ]);
            }
          }
        } finally {
          messageStmt.close();
          sessionStmt.close();
        }

        database.execute('DELETE FROM chat_history');
        database.execute('COMMIT');
      } catch (_) {
        database.execute('ROLLBACK');
        rethrow;
      }
    } finally {
      database.close();
    }
  }

  /// Stores binary image attachment bytes in the sibling `attachments/` folder.
  Future<String> saveAttachment(String fileName, Uint8List bytes) async {
    final safeName = _safeAttachmentName(fileName);
    final dir = await _attachmentsDirectory();
    final file = File.fromUri(dir.uri.resolve(safeName));
    if (!await file.exists()) {
      await file.writeAsBytes(bytes, flush: true);
    }
    return safeName;
  }

  /// Reads a stored attachment's bytes, or `null` if missing.
  Future<Uint8List?> readAttachment(String fileName) async {
    final safeName = _safeAttachmentName(fileName);
    final dir = await _attachmentsDirectory();
    final file = File.fromUri(dir.uri.resolve(safeName));
    if (!await file.exists()) return null;
    return file.readAsBytes();
  }

  /// Deletes any attachment files no longer referenced by saved sessions.
  Future<void> pruneAttachments(Set<String> keepFileNames) async {
    final safeKeep = keepFileNames.map(_safeAttachmentName).toSet();
    final dbFile = File(await _path);
    final dir = Directory.fromUri(dbFile.parent.uri.resolve('attachments/'));
    if (!await dir.exists()) return;
    await for (final entity in dir.list()) {
      if (entity is! File) continue;
      final name = entity.uri.pathSegments.last;
      if (!safeKeep.contains(name)) {
        try {
          await entity.delete();
        } catch (_) {}
      }
    }
  }
}
