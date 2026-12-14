// Copyright (C) 2025 qazedc-abcd
// SPDX-License-Identifier: GPL-3.0-only

import 'package:flutter_test/flutter_test.dart';
import 'package:lyrics_book/core/lrc/lrc_metadata.dart';

void main() {
  group('LrcBracketTagParser', () {
    test('解析标准标签', () {
      final tag = LrcBracketTagParser.tryParse('[ti:下等马]')!;
      expect(tag.key, 'ti');
      expect(tag.value, '下等马');
    });

    test('键名转小写并容忍冒号两侧空格', () {
      final tag = LrcBracketTagParser.tryParse('[ offset : -500 ]')!;
      expect(tag.key, 'offset');
      expect(tag.value, '-500');
    });

    test('时间戳行不是标签', () {
      expect(LrcBracketTagParser.tryParse('[00:12.00]歌词'), isNull);
    });

    test('正文行不是标签', () {
      expect(LrcBracketTagParser.tryParse('如果我下手太重'), isNull);
    });

    test('多个标签同行不是单标签行', () {
      expect(LrcBracketTagParser.tryParse('[ti:a][ar:b]'), isNull);
    });
  });

  group('LrcTagSet', () {
    test('累积 ti / ar / al / by', () {
      var set = const LrcTagSet();
      set = set.merge(const LrcBracketTag(key: 'ti', value: '标题'));
      set = set.merge(const LrcBracketTag(key: 'ar', value: '歌手'));
      set = set.merge(const LrcBracketTag(key: 'al', value: '专辑'));
      set = set.merge(const LrcBracketTag(key: 'by', value: '163MusicLyrics'));
      expect(set.title, '标题');
      expect(set.artist, '歌手');
      expect(set.album, '专辑');
      expect(set.by, '163MusicLyrics');
      expect(set.isEmpty, isFalse);
    });

    test('offset 解析为 Duration', () {
      final set = const LrcTagSet().merge(
        const LrcBracketTag(key: 'offset', value: '500'),
      );
      expect(set.offset, const Duration(milliseconds: 500));
    });

    test('非法 offset 被忽略', () {
      final set = const LrcTagSet().merge(
        const LrcBracketTag(key: 'offset', value: 'abc'),
      );
      expect(set.offset, isNull);
    });

    test('未知标签进入 other', () {
      final set = const LrcTagSet().merge(
        const LrcBracketTag(key: 'length', value: '03:21'),
      );
      expect(set.other['length'], '03:21');
    });
  });

  group('LyricMetadataFilter 制作人员行', () {
    final filter = LyricMetadataFilter();

    test('SPEC 3.2 默认关键字全部命中', () {
      const samples = <String>[
        '作词：某某',
        '填词: 某某',
        '词 : 某某',
        '作曲：某某',
        '曲: 某某',
        '编曲：某某',
        '制作人：某某',
        '调教：某某P',
        '调校: 某某',
        '调音：某某',
        '混音：某某',
        '母带：某某',
        '曲绘：某某',
        '绘师：某某',
        '美工：某某',
        'PV：某某',
        '视频：某某',
        '策划：某某',
        '统筹：某某',
        '监制：某某',
        '和声：某某',
        '吉他：某某',
        '贝斯：某某',
        '鼓：某某',
        '弦乐：某某',
        '录音：某某',
        '发行：某某',
        '出品：某某',
        'OP：某某音乐',
        'SP：某某音乐',
        'Vocal：某某',
        'Lyrics: Someone',
        'Composed: Someone',
        'Arranged: Someone',
        'Mix: Someone',
        'Mixing: Someone',
        'Mastering: Someone',
        'Tuning: Someone',
        'Illust: Someone',
        'by: Someone',
      ];
      for (final sample in samples) {
        expect(filter.isCreditLine(sample), isTrue, reason: sample);
      }
    });

    test('关键词大小写不敏感', () {
      expect(filter.isCreditLine('vocal: someone'), isTrue);
      expect(filter.isCreditLine('LYRICS: SOMEONE'), isTrue);
    });

    test('真实歌词行不误伤', () {
      const lyrics = <String>[
        '如果我下手太重すみません',
        '下等马也有下等马的骄傲',
        'I don\'t know what to do',
        'By the way, I still love you',
        '作曲人说的不算',
        '曲终人散',
        '鼓声响起的时候',
      ];
      for (final line in lyrics) {
        expect(filter.isCreditLine(line), isFalse, reason: line);
      }
    });

    test('自定义关键字可追加', () {
      final custom = LyricMetadataFilter(extraPrefixes: <String>['特别鸣谢']);
      expect(custom.isCreditLine('特别鸣谢：某某'), isTrue);
      expect(filter.isCreditLine('特别鸣谢：某某'), isFalse);
    });

    test('自定义删除关键字后不再命中', () {
      final custom = LyricMetadataFilter(
        removedPrefixes: <String>['调教', 'Tuning'],
      );
      expect(custom.isCreditLine('调教：某某P'), isFalse);
      expect(custom.isCreditLine('Tuning: someone'), isFalse);
      expect(custom.isCreditLine('作曲：某某'), isTrue);
    });

    test('matchedPrefix 返回命中的关键字', () {
      expect(filter.matchedPrefix('调教：某某P'), '调教');
      expect(filter.matchedPrefix('普通歌词'), isNull);
    });
  });

  group('InstrumentalDetector 纯音乐', () {
    test('识别 163MusicLyrics 占位歌词', () {
      expect(InstrumentalDetector.isInstrumental('纯音乐，请欣赏'), isTrue);
      expect(InstrumentalDetector.isInstrumental('纯音乐，请您欣赏'), isTrue);
      expect(InstrumentalDetector.isInstrumental('纯音乐,请欣赏'), isTrue);
      expect(
        InstrumentalDetector.isInstrumental('此歌曲为没有填词的纯音乐'),
        isTrue,
      );
    });

    test('带时间戳的纯音乐占位同样命中', () {
      expect(
        InstrumentalDetector.isInstrumental('[00:00.00]纯音乐，请欣赏'),
        isTrue,
      );
    });

    test('普通歌词不命中', () {
      expect(InstrumentalDetector.isInstrumental('如果我下手太重'), isFalse);
      expect(InstrumentalDetector.isInstrumental(''), isFalse);
    });
  });
}
