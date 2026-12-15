// Copyright (C) 2025 qazedc-abcd
// SPDX-License-Identifier: GPL-3.0-only

import 'package:flutter_test/flutter_test.dart';
import 'package:lyrics_book/core/lrc/lrc_parser.dart';
import 'package:lyrics_book/core/models/lyric_group.dart';
import 'package:lyrics_book/core/models/song_language.dart';

import '../../fixtures/lrc_fixtures.dart';

void main() {
  group('《下等马》夹具：中文歌夹假名 + V 家元数据', () {
    late final parser = LrcParser();
    late final song = parser.parse(LrcFixtures.xiadengma, fileName: '下等马.lrc');

    test('整首判为中文而不是日文', () {
      expect(song.language, SongLanguage.chinese);
      expect(song.detection!.linesWithKana, 2);
      expect(song.detection!.kanaRatio, lessThan(0.12));
    });

    test('夹假名的句子仍是中文原词，注音与译文为空', () {
      final first = song.groups.first;
      expect(first.primary, '如果我下手太重すみません');
      expect(first.pronunciation, isNull);
      expect(first.translation, isNull);
    });

    test('「作词 / 作曲 / 编曲 / 调教 / 混音」全部被过滤', () {
      expect(song.stats.creditLineCount, 5);
      for (final group in song.groups) {
        final all = group.allLines.join('|');
        expect(all.contains('调教'), isFalse);
        expect(all.contains('作词'), isFalse);
        expect(all.contains('作曲'), isFalse);
        expect(all.contains('编曲'), isFalse);
        expect(all.contains('混音'), isFalse);
      }
    });

    test('标题 / 艺术家 / 专辑取自标签', () {
      expect(song.title, '下等马');
      expect(song.tagTitle, '下等马');
      expect(song.artist, '示例歌手');
      expect(song.album, '示例专辑');
      expect(song.stats.tagLineCount, 5);
    });

    test('歌词行数与统计正确', () {
      expect(song.groups.length, 11);
      expect(song.stats.contentLineCount, 11);
      expect(song.stats.maxLinesInGroup, 1);
      expect(song.stats.duplicateTimestampCount, 0);
      expect(song.stats.usedHeuristicPairing, isFalse);
      expect(song.hasLyrics, isTrue);
    });

    test('组按时间升序排列', () {
      final times = song.groups.map((group) => group.timestamp).toList();
      final sorted = List<Duration>.of(times)..sort();
      expect(times, sorted);
      expect(
        song.groups.first.timestamp,
        const Duration(seconds: 5, milliseconds: 200),
      );
    });
  });

  group('《Avid》夹具：中日英混排无罗马音', () {
    late final parser = LrcParser();
    late final song = parser.parse(LrcFixtures.avid, fileName: 'Avid.lrc');

    test('整首判为日文', () {
      expect(song.language, SongLanguage.japanese);
      expect(song.groups.length, 5);
    });

    test('日文组：两行原词 + 中文译文', () {
      final group = song.groups[0];
      expect(group.primary, '涙の味がする');
      expect(group.primaryExtraLines, <String>['わからないまま']);
      expect(group.translation, '尝到了眼泪的味道');
      expect(group.pronunciation, isNull);
    });

    test('纯英文乐句：英文作原词、中文作译文、注音留空（旧版会错位）', () {
      final group = song.groups[1];
      expect(group.primary, 'I don\'t know what to do');
      expect(group.translation, '我不知道该怎么办');
      expect(group.pronunciation, isNull, reason: '英文句没有罗马音，不应把译文挤到注音位');
      expect(group.primaryExtraLines, isEmpty);
      expect(group.sources.length, 2);
    });

    test('日文组：原词 + 罗马音 + 译文三者各就各位', () {
      final group = song.groups[2];
      expect(group.primary, '君の声が聞こえる');
      expect(group.pronunciation, 'kimi no koe ga kikoeru');
      expect(group.translation, '我能听见你的声音');
      expect(group.pronunciationLines, <String>['kimi no koe ga kikoeru']);
    });

    test('第二处英文乐句同样不错位', () {
      final group = song.groups[3];
      expect(group.primary, 'Take me away');
      expect(group.translation, '带我走吧');
      expect(group.pronunciation, isNull);
    });

    test('日文行 + 中文译文的组合', () {
      final group = song.groups[4];
      expect(group.primary, 'また会えるよね');
      expect(group.translation, '我们还会再见吧');
    });

    test('所有组的原文都不会是中文译文', () {
      for (final group in song.groups) {
        expect(group.primary.contains('我不知道'), isFalse);
        expect(group.primary.contains('带我走'), isFalse);
      }
    });
  });

  group('纯音乐', () {
    test('识别并默认跳过，但保留可取消跳过的数据', () {
      final song = LrcParser().parse(
        LrcFixtures.instrumental,
        fileName: '某纯音乐.lrc',
      );
      expect(song.isInstrumental, isTrue);
      expect(song.groups, isEmpty);
      expect(song.hasLyrics, isFalse);
      expect(song.title, '某纯音乐');
      expect(song.language, SongLanguage.unknown);
      expect(song.warnings.single, contains('纯音乐'));
    });

    test('正常歌词里偶尔提到「纯音乐」不会整首被跳过', () {
      final text = <String>[
        '[ti:不是纯音乐]',
        '[00:01.00]这不是纯音乐，请欣赏我的歌',
        '[00:05.00]我唱给你听',
        '[00:09.00]我们继续唱',
      ].join('\n');
      final song = LrcParser().parse(text, fileName: '不是纯音乐.lrc');
      expect(song.isInstrumental, isFalse);
      expect(song.groups.length, 3);
    });
  });

  group('中文拼音 / 英文翻译', () {
    test('中文原词 + 拼音注音', () {
      final song = LrcParser().parse(
        LrcFixtures.chineseWithPinyin,
        fileName: '拼音测试.lrc',
      );
      expect(song.language, SongLanguage.chinese);
      expect(song.groups.length, 2);
      expect(song.groups.first.primary, '如果我下手太重');
      expect(song.groups.first.pronunciation, 'ru guo wo xia shou tai zhong');
      expect(song.groups.first.translation, isNull);
    });

    test('中文原词 + 带声调拼音注音', () {
      final text = <String>[
        '[ti:声调拼音]',
        '[00:01.00]如果我下手太重',
        '[00:01.00]wǒ xià shǒu tài zhòng',
      ].join('\n');
      final song = LrcParser().parse(text, fileName: '声调拼音.lrc');
      expect(song.language, SongLanguage.chinese);
      expect(song.groups.single.primary, '如果我下手太重');
      expect(song.groups.single.pronunciation, 'wǒ xià shǒu tài zhòng');
      expect(song.groups.single.translation, isNull);
    });

    test('英文原词 + 中文译文', () {
      final song = LrcParser().parse(
        LrcFixtures.englishWithTranslation,
        fileName: 'English Test.lrc',
      );
      expect(song.language, SongLanguage.english);
      expect(song.groups.first.primary, 'I don\'t know what to do');
      expect(song.groups.first.translation, '我不知道该怎么办');
      expect(song.groups.first.pronunciation, isNull);
    });
  });

  group('时间戳与兜底', () {
    test('同行多时间戳展开为多个组', () {
      final song = LrcParser().parse(
        LrcFixtures.multiTimestamp,
        fileName: 'Multi.lrc',
      );
      expect(song.groups.length, 2);
      expect(song.groups[0].timestamp, const Duration(seconds: 12));
      expect(song.groups[1].timestamp, const Duration(minutes: 1, seconds: 34));
      expect(song.groups[0].primary, '重复的副歌');
      expect(song.groups[1].primary, '重复的副歌');
    });

    test('20ms 容差内同一时刻归为一组', () {
      final song = LrcParser().parse(
        LrcFixtures.tolerance,
        fileName: 'Tolerance.lrc',
      );
      expect(song.groups.length, 2);
      expect(song.groups[0].sources.length, 2);
      expect(song.groups[1].sources.length, 1);
      expect(song.stats.duplicateTimestampCount, 1);
    });

    test('容差可配置为 0ms', () {
      final song = LrcParser(
        options: const LrcParseOptions(groupTolerance: Duration.zero),
      ).parse(LrcFixtures.tolerance, fileName: 'Tolerance.lrc');
      expect(song.groups.length, 3);
    });

    test('offset 标签默认只提取不应用', () {
      final song = LrcParser().parse(
        LrcFixtures.withOffset,
        fileName: 'Offset.lrc',
      );
      expect(song.groups.single.timestamp, const Duration(seconds: 1));
    });

    test('开启 applyOffsetTag 后时间戳平移', () {
      final song = LrcParser(
        options: const LrcParseOptions(applyOffsetTag: true),
      ).parse(LrcFixtures.withOffset, fileName: 'Offset.lrc');
      expect(song.groups.single.timestamp, const Duration(milliseconds: 1500));
    });

    test('无时间戳文件按行序 + 字符特征配对', () {
      final song = LrcParser().parse(
        LrcFixtures.untimed,
        fileName: 'Untimed.lrc',
      );
      expect(song.groups.length, 2);
      final first = song.groups[0];
      expect(first.primary, '涙の味がする');
      expect(first.pronunciation, 'namida no aji ga suru');
      expect(first.translation, '尝到了眼泪的味道');
      expect(song.groups[1].primary, '君の声が聞こえる');
      expect(song.groups[1].translation, '我能听见你的声音');
      expect(song.stats.usedHeuristicPairing, isTrue);
      expect(song.stats.untimedContentLineCount, 5);
    });

    test('时间戳错开的英文翻译也能配对（启发式兜底）', () {
      final text = <String>[
        '[ti:Skewed]',
        '[00:01.00]Take me away',
        '[00:01.12]带我走吧',
        '[00:05.00]Just hold on',
        '[00:05.40]坚持下去',
      ].join('\n');
      final song = LrcParser().parse(text, fileName: 'Skewed.lrc');
      expect(song.language, SongLanguage.english);
      expect(song.groups.length, 2);
      expect(song.groups[0].translation, '带我走吧');
      expect(song.groups[1].translation, '坚持下去');
      expect(song.stats.usedHeuristicPairing, isTrue);
    });
  });

  group('编码与文件入口', () {
    test('GBK 字节按 GBK 解码后正常解析', () {
      final song = LrcParser().parseBytes(
        LrcFixtures.gbkBytes,
        fileName: '如果.lrc',
      );
      expect(song.title, '如果');
      expect(song.groups.single.primary, '如果我下手太重');
      expect(song.language, SongLanguage.chinese);
    });

    test('UTF-8 BOM 不会污染标题', () {
      final song = LrcParser().parseBytes(
        LrcFixtures.utf8BomBytes,
        fileName: 'bom.lrc',
      );
      expect(song.title, 'BOM 测试');
      expect(song.groups.single.primary, '如果');
    });

    test('标题缺省时使用文件名去扩展名', () {
      final song = LrcParser().parse(
        '[00:01.00]正文',
        fileName: 'D:\\music\\未命名歌曲.lrc',
      );
      expect(song.title, '未命名歌曲');
      expect(song.tagTitle, isNull);
    });

    test('baseNameWithoutExtension 兼容两种分隔符', () {
      expect(LrcParser.baseNameWithoutExtension('a/b/song.lrc'), 'song');
      expect(LrcParser.baseNameWithoutExtension('a\\b\\song.lrc'), 'song');
      expect(LrcParser.baseNameWithoutExtension('song'), 'song');
    });

    test('空文件不抛异常', () {
      final song = LrcParser().parse('', fileName: 'empty.lrc');
      expect(song.groups, isEmpty);
      expect(song.language, SongLanguage.unknown);
      expect(song.hasLyrics, isFalse);
    });

    test('只有标签没有正文', () {
      final song = LrcParser().parse('[ti:空]\n[ar:某某]', fileName: 'tags.lrc');
      expect(song.title, '空');
      expect(song.groups, isEmpty);
      expect(song.stats.tagLineCount, 2);
    });
  });

  group('人工纠偏', () {
    test('forcedLanguage 覆盖自动判定但保留歌词结构', () {
      final song = LrcParser(
        options: const LrcParseOptions(forcedLanguage: SongLanguage.japanese),
      ).parse(LrcFixtures.xiadengma, fileName: '下等马.lrc');
      expect(song.language, SongLanguage.japanese);
      expect(song.groups.length, 11);
      expect(song.detection!.forced, isTrue);
    });
  });

  group('漏网制作人员行与内嵌方括号标签', () {
    final lrc = <String>[
      '[ti:漏网过滤]',
      '[00:00.00]作曲/编曲/制作人：人形兎',
      '[00:00.00]混音/母带：人形兎',
      '[00:00.00]弦乐编写/监制：胡静成',
      '[00:00.00]制作人 Producer : 王可鑫',
      '[00:00.00]混音师 Mixing Engineer：宫奇Gon',
      '[00:00.00]母带制作 Mastering Engineer：某某',
      '[00:00.00]人声 Vocal Artist：YMIR',
      '[00:00.00]伴唱 Backing Vocal：刘佳诺',
      '[00:00.00]PV制作：艾茯',
      '[00:00.00]歌手：洛天依',
      '[00:00.00]画师：白茶荼葵',
      '[00:00.00]封面绘制：漠城宿',
      '[00:00.00]题字排版：阿予',
      '[00:00.00]人声编辑：CReifu/星河Clark',
      '[00:00.00]录音棚：某某录音棚',
      '[00:00.00]混音室：某某录音室',
      '[00:00.00]弦乐演奏：某某',
      '[00:00.00]弦乐指挥：某某',
      '[00:00.00]弦乐团：某某',
      '[00:00.00]笛子：某某',
      '[00:00.00]小提琴：某某',
      '[00:00.00]打击乐：某某',
      '[00:00.00]演唱：JMJ/漆柚',
      '[00:00.00]编曲/混音 胧',
      '[00:00.00]演唱 洛天依',
      '[00:00.00]调教 周小蚕',
      '[00:00.00]和声 胧',
      '[00:00.00]录音师 某某',
      '[00:00.00][by:荣6呀]',
      '[00:01.00]如果我下手太重すみません',
      '[00:02.00]汪：这句要唱出来',
      '[00:03.00]录音师：某某[by:荣6呀]',
      '[00:04.00][by:荣6呀]如果我下手太重すみません',
      '[by:荣6呀][00:05.00]我是不是该收敛一点',
    ].join('\n');

    final parser = LrcParser(
      options: const LrcParseOptions(forcedLanguage: SongLanguage.chinese),
    );

    test('制作人员行全部被过滤且不误伤歌手提示', () {
      final song = parser.parse(lrc, fileName: '漏网过滤.lrc');
      expect(song.stats.creditLineCount, 29);
      expect(song.groups.map((group) => group.primary).toList(), <String>[
        '如果我下手太重すみません',
        '汪：这句要唱出来',
        '如果我下手太重すみません',
        '我是不是该收敛一点',
      ]);
      final visible = song.groups.expand((group) => group.allLines).join('\n');
      for (final leaked in <String>[
        '人形兎',
        '胡静成',
        '王可鑫',
        '宫奇Gon',
        'YMIR',
        '刘佳诺',
        '艾茯',
        '洛天依',
        '白茶荼葵',
        '漠城宿',
        '阿予',
        'CReifu',
        '录音棚',
        '录音师',
        '混音室',
        '弦乐',
        '笛子',
        '小提琴',
        '打击乐',
        '调教',
        '和声 胧',
        '[by',
        '荣6呀',
      ]) {
        expect(visible.contains(leaked), isFalse, reason: leaked);
      }
    });

    test('时间戳后的内嵌标签被剔除且不产生空歌词组', () {
      final song = parser.parse(lrc, fileName: '漏网过滤.lrc');
      expect(song.groups.length, 4);
      expect(
        song.groups.map((group) => group.timestamp.inSeconds).toList(),
        <int>[1, 2, 4, 5],
      );
    });
  });

  group('LyricGroup 模型', () {
    test('多行文本按排版顺序拼接', () {
      const group = LyricGroup(
        timestamp: Duration(seconds: 1),
        primary: '日文原词',
        primaryExtraLines: <String>['第二行原词'],
        pronunciationLines: <String>['romaji'],
        translationLines: <String>['中文译文'],
      );
      expect(group.primaryText, '日文原词\n第二行原词');
      expect(group.allLines, <String>['日文原词', '第二行原词', 'romaji', '中文译文']);
      expect(group.hasPronunciation, isTrue);
      expect(group.hasTranslation, isTrue);
    });

    test('空组判定', () {
      const group = LyricGroup(timestamp: Duration.zero, primary: '   ');
      expect(group.isEmpty, isTrue);
    });
  });
}
