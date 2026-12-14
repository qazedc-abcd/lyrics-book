// Copyright (C) 2025 qazedc-abcd
// SPDX-License-Identifier: GPL-3.0-only

import 'dart:convert';
import 'dart:typed_data';

import 'gbk_table.dart';

/// 识别到的文本编码。
enum LrcTextEncoding {
  utf8('UTF-8'),
  utf8Bom('UTF-8 BOM'),
  utf16Le('UTF-16 LE'),
  utf16Be('UTF-16 BE'),
  gbk('GBK'),
  latin1Fallback('Latin-1 (兜底)');

  const LrcTextEncoding(this.label);

  final String label;
}

/// 解码结果，同时保留容错信息供导入报告展示。
class DecodedLrcText {
  DecodedLrcText({
    required this.text,
    required this.encoding,
    this.replacementCount = 0,
    this.hadByteOrderMark = false,
  });

  final String text;
  final LrcTextEncoding encoding;

  /// 无法映射的字节数（GBK 扩展区缺失字符或非法序列）。
  final int replacementCount;

  /// 原文件是否带 BOM（写回文件时应保持）。
  final bool hadByteOrderMark;

  bool get isLossy => replacementCount > 0;
}

/// LRC 文本解码器：UTF-8 / UTF-8 BOM / UTF-16（含无 BOM 猜测）/ GBK 容错。
///
/// 纯 Dart 实现，不依赖任何平台通道，因此在桌面端、Android、iOS 与
/// `flutter test` 环境中的行为完全一致。
class LrcDecoder {
  const LrcDecoder._();

  static const List<int> _utf8Bom = <int>[0xEF, 0xBB, 0xBF];
  static const List<int> _utf16LeBom = <int>[0xFF, 0xFE];
  static const List<int> _utf16BeBom = <int>[0xFE, 0xFF];

  /// 解码字节流。永不抛异常：极端情况下退化为 Latin-1。
  static DecodedLrcText decode(Uint8List bytes) {
    if (bytes.isEmpty) {
      return DecodedLrcText(text: '', encoding: LrcTextEncoding.utf8);
    }

    if (_startsWith(bytes, _utf8Bom)) {
      final body = Uint8List.sublistView(bytes, 3);
      return DecodedLrcText(
        text: _decodeUtf8Lenient(body),
        encoding: LrcTextEncoding.utf8Bom,
        hadByteOrderMark: true,
      );
    }
    if (_startsWith(bytes, _utf16LeBom)) {
      return DecodedLrcText(
        text: _decodeUtf16(Uint8List.sublistView(bytes, 2), littleEndian: true),
        encoding: LrcTextEncoding.utf16Le,
        hadByteOrderMark: true,
      );
    }
    if (_startsWith(bytes, _utf16BeBom)) {
      return DecodedLrcText(
        text: _decodeUtf16(Uint8List.sublistView(bytes, 2), littleEndian: false),
        encoding: LrcTextEncoding.utf16Be,
        hadByteOrderMark: true,
      );
    }

    // 无 BOM 的 UTF-16：文本文件中存在大量 0x00 字节。
    final guessedUtf16 = _guessBomlessUtf16(bytes);
    if (guessedUtf16 != null) {
      return DecodedLrcText(
        text: _decodeUtf16(
          guessedUtf16.$2,
          littleEndian: guessedUtf16.$1,
        ),
        encoding: guessedUtf16.$1
            ? LrcTextEncoding.utf16Le
            : LrcTextEncoding.utf16Be,
      );
    }

    try {
      return DecodedLrcText(
        text: utf8.decode(bytes, allowMalformed: false),
        encoding: LrcTextEncoding.utf8,
      );
    } on FormatException {
      // 不是合法 UTF-8，尝试 GBK（163MusicLyrics 在中文 Windows 下常见）。
    }

    final gbk = decodeGbk(bytes);
    if (gbk != null) {
      return DecodedLrcText(
        text: gbk.text,
        encoding: LrcTextEncoding.gbk,
        replacementCount: gbk.replacementCount,
      );
    }

    return DecodedLrcText(
      text: _decodeLatin1(bytes),
      encoding: LrcTextEncoding.latin1Fallback,
      replacementCount: bytes.length,
    );
  }

