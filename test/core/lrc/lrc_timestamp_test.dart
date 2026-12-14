// Copyright (C) 2025 qazedc-abcd
// SPDX-License-Identifier: GPL-3.0-only

import 'package:flutter_test/flutter_test.dart';
import 'package:lyrics_book/core/lrc/lrc_timestamp.dart';

void main() {
  group('LrcTimestampParser.parseLine', () {
    test('两位小数 [mm:ss.xx]', () {
      final content = LrcTimestampParser.parseLine('[00:12.34]歌词');
      expect(content.timestamps, <Duration>[
        const Duration(seconds: 12, milliseconds: 340),
      ]);
      expect(content.text, '歌词');
    });

    test('三位小数 [mm:ss.xxx]', () {
      final content = LrcTimestampParser.parseLine('[01:02.345]text');
      expect(content.timestamps.single.inMilliseconds, 62345);
      expect(content.text, 'text');
    });

    test('冒号小数 [mm:ss:xx]', () {
      final content = LrcTimestampParser.parseLine('[01:02:05]text');
      expect(content.timestamps.single.inMilliseconds, 62050);
    });

    test('1 位小数按 100ms 换算', () {
      final content = LrcTimestampParser.parseLine('[00:01.5]x');
      expect(content.timestamps.single.inMilliseconds, 1500);
    });

    test('无小数 [mm:ss]', () {
      final content = LrcTimestampParser.parseLine('[03:07]x');
      expect(content.timestamps.single.inMilliseconds, 187000);
    });

    test('分钟位最多三位', () {
      final content = LrcTimestampParser.parseLine('[123:45.67]x');
      expect(content.timestamps.single.inMilliseconds, 123 * 60000 + 45670);
    });

    test('同行多时间戳逐条展开且只剥离一次文本', () {
      final content = LrcTimestampParser.parseLine('[00:12.00][01:34.00]同一句歌词');
      expect(content.timestamps, <Duration>[
        const Duration(seconds: 12),
        const Duration(minutes: 1, seconds: 34),
      ]);
      expect(content.text, '同一句歌词');
    });

    test('三个时间戳', () {
      final content = LrcTimestampParser.parseLine('[00:01.00][00:02.00][00:03.00]重复副歌');
      expect(content.timestamps.length, 3);
      expect(content.text, '重复副歌');
    });

    test('元数据标签不会被当成时间戳', () {
      final content = LrcTimestampParser.parseLine('[ti:标题]');
      expect(content.timestamps, isEmpty);
      expect(content.text, '[ti:标题]');
    });

    test('普通歌词行没有时间戳', () {
      final content = LrcTimestampParser.parseLine('作词：某某');
      expect(content.hasTimestamps, isFalse);
      expect(content.text, '作词：某某');
    });

    test('只有时间戳时文本为空', () {
      final content = LrcTimestampParser.parseLine('[00:05.00]');
      expect(content.timestamps, isNotEmpty);
      expect(content.text, '');
    });
  });

  group('LrcTimestampParser.findTags', () {
    test('返回位置与时间', () {
      final tags = LrcTimestampParser.findTags('前缀[00:01.00]后缀');
      expect(tags.single.start, 2);
      expect(tags.single.time, const Duration(seconds: 1));
    });
  });

  group('LrcTimestampParser.format', () {
    test('格式化回 mm:ss.xx', () {
      expect(
        LrcTimestampParser.format(
          const Duration(minutes: 1, seconds: 2, milliseconds: 340),
        ),
        '01:02.34',
      );
    });

    test('负值按 0 处理', () {
      expect(LrcTimestampParser.format(const Duration(seconds: -5)), '00:00.00');
    });
  });
}
