// Copyright (C) 2025 qazedc-abcd
// SPDX-License-Identifier: GPL-3.0-only

import 'dart:convert';
import 'dart:typed_data';

/// Phase 1 单元测试夹具。
///
/// 这些是**解析器测试样本**，用来覆盖 SPEC 中记录的具体缺陷场景：
/// * 《下等马》：中文歌词夹带「すみません」被误判为日文 + V 家「调教」元数据未过滤。
/// * 《Avid》：中文 / 日文 / 英文混排，纯英文乐句没有罗马音时整首错位。
/// 歌词仅截取少量示意句，未复制完整受版权保护的文本。
class LrcFixtures {
  const LrcFixtures._();

  /// 《下等马》场景：中文歌 + 单句假名 + V 家制作人员元数据。
  static final String xiadengma = <String>[
    '[ti:下等马]',
    '[ar:示例歌手]',
    '[al:示例专辑]',
    '[by:163MusicLyrics]',
    '[offset:0]',
    '[00:00.00]作词 : 某某',
    '[00:00.00]作曲 : 某某',
    '[00:00.00]编曲 : 某某',
    '[00:00.00]调教 : 某某P',
    '[00:00.00]混音 : 某某',
    '[00:05.20]如果我下手太重すみません',
    '[00:09.40]我是不是该收敛一点',
    '[00:13.80]你说的那些话我都记得',
    '[00:18.10]下等马也有下等马的骄傲',
    '[00:22.60]我从来不是谁的主角',
    '[00:27.00]别把我当成一个笑话',
    '[00:31.30]我也曾认真地活过',
    '[00:35.90]就算全世界都笑我',
    '[00:40.20]我也要抬起头走下去',
    '[00:44.80]如果我下手太重すみません',
    '[00:49.10]我是不是该收敛一点',
  ].join('\n');

  /// 《Avid》场景：日文原词 + 罗马音 + 中文译文 + 纯英文乐句（无罗马音）。
  static final String avid = <String>[
    '[ti:Avid]',
    '[ar:示例歌手]',
    '[00:01.00]涙の味がする',
    '[00:01.00]わからないまま',
    '[00:01.00]尝到了眼泪的味道',
    '[00:05.00]I don\'t know what to do',
    '[00:05.00]我不知道该怎么办',
    '[00:09.00]君の声が聞こえる',
    '[00:09.00]kimi no koe ga kikoeru',
    '[00:09.00]我能听见你的声音',
    '[00:13.00]Take me away',
    '[00:13.00]带我走吧',
    '[00:17.00]また会えるよね',
    '[00:17.00]我们还会再见吧',
  ].join('\n');

  /// 纯音乐占位歌词。
  static final String instrumental = <String>[
    '[ti:某纯音乐]',
    '[ar:某某]',
    '[00:00.00]纯音乐，请欣赏',
  ].join('\n');

  /// 中文歌词 + 拼音注音。
  static final String chineseWithPinyin = <String>[
    '[ti:拼音测试]',
    '[00:01.00]如果我下手太重',
    '[00:01.00]ru guo wo xia shou tai zhong',
    '[00:05.00]我是不是该收敛一点',
    '[00:05.00]wo shi bu shi gai shou lian yi dian',
  ].join('\n');

  /// 英文歌词 + 中文译文。
  static final String englishWithTranslation = <String>[
    '[ti:English Test]',
    '[00:01.00]I don\'t know what to do',
    '[00:01.00]我不知道该怎么办',
    '[00:05.00]Take me away',
    '[00:05.00]带我走吧',
  ].join('\n');

  /// 同行多时间戳（副歌复用）。
  static final String multiTimestamp = <String>[
    '[ti:Multi]',
    '[00:12.00][01:34.00]重复的副歌',
  ].join('\n');

  /// 完全没有时间戳的文件（部分手写 LRC 或纯文本稿）。
  static final String untimed = <String>[
    '[ti:Untimed]',
    '涙の味がする',
    'namida no aji ga suru',
    '尝到了眼泪的味道',
    '君の声が聞こえる',
    '我能听见你的声音',
  ].join('\n');

  /// 时间戳聚集容差样本：1.000 与 1.015 归一组，1.021 独立。
  static final String tolerance = <String>[
    '[ti:Tolerance]',
    '[00:01.000]第一句',
    '[00:01.015]第二句',
    '[00:01.021]第三句',
  ].join('\n');

  /// `[offset:500]` 偏移样本。
  static final String withOffset = <String>[
    '[ti:Offset]',
    '[offset:500]',
    '[00:01.00]延迟半秒的歌词',
  ].join('\n');

  /// GBK 编码的 LRC（"[ti:如果]\n[00:01.00]如果我下手太重"）。
  static final Uint8List gbkBytes = Uint8List.fromList(<int>[
    0x5B, 0x74, 0x69, 0x3A, // [ti:
    0xC8, 0xE7, 0xB9, 0xFB, // 如果
    0x5D, 0x0A, //
    0x5B, 0x30, 0x30, 0x3A, 0x30, 0x31, 0x2E, 0x30, 0x30, 0x5D, // [00:01.00]
    0xC8, 0xE7, 0xB9, 0xFB, // 如果
    0xCE, 0xD2, 0xCF, 0xC2, 0xCA, 0xD6, 0xCC, 0xAB, 0xD6, 0xD8, // 我下手太重
  ]);

  /// UTF-8 BOM 版本的中文 LRC。
  static final Uint8List utf8BomBytes = Uint8List.fromList(<int>[
    0xEF, 0xBB, 0xBF,
    ...utf8.encode(<String>[
      '[ti:BOM 测试]',
      '[00:01.00]如果',
    ].join('\n')),
  ]);
}
