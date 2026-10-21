import 'package:dj_dev_spinplayer/core/audio/queue_reorder.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  group('detectSingleQueueMove', () {
    test('detects moving the first track to the end', () {
      final move = detectSingleQueueMove(
        const ['a', 'b', 'c', 'd'],
        const ['b', 'c', 'd', 'a'],
      );

      expect(move?.from, 0);
      expect(move?.to, 3);
    });

    test('detects moving the last track to the beginning', () {
      final move = detectSingleQueueMove(
        const ['a', 'b', 'c', 'd'],
        const ['d', 'a', 'b', 'c'],
      );

      expect(move?.from, 3);
      expect(move?.to, 0);
    });

    test('returns null when more than one move is required', () {
      final move = detectSingleQueueMove(
        const ['a', 'b', 'c', 'd'],
        const ['b', 'a', 'd', 'c'],
      );

      expect(move, isNull);
    });

    test('returns null when the order did not change', () {
      final move = detectSingleQueueMove(
        const ['a', 'b', 'c'],
        const ['a', 'b', 'c'],
      );

      expect(move, isNull);
    });
  });
}
