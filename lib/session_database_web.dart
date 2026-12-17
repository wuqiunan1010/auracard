import 'dart:typed_data';

class SessionDatabase {
  const SessionDatabase();
  const SessionDatabase.atPath(String? _);

  Future<String?> read() async => null;

  Future<void> write(String snapshot) async {}

  Future<Map<String, Object?>?> readStructuredHistory() async => null;

  Future<void> writeStructuredHistory(Map<String, Object?> historyJson) async {}

  Future<String> saveAttachment(String fileName, Uint8List bytes) async =>
      fileName;

  Future<Uint8List?> readAttachment(String fileName) async => null;

  Future<void> pruneAttachments(Set<String> keepFileNames) async {}
}
