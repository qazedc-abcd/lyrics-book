// Copyright (C) 2025 qazedc-abcd
// SPDX-License-Identifier: GPL-3.0-only

import 'dart:convert';
import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:lyrics_book/core/lrc/gbk_table.dart';
import 'package:lyrics_book/core/lrc/lrc_decoder.dart';

Uint8List _bytes(String text) => Uint8List.fromList(utf8.encode(text));

Uint8List _utf16(String text, {required bool littleEndian, bool bom = true}) {
  final out = <int>[
    if (bom) ...(littleEndian ? <int>[0xFF, 0xFE] : <int>[0xFE, 0xFF]),
  ];
  for (final unit in text.codeUnits) {
    if (littleEndian) {
      out
        ..add(unit & 0xFF)
        ..add((unit >> 8) & 0xFF);
    } else {
      out
        ..add((unit >> 8) & 0xFF)
        ..add(unit & 0xFF);
    }
  }
  return Uint8List.fromList(out);
}

void main() {
  group('LrcDecoder', () {
    test('UTF-8 无 BOM', () {
      final decoded = LrcDecoder.decode(_bytes('[ti:如果]\n[00:01.00]如果'));
      expect(decoded.encoding, LrcTextEncoding.utf8);
      expect(decoded.hadByteOrderMark, isFalse);
      expect(decoded.text, contains('如果'));
    });

    test('UTF-8 BOM 会被剥离', () {
      final bytes = Uint8List.fromList(<int>[
        0xEF, 0xBB, 0xBF, ...utf8.encode('[ti:标题]'),
      ]);
      final decoded = LrcDecoder.decode(bytes);
      expect(decoded.encoding, LrcTextEncoding.utf8Bom);
      expect(decoded.hadByteOrderMark, isTrue);
      expect(decoded.text, '[ti:标题]');
    });

    test('UTF-16 LE BOM', () {
      final decoded = LrcDecoder.decode(
        _utf16('[00:01.00]日本語', littleEndian: true),
      );
      expect(decoded.encoding, LrcTextEncoding.utf16Le);
      expect(decoded.text, '[00:01.00]日本語');
    });

    test('UTF-16 BE BOM', () {
      final decoded = LrcDecoder.decode(
        _utf16('[00:01.00]日本語', littleEndian: false),
      );
      expect(decoded.encoding, LrcTextEncoding.utf16Be);
      expect(decoded.text, '[00:01.00]日本語');
    });

    test('无 BOM 的 UTF-16 LE 猜对字节序', () {
      final decoded = LrcDecoder.decode(
        _utf16('[ti:song]', littleEndian: true, bom: false),
      );
      expect(decoded.encoding, LrcTextEncoding.utf16Le);
      expect(decoded.text, '[ti:song]');
    });

    test('GBK 编码的中文 LRC 正确还原', () {
      // "[ti:如果]\n[00:01.00]如果我下手太重" 的 GBK 字节
      final bytes = Uint8List.fromList(<int>[
        0x5B, 0x74, 0x69, 0x3A, //
        0xC8, 0xE7, 0xB9, 0xFB, // 如果
        0x5D, 0x0A,
        0x5B, 0x30, 0x30, 0x3A, 0x30, 0x31, 0x2E, 0x30, 0x30, 0x5D,
        0xC8, 0xE7, 0xB9, 0xFB, // 如果
        0xCE, 0xD2, 0xCF, 0xC2, 0xCA, 0xD6, 0xCC, 0xAB, 0xD6, 0xD8, // 我下手太重
      ]);
      final decoded = LrcDecoder.decode(bytes);
      expect(decoded.encoding, LrcTextEncoding.gbk);
      expect(decoded.text, '[ti:如果]\n[00:01.00]如果我下手太重');
      expect(decoded.isLossy, isFalse);
    });

    test('GBK 常见符号区（全角标点）可解码', () {
      // "！" 全角感叹号 GBK = 0xA3 0xA1
      final bytes = Uint8List.fromList(<int>[0xA3, 0xA1]);
      final decoded = LrcDecoder.decode(bytes);
      expect(decoded.encoding, LrcTextEncoding.gbk);
      expect(decoded.text, '！');
    });

    test('非法字节序列回退 Latin-1', () {
      final bytes = Uint8List.fromList(List<int>.filled(16, 0xFF));
      final decoded = LrcDecoder.decode(bytes);
      expect(decoded.encoding, LrcTextEncoding.latin1Fallback);
      expect(decoded.isLossy, isTrue);
    });

    test('空文件不抛异常', () {
      final decoded = LrcDecoder.decode(Uint8List(0));
      expect(decoded.text, isEmpty);
    });

    test('decodeToString 便捷入口', () {
      expect(LrcDecoder.decodeToString(_bytes('abc')), 'abc');
    });

    test('GBK 码表结构完整（126 行 × 191 列）', () {
      // 防止生成脚本被破坏后静默退化。
      expect(gbkTableRows.length, 126);
      for (var i = 0; i < gbkTableRows.length; i++) {
        expect(gbkTableRows[i].length, 191, reason: '首字节 0x${(i + 0x81).toRadixString(16)}');
      }
      final decoded = LrcDecoder.decode(
        Uint8List.fromList(<int>[0xC8, 0xE7]),
      );
      expect(decoded.text, '如');
    });
  });
}
