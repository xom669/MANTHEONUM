import 'package:flutter_test/flutter_test.dart';
import 'package:mantheonum/core/deterministic_id.dart';
import 'package:mantheonum/core/local_date.dart';
import 'package:mantheonum/core/url_metadata.dart';

void main() {
  group('LocalDate & schedule bounds', () {
    test('rangeEndDate computes start + N - 1', () {
      expect(LocalDate.rangeEndDate('2026-12-22', 7), '2026-12-28');
      expect(LocalDate.rangeEndDate('2026-12-22', 1), '2026-12-22');
    });

    test('isInRange respects once, range, and daily bounds', () {
      expect(LocalDate.isInRange('2026-12-22', '2026-12-22', '2026-12-22'), isTrue);
      expect(LocalDate.isInRange('2026-12-23', '2026-12-22', '2026-12-22'), isFalse);
      expect(LocalDate.isInRange('2026-12-28', '2026-12-22', '2026-12-28'), isTrue);
      expect(LocalDate.isInRange('2026-12-29', '2026-12-22', '2026-12-28'), isFalse);
      // Daily task with null end_date continues indefinitely
      expect(LocalDate.isInRange('2030-01-01', '2026-12-22', null), isTrue);
      expect(LocalDate.isInRange('2026-12-21', '2026-12-22', null), isFalse);
    });

    test('weekDates returns 7 consecutive Mon-Sun dates', () {
      final week = LocalDate.weekDates('2026-12-23'); // Wednesday
      expect(week.length, 7);
      expect(week.first, '2026-12-21');
      expect(week.last, '2026-12-27');
    });
  });

  group('Deterministic UUIDv5 task_logs IDs', () {
    test('same taskId + logDate produces identical UUIDv5 across devices', () {
      final idA = DeterministicId.taskLogId('11111111-1111-4111-8111-111111111111', '2026-12-23');
      final idB = DeterministicId.taskLogId('11111111-1111-4111-8111-111111111111', '2026-12-23');
      final idOtherDay = DeterministicId.taskLogId('11111111-1111-4111-8111-111111111111', '2026-12-24');

      expect(idA, equals(idB));
      expect(idA, isNot(equals(idOtherDay)));
      // RFC 4122 version 5 nibble check
      expect(idA.split('-')[2].startsWith('5'), isTrue);
    });
  });

  group('URL metadata fallback', () {
    test('YouTube and Instagram detection preserve domain and honest preview status', () {
      final yt = UrlMetadata.inspect('https://www.youtube.com/watch?v=abc123');
      expect(yt.source, 'youtube');
      expect(yt.domain, 'youtube.com');

      final ig = UrlMetadata.inspect('https://instagram.com/p/xyz');
      expect(ig.source, 'instagram');
      expect(ig.previewStatus, 'unavailable');
      expect(ig.normalizedUrl, 'https://instagram.com/p/xyz');
    });
  });
}