  /// 便捷入口：直接解码文件内容。
  static String decodeToString(Uint8List bytes) => decode(bytes).text;

  static String _decodeUtf8Lenient(Uint8List bytes) =>
      utf8.decode(bytes, allowMalformed: true);

  static String _decodeLatin1(Uint8List bytes) {
    final buffer = StringBuffer();
    for (final byte in bytes) {
      buffer.writeCharCode(byte);
    }
    return buffer.toString();
  }

  static String _decodeUtf16(Uint8List bytes, {required bool littleEndian}) {
    final units = <int>[];
    final usable = bytes.length - (bytes.length.isOdd ? 1 : 0);
    for (var i = 0; i < usable; i += 2) {
      final a = bytes[i];
      final b = bytes[i + 1];
      units.add(littleEndian ? (a | (b << 8)) : ((a << 8) | b));
    }
    return String.fromCharCodes(units);
  }

  /// 猜测无 BOM 的 UTF-16 字节序；不像 UTF-16 时返回 null。
  ///
  /// 返回 `(littleEndian, body)`。
  static (bool, Uint8List)? _guessBomlessUtf16(Uint8List bytes) {
    if (bytes.length < 4) return null;
    final sample = bytes.length > 2000 ? 2000 : bytes.length;
    var evenZeros = 0;
    var oddZeros = 0;
    for (var i = 0; i < sample; i++) {
      if (bytes[i] == 0) {
        if (i.isEven) {
          evenZeros++;
        } else {
          oddZeros++;
        }
      }
    }
    final sampled = sample ~/ 2;
    if (sampled == 0) return null;
    // ASCII 为主的 UTF-16LE：奇数位大量为 0；UTF-16BE 则偶数位大量为 0。
    if (oddZeros / sampled > 0.3 && evenZeros / sampled < 0.1) {
      return (true, bytes);
    }
    if (evenZeros / sampled > 0.3 && oddZeros / sampled < 0.1) {
      return (false, bytes);
    }
    return null;
  }

  static bool _startsWith(Uint8List bytes, List<int> prefix) {
    if (bytes.length < prefix.length) return false;
    for (var i = 0; i < prefix.length; i++) {
      if (bytes[i] != prefix[i]) return false;
    }
    return true;
  }

  /// GBK 解码。当无效字节占比过高（> 20%）时返回 null，交由 Latin-1 兜底。
  static GbkDecodeResult? decodeGbk(Uint8List bytes) {
    final buffer = StringBuffer();
    var invalid = 0;
    var total = 0;
    var i = 0;
    while (i < bytes.length) {
      final high = bytes[i];
      total++;
      if (high < 0x80) {
        buffer.writeCharCode(high);
        i++;
        continue;
      }
      if (i + 1 < bytes.length) {
        final low = bytes[i + 1];
        final codeUnit = _gbkCodeUnit(high, low);
        if (codeUnit != null) {
          buffer.writeCharCode(codeUnit);
          i += 2;
          continue;
        }
      }
      invalid++;
      buffer.write('?');
      i++;
    }
    if (total > 0 && invalid / total > 0.2) return null;
    return GbkDecodeResult(text: buffer.toString(), replacementCount: invalid);
  }

  static int? _gbkCodeUnit(int high, int low) {
    if (high < 0x81 || high > 0xFE) return null;
    if (low < 0x40 || low > 0xFE || low == 0x7F) return null;
    final row = gbkTableRows[high - 0x81];
    final unit = row.codeUnitAt(low - 0x40);
    return unit == 0 ? null : unit;
  }
}

/// GBK 解码结果。
class GbkDecodeResult {
  const GbkDecodeResult({required this.text, required this.replacementCount});

  final String text;
  final int replacementCount;
}
