import 'dart:convert';
import 'dart:typed_data';

import 'package:crypto/crypto.dart';

/// Standards-compliant BitTorrent Bencode encoder & decoder.
/// Preserves raw byte-string fidelity and computes exact SHA-1 `info_hash`
/// directly from the raw bencoded `info` dictionary slice.
class Bencode {
  /// Decodes bencoded bytes into Dart primitives:
  /// - `int` for integers (`i...e`)
  /// - `Uint8List` for byte strings (`<len>:<bytes>`)
  /// - `List<dynamic>` for lists (`l...e`)
  /// - `Map<String, dynamic>` for dictionaries (`d...e`)
  static dynamic decode(Uint8List bytes) {
    final cursor = _Cursor(bytes);
    return _decodeValue(cursor);
  }

  /// Decodes a `.torrent` file and also returns the exact SHA-1 hex info_hash
  /// of its raw `info` dictionary bytes.
  static ({Map<String, dynamic> root, String infoHashHex}) decodeTorrent(
    Uint8List bytes,
  ) {
    final cursor = _Cursor(bytes);
    if (cursor.peek() != 0x64 /* 'd' */) {
      throw const FormatException('Invalid .torrent file: expected dictionary');
    }
    cursor.pos++;
    final map = <String, dynamic>{};
    int? infoStart;
    int? infoEnd;

    while (!cursor.eof && cursor.peek() != 0x65 /* 'e' */) {
      final keyBytes = _decodeByteString(cursor);
      final key = utf8.decode(keyBytes, allowMalformed: true);
      final valueStart = cursor.pos;
      final value = _decodeValue(cursor);
      final valueEnd = cursor.pos;
      if (key == 'info') {
        infoStart = valueStart;
        infoEnd = valueEnd;
      }
      map[key] = value;
    }
    if (cursor.eof) {
      throw const FormatException('Unexpected EOF in bencode dictionary');
    }
    cursor.pos++; // consume 'e'

    if (infoStart == null || infoEnd == null) {
      throw const FormatException('Invalid .torrent file: missing info dictionary');
    }
    final infoSlice = Uint8List.sublistView(bytes, infoStart, infoEnd);
    final hash = sha1.convert(infoSlice).toString().toLowerCase();
    return (root: map, infoHashHex: hash);
  }

  /// Encodes Dart values (`int`, `String`, `Uint8List`, `List`, `Map<String, dynamic>`)
  /// into canonical BitTorrent bencode bytes.
  static Uint8List encode(dynamic value) {
    final builder = BytesBuilder(copy: false);
    _encodeInto(value, builder);
    return builder.toBytes();
  }

  static void _encodeInto(dynamic value, BytesBuilder out) {
    if (value is int) {
      out.add(ascii.encode('i${value}e'));
    } else if (value is Uint8List) {
      out.add(ascii.encode('${value.length}:'));
      out.add(value);
    } else if (value is String) {
      final bytes = utf8.encode(value);
      out.add(ascii.encode('${bytes.length}:'));
      out.add(bytes);
    } else if (value is List) {
      out.addByte(0x6c); // 'l'
      for (final item in value) {
        _encodeInto(item, out);
      }
      out.addByte(0x65); // 'e'
    } else if (value is Map) {
      out.addByte(0x64); // 'd'
      final keys = value.keys.map((k) => k.toString()).toList()..sort();
      for (final k in keys) {
        _encodeInto(k, out);
        _encodeInto(value[k], out);
      }
      out.addByte(0x65); // 'e'
    } else {
      throw ArgumentError('Unsupported bencode type: ${value.runtimeType}');
    }
  }

  static dynamic _decodeValue(_Cursor c) {
    if (c.eof) throw const FormatException('Unexpected EOF in bencode');
    final ch = c.peek();
    if (ch == 0x69 /* 'i' */) {
      c.pos++;
      final endIdx = c.indexOf(0x65 /* 'e' */);
      if (endIdx == -1) throw const FormatException('Unterminated bencode int');
      final str = ascii.decode(Uint8List.sublistView(c.data, c.pos, endIdx));
      c.pos = endIdx + 1;
      return int.parse(str);
    }
    if (ch == 0x6c /* 'l' */) {
      c.pos++;
      final list = <dynamic>[];
      while (!c.eof && c.peek() != 0x65) {
        list.add(_decodeValue(c));
      }
      if (c.eof) throw const FormatException('Unterminated bencode list');
      c.pos++;
      return list;
    }
    if (ch == 0x64 /* 'd' */) {
      c.pos++;
      final map = <String, dynamic>{};
      while (!c.eof && c.peek() != 0x65) {
        final keyBytes = _decodeByteString(c);
        final key = utf8.decode(keyBytes, allowMalformed: true);
        map[key] = _decodeValue(c);
      }
      if (c.eof) throw const FormatException('Unterminated bencode dict');
      c.pos++;
      return map;
    }
    if (ch >= 0x30 && ch <= 0x39) {
      return _decodeByteString(c);
    }
    throw FormatException('Unexpected bencode token byte: $ch at ${c.pos}');
  }

  static Uint8List _decodeByteString(_Cursor c) {
    final colon = c.indexOf(0x3a /* ':' */);
    if (colon == -1) {
      throw const FormatException('Missing colon in bencode byte string');
    }
    final lenStr = ascii.decode(Uint8List.sublistView(c.data, c.pos, colon));
    final len = int.parse(lenStr);
    c.pos = colon + 1;
    if (c.pos + len > c.data.length) {
      throw const FormatException('Bencode byte string exceeds input length');
    }
    final slice = Uint8List.sublistView(c.data, c.pos, c.pos + len);
    c.pos += len;
    return Uint8List.fromList(slice);
  }

  static String asString(dynamic val, {String fallback = ''}) {
    if (val is Uint8List) return utf8.decode(val, allowMalformed: true);
    if (val is String) return val;
    return fallback;
  }
}

class _Cursor {
  _Cursor(this.data);
  final Uint8List data;
  int pos = 0;

  bool get eof => pos >= data.length;
  int peek() => data[pos];

  int indexOf(int byte) {
    for (int i = pos; i < data.length; i++) {
      if (data[i] == byte) return i;
    }
    return -1;
  }
}
