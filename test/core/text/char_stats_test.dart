// Copyright (C) 2025 qazedc-abcd
// SPDX-License-Identifier: GPL-3.0-only

import 'package:flutter_test/flutter_test.dart';
import 'package:lyrics_book/core/text/char_stats.dart';

void main() {
  group('CharStats 字符统计', () {
    test('分别统计假名 / 汉字 / 拉丁 / 数字 / 空白', () {
      final stats = CharStats.of('君の声が Hello 123');
      expect(stats.kana, 2); // の が
      expect(stats.hanzi, 2); // 君 声
      expect(stats.latin, 5);
      expect(stats.digits, 3);
      expect(stats.spaces, 2);
    });

    test('忽略全角空格与制表符', () {
      final stats = CharStats.of('　あ\tい');
      expect(stats.kana, 2);
      expect(stats.spaces, 2);
    });

    test('全角拉丁不作为拉丁字母统计', () {
      final stats = CharStats.of('Ａｂｃ');
      expect(stats.latin, 0);
      expect(stats.others, 3);
    });

    test('长音符 U+30FC 计入假名', () {
      expect(CharStats.of('メロディー').kana, 5);
    });

    test('operator+ 累加', () {
      final sum = CharStats.of('あa') + CharStats.of('漢1');
      expect(sum.kana, 1);
      expect(sum.hanzi, 1);
      expect(sum.latin, 1);
      expect(sum.digits, 1);
    });

    test('空串没有任何内容', () {
      final stats = CharStats.of('');
      expect(stats.hasContent, isFalse);
      expect(stats.kanaRatio, 0);
    });
  });

  group('CharStats 判定', () {
    test('isPureLatin 只认纯英文行', () {
      expect(CharStats.of('I don\'t know what to do').isPureLatin, isTrue);
      expect(CharStats.of('Hello 世界').isPureLatin, isFalse);
      expect(CharStats.of('ありがとう').isPureLatin, isFalse);
    });

    test('isLatinDominant 允许少量汉字', () {
      expect(CharStats.of('Hello 世界').isLatinDominant, isTrue);
      expect(CharStats.of('世界 Hello Hi').isHanziDominant, isFalse);
      expect(CharStats.of('世界你好').isHanziDominant, isTrue);
    });

    test('假名占比公式分母 +1', () {
      // 1 个假名、0 个汉字 → 1 / 2
      expect(CharStats.of('あ').kanaRatio, closeTo(0.5, 1e-9));
    });
  });

  group('looksLikeRomanization 注音判定', () {
    test('日文罗马音', () {
      expect(looksLikeRomanization('kimi no koe ga kikoeru'), isTrue);
      expect(looksLikeRomanization("don't stop me now"), isTrue);
    });

    test('带声调拼音', () {
      expect(looksLikeRomanization('wǒ xià shǒu tài zhòng'), isTrue);
    });

    test('粤拼（数字标调）', () {
      expect(looksLikeRomanization('nei5 hou2 ma3'), isTrue);
    });

    test('中文歌词含汉字时不是注音', () {
      expect(looksLikeRomanization('如果我下手太重'), isFalse);
    });

    test('日文假名行不是注音', () {
      expect(looksLikeRomanization('すみません'), isFalse);
    });

    test('纯数字行不是注音', () {
      expect(looksLikeRomanization('2024'), isFalse);
    });

    test('表情 / 符号行不是注音', () {
      expect(looksLikeRomanization('♪'), isFalse);
      expect(looksLikeRomanization('(•‿•)'), isFalse);
    });
  });

  test('hasToneMark 识别拼音声调符', () {
    expect(hasToneMark('wǒ'), isTrue);
    expect(hasToneMark('hello'), isFalse);
  });
}
