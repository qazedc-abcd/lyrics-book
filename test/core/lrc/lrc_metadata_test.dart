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

    test('提取并剔除行内嵌标签，保留时间戳', () {
      const line = '[00:12.00][by:荣6呀]如果我下手太重';
      final inline = LrcBracketTagParser.extractInline(line);
      expect(inline.single.key, 'by');
      expect(inline.single.value, '荣6呀');
      expect(LrcBracketTagParser.stripInline(line), '[00:12.00]如果我下手太重');
      expect(LrcBracketTagParser.stripInline('[00:12.00]歌词'), '[00:12.00]歌词');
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

    test('多角色斜杠与带英文后缀的标签行', () {
      const samples = <String>[
        '作曲/编曲/制作人：人形兎',
        '混音/母带：人形兎',
        '弦乐编写/监制：胡静成',
        '制作人 Producer : 王可鑫',
        '混音师 Mixing Engineer：宫奇Gon',
        '母带制作 Mastering Engineer：某某',
        '人声 Vocal Artist：YMIR',
        '伴唱 Backing Vocal：刘佳诺',
        'PV制作：艾茯',
      ];
      for (final sample in samples) {
        expect(filter.isCreditLine(sample), isTrue, reason: sample);
      }
    });

    test('新增演职员 / 乐器 / 美术关键字', () {
      const samples = <String>[
        '歌手：洛天依',
        '歌手：阿兰·达瓦卓玛',
        '画师：白茶荼葵',
        '封面绘制：漠城宿',
        '题字排版：阿予',
        '人声编辑：CReifu/星河Clark',
        '录音师：某某',
        '录音棚：某某',
        '混音室：某某',
        '弦乐演奏：某某',
        '弦乐指挥：某某',
        '弦乐团：某某',
        '笛子：某某',
        '小提琴：某某',
        '演唱：JMJ/漆柚',
        '打击乐：某某',
        '词曲：某某',
      ];
      for (final sample in samples) {
        expect(filter.isCreditLine(sample), isTrue, reason: sample);
      }
    });

    test('带修饰词的角色与英文署名行', () {
      const samples = <String>[
        '乐队 Orchestra：国际首席爱乐乐团',
        '电吉他 Electric Guitar：某某',
        '电贝司 Electric bass：某某',
        '架子鼓 Drums：某某',
        '乐器录音棚 Instrumental Recording Studio：某某',
        '原唱：某某 \\翻唱：某某',
        '女声和声 : 某某',
        '首席小提琴 : 某某',
        '制作助理 : 某某',
        '其他录音：某某',
        '主唱录音棚：某某',
        '企划：某某',
        '音源：某某',
        '总策划 : 某某',
        '艺人统筹 : 某某',
        '音乐出品发行公司 : 某某',
        '宣传 : 某某',
        '营销推广 : 某某',
        '童声合唱统筹 : 某某',
        '音频编辑 : 某某',
        '制谱 Music Copyist：某某',
        '曼陀林 : 某某',
        '项目总监 : 某某',
        '分轨混音：某某',
        '作编曲：某某',
        'Engineered by Hyperbolic Productions',
        'Acoustic Guitar & Drum recorded by Hyperbolic Productions at YUM music',
        'Guitar Bass Vocal recorded by Hyperbolic Productions',
      ];
      for (final sample in samples) {
        expect(filter.isCreditLine(sample), isTrue, reason: sample);
      }
    });

    test('歌词、歌手提示与英文句子保持不误伤', () {
      const lyrics = <String>[
        'Side by side',
        'I\'m sitting by the window',
        '词不达意',
        '继续演奏',
        '好想听你哼一首小曲',
        '不让真心被曲解',
        '时时 为我鼓掌',
        'Baby watchin\' it burn, send death to isolation',
        '琵琶声回荡在长街 谁在唱',
        '我未经你的许可就离开',
      ];
      for (final line in lyrics) {
        expect(filter.isCreditLine(line), isFalse, reason: line);
      }
    });

    test('版权 / 授权声明样板行按元数据过滤', () {
      const samples = <String>[
        '（未经授权不得翻唱或使用）',
        '未经著作权人书面许可，不得以任何方式（包括翻唱、翻录等）使用',
        'All rights reserved.',
        '版权所有，翻录必究',
      ];
      for (final sample in samples) {
        expect(filter.isCreditLine(sample), isTrue, reason: sample);
      }
    });

    test('无冒号职员表行', () {
      const samples = <String>['编曲/混音 胧', '演唱 洛天依', '调教 周小蚕', '和声 胧', '录音师 某某'];
      for (final sample in samples) {
        expect(filter.isCreditLine(sample), isTrue, reason: sample);
      }
    });

    test('歌手提示与英文歌词不误伤', () {
      const lyrics = <String>[
        '汪：这句话要唱出来',
        'BY2：不想长大',
        '合：一起唱',
        'JMJ：开口就唱',
        '漆柚：接着唱',
        'By the way: I still love you',
        '曲终人散：我们的故事',
        '鼓声响起的时候：请跟我唱',
      ];
      for (final line in lyrics) {
        expect(filter.isCreditLine(line), isFalse, reason: line);
      }
    });

    test('matchedPrefix 返回多角色行命中的关键字', () {
      expect(filter.matchedPrefix('作曲/编曲/制作人：人形兎'), '作曲');
      expect(filter.matchedPrefix('混音师 Mixing Engineer：宫奇Gon'), '混音');
      expect(filter.matchedPrefix('演唱 洛天依'), '演唱');
      expect(filter.matchedPrefix('By the way: I still love you'), isNull);
    });
  });

  group('InstrumentalDetector 纯音乐', () {
    test('识别 163MusicLyrics 占位歌词', () {
      expect(InstrumentalDetector.isInstrumental('纯音乐，请欣赏'), isTrue);
      expect(InstrumentalDetector.isInstrumental('纯音乐，请您欣赏'), isTrue);
      expect(InstrumentalDetector.isInstrumental('纯音乐,请欣赏'), isTrue);
      expect(InstrumentalDetector.isInstrumental('此歌曲为没有填词的纯音乐'), isTrue);
    });

    test('带时间戳的纯音乐占位同样命中', () {
      expect(InstrumentalDetector.isInstrumental('[00:00.00]纯音乐，请欣赏'), isTrue);
    });

    test('普通歌词不命中', () {
      expect(InstrumentalDetector.isInstrumental('如果我下手太重'), isFalse);
      expect(InstrumentalDetector.isInstrumental(''), isFalse);
    });
  });
}
