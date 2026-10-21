import 'dart:convert';
import 'dart:io';
import 'dart:math' as math;

class ReplayGainReader {
  const ReplayGainReader();

  static final _gainExpression =
      RegExp(r'([-+]?\d+(?:\.\d+)?)\s*dB', caseSensitive: false);

  Future<double?> readTrackGainDb(String path) async {
    final file = File(path);
    if (!await file.exists()) return null;

    final bytes = await file.openRead(0, 256 * 1024).fold<List<int>>(
      <int>[],
      (buffer, chunk) => buffer..addAll(chunk),
    );
    if (bytes.length < 20) return null;
    if (bytes[0] != 0x49 || bytes[1] != 0x44 || bytes[2] != 0x33) return null;

    final version = bytes[3];
    final tagSize = _readSynchsafe(bytes, 6).clamp(0, bytes.length - 10);
    var offset = 10;
    final end = math.min(bytes.length, 10 + tagSize);

    while (offset + 10 <= end) {
      final frameId = latin1.decode(bytes.sublist(offset, offset + 4));
      if (frameId.trim().isEmpty) break;
      final frameSize = version == 4
          ? _readSynchsafe(bytes, offset + 4)
          : _readInt32(bytes, offset + 4);
      final dataStart = offset + 10;
      final dataEnd = math.min(dataStart + frameSize, end);
      if (frameSize <= 0 || dataStart >= dataEnd) break;

      if (frameId == 'TXXX' || frameId == 'COMM') {
        final gain = _readReplayGainFrame(bytes.sublist(dataStart, dataEnd));
        if (gain != null) return gain;
      }

      offset = dataEnd;
    }

    return null;
  }

  double? _readReplayGainFrame(List<int> data) {
    if (data.isEmpty) return null;
    final text = _decodeTextFrame(data);
    final normalized = text.toUpperCase();
    if (!normalized.contains('REPLAYGAIN_TRACK_GAIN') &&
        !normalized.contains('REPLAYGAIN_ALBUM_GAIN')) {
      return null;
    }
    final match = _gainExpression.firstMatch(text);
    return match == null ? null : double.tryParse(match.group(1)!);
  }

  String _decodeTextFrame(List<int> data) {
    final encoding = data.first;
    final payload = data.sublist(1);
    if (encoding == 1 || encoding == 2) return _decodeUtf16(payload);
    if (encoding == 3) return utf8.decode(payload, allowMalformed: true);
    return latin1.decode(payload, allowInvalid: true);
  }

  String _decodeUtf16(List<int> data) {
    if (data.length < 2) return '';
    var bigEndian = false;
    var offset = 0;
    if (data[0] == 0xFE && data[1] == 0xFF) {
      bigEndian = true;
      offset = 2;
    } else if (data[0] == 0xFF && data[1] == 0xFE) {
      offset = 2;
    }

    final units = <int>[];
    for (var i = offset; i + 1 < data.length; i += 2) {
      final unit = bigEndian
          ? (data[i] << 8) | data[i + 1]
          : data[i] | (data[i + 1] << 8);
      if (unit == 0) continue;
      units.add(unit);
    }
    return String.fromCharCodes(units);
  }

  int _readSynchsafe(List<int> bytes, int offset) {
    return ((bytes[offset] & 0x7F) << 21) |
        ((bytes[offset + 1] & 0x7F) << 14) |
        ((bytes[offset + 2] & 0x7F) << 7) |
        (bytes[offset + 3] & 0x7F);
  }

  int _readInt32(List<int> bytes, int offset) {
    return (bytes[offset] << 24) |
        (bytes[offset + 1] << 16) |
        (bytes[offset + 2] << 8) |
        bytes[offset + 3];
  }
}
