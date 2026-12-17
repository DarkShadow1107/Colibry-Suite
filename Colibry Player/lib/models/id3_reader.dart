import 'dart:convert' show Utf8Codec;
import 'dart:io';
import 'dart:typed_data';

class Id3Reader {
  const Id3Reader._();

  static const int _maxTagBytes = 32 * 1024 * 1024;
  static const int _maxFrameBytes = 8 * 1024 * 1024;

  static Map<String, dynamic> read(String filePath) {
    try {
      final file = File(filePath);
      if (!file.existsSync()) return {};
      final raf = file.openSync(mode: FileMode.read);
      try {
        final header = raf.readSync(10);
        if (header.length < 10) return {};
        final tag = String.fromCharCodes(header.sublist(0, 3));
        if (tag != 'ID3') return {};
        final version = header[3];
        final size = _synchsafe(header, 6);
        if (size <= 0 || size > _maxTagBytes) return {};
        return _parseFrames(raf, size, version);
      } finally {
        raf.closeSync();
      }
    } catch (_) {
      return {};
    }
  }

  static Map<String, dynamic> _parseFrames(
    RandomAccessFile raf,
    int size,
    int version,
  ) {
    final result = <String, dynamic>{};
    int pos = 0;
    while (pos + 10 < size) {
      final frameHeader = raf.readSync(10);
      if (frameHeader.length < 10) break;
      final frameId = String.fromCharCodes(frameHeader.sublist(0, 4));
      final frameSize = version >= 4
          ? _synchsafe(frameHeader, 4)
          : (frameHeader[4] << 24 |
                frameHeader[5] << 16 |
                frameHeader[6] << 8 |
                frameHeader[7]);
      if (frameSize <= 0 ||
          frameSize > _maxFrameBytes ||
          frameSize > size - pos) {
        pos += 1;
        raf.setPositionSync(raf.positionSync() - 9);
        continue;
      }
      final frameData = raf.readSync(frameSize);
      if (frameData.length != frameSize) break;
      pos += 10 + frameSize;
      switch (frameId) {
        case 'TIT2':
          final text = _readText(frameData);
          if (text != null) result['title'] = text;
          break;
        case 'TPE1':
          final text = _readText(frameData);
          if (text != null) result['artist'] = text;
          break;
        case 'TALB':
          final text = _readText(frameData);
          if (text != null) result['album'] = text;
          break;
        case 'TLEN':
          if (result['durationMs'] == null) {
            final text = _readText(frameData);
            if (text != null) {
              final ms = int.tryParse(text.trim());
              if (ms != null && ms > 0) result['durationMs'] = ms;
            }
          }
          break;
        case 'APIC':
          final cover = _readPicture(frameData);
          if (cover != null) result['coverData'] = cover;
          break;
      }
    }
    return result;
  }

  static int _synchsafe(List<int> bytes, int offset) {
    int value = 0;
    for (int i = 0; i < 4; i++) {
      value = (value << 7) | (bytes[offset + i] & 0x7F);
    }
    return value;
  }

  static String? _readText(List<int> data) {
    if (data.isEmpty || data.length < 2) return null;
    final encoding = data[0];
    final body = data.sublist(1);
    try {
      if (encoding == 1) {
        return _readUtf16(body, littleEndian: true);
      } else if (encoding == 2) {
        return _readUtf16(body, littleEndian: false);
      } else if (encoding == 3) {
        final nullIdx = body.indexOf(0);
        final end = nullIdx >= 0 ? nullIdx : body.length;
        const Utf8Codec().decode(body.sublist(0, end));
        return Utf8Codec().decode(body.sublist(0, end));
      } else {
        final nullIdx = body.indexOf(0);
        final end = nullIdx >= 0 ? nullIdx : body.length;
        return String.fromCharCodes(body.sublist(0, end));
      }
    } catch (_) {
      return null;
    }
  }

  static String? _readUtf16(List<int> bytes, {required bool littleEndian}) {
    if (bytes.length < 2) return null;
    var offset = 0;
    if (bytes.length >= 2 && bytes[0] == 0xFF && bytes[1] == 0xFE) {
      littleEndian = true;
      offset = 2;
    } else if (bytes.length >= 2 && bytes[0] == 0xFE && bytes[1] == 0xFF) {
      littleEndian = false;
      offset = 2;
    }
    final units = <int>[];
    while (offset + 1 < bytes.length) {
      final unit = littleEndian
          ? bytes[offset] | (bytes[offset + 1] << 8)
          : (bytes[offset] << 8) | bytes[offset + 1];
      offset += 2;
      if (unit == 0) break;
      units.add(unit);
    }
    final value = String.fromCharCodes(units).trim();
    return value.isEmpty ? null : value;
  }

  static Uint8List? _readPicture(List<int> data) {
    if (data.length < 4) return null;
    var offset = 1;
    while (offset < data.length && data[offset] != 0) {
      offset++;
    }
    offset++;
    if (offset >= data.length) return null;
    offset++;
    while (offset < data.length && data[offset] != 0) {
      offset++;
    }
    offset++;
    if (offset >= data.length) return null;
    final img = data.sublist(offset);
    if (img.length < 256) return null;
    return Uint8List.fromList(img);
  }
}
