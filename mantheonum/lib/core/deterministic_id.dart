import 'dart:convert';
import 'dart:math';
import 'dart:typed_data';

import 'package:crypto/crypto.dart';

/// Pure-Dart UUIDv4 and RFC 4122 UUIDv5 (SHA-1) generator.
/// Uses deterministic UUIDv5 for `task_logs` so offline devices never create
/// duplicate log rows for the same `(task_id, log_date)`.
class DeterministicId {
  DeterministicId._();

  /// Fixed app namespace for MANTHEONUM deterministic IDs.
  static const String mantheonumNamespace = '9e4d1f2a-6b3c-4f08-9c5e-2b7a8d4e1f60';

  static final Random _rng = Random.secure();

  static String uuidv4() {
    final bytes = Uint8List.fromList(List.generate(16, (_) => _rng.nextInt(256)));
    bytes[6] = (bytes[6] & 0x0f) | 0x40; // version 4
    bytes[8] = (bytes[8] & 0x3f) | 0x80; // variant RFC 4122
    return _formatUuid(bytes);
  }

  static String uuidv5(String namespaceUuid, String name) {
    final nsBytes = _parseUuid(namespaceUuid);
    final nameBytes = utf8.encode(name);
    final input = Uint8List(nsBytes.length + nameBytes.length)
      ..setRange(0, nsBytes.length, nsBytes)
      ..setRange(nsBytes.length, nsBytes.length + nameBytes.length, nameBytes);

    final digest = sha1.convert(input).bytes;
    final bytes = Uint8List.fromList(digest.sublist(0, 16));
    bytes[6] = (bytes[6] & 0x0f) | 0x50; // version 5
    bytes[8] = (bytes[8] & 0x3f) | 0x80; // variant RFC 4122
    return _formatUuid(bytes);
  }

  /// Deterministic `task_logs.id` from `task_id` + local `log_date`.
  static String taskLogId(String taskId, String logDate) {
    return uuidv5(mantheonumNamespace, 'task_log:$taskId:$logDate');
  }

  static Uint8List _parseUuid(String uuid) {
    final hex = uuid.replaceAll('-', '');
    if (hex.length != 32) {
      throw FormatException('Invalid UUID: $uuid');
    }
    final out = Uint8List(16);
    for (var i = 0; i < 16; i++) {
      out[i] = int.parse(hex.substring(i * 2, i * 2 + 2), radix: 16);
    }
    return out;
  }

  static String _formatUuid(Uint8List b) {
    String h(int start, int end) =>
        b.sublist(start, end).map((e) => e.toRadixString(16).padLeft(2, '0')).join();
    return '${h(0, 4)}-${h(4, 6)}-${h(6, 8)}-${h(8, 10)}-${h(10, 16)}';
  }
}
