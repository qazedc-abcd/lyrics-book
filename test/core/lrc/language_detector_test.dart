// Copyright (C) 2025 qazedc-abcd
// SPDX-License-Identifier: GPL-3.0-only

import 'package:flutter_test/flutter_test.dart';
import 'package:lyrics_book/core/lrc/language_detector.dart';
import 'package:lyrics_book/core/models/song_language.dart';

void main() {
  group('LanguageDetector.detectLines', () {
    test('《下等马》：中文歌里夹一句「すみません」仍判为中文', () {
      final detection = LanguageDetector.detectLines(<String>[
        '如果我下手太重すみません',
        '我是不是该收敛一点',
        '你说的那些话我都记得',
        '下等马也有下等马的骄傲',
        '我从来不是谁的主角',
        '别把我当成笑话',
        '我也曾认真活过',
        '就算全世界都笑话我',
        '我也要抬起头走下去',
      ]);
      expect(detection.language, SongLanguage.chinese);
      expect(detection.linesWithKana, 1);
      expect(detection.kanaLineRatio, closeTo(1 / 9, 1e-9));
      expect(detection.stats.kana, 5);
      expect(detection.reason, contains('汉字为主'));
    });

    test('日文歌：多行含假名且假名占比足够', () {
      final detection = LanguageDetector.detectLines(<String>[
        '涙の味がする',
        'わからないまま',
        '君の声が聞こえる',
        'kimi no koe ga kikoeru',
        'また会えるよね',
      ]);
      expect(detection.language, SongLanguage.japanese);
      expect(detection.reason, contains('含假名行'));
    });

    test('含假名行占比 >= 15% 时即使不足 3 行也可判日文', () {
      final detection = LanguageDetector.detectLines(<String>[
        'さようなら',
        '君のことが好きだった',
        'ありがとう',
        'またね',
        'おやすみ',
        '元気でね',
      ]);
      expect(detection.language, SongLanguage.japanese);
      expect(detection.linesWithKana, 6);
    });

    test('含假名行占比达标但假名字符占比不足 → 中文（字符比例门槛生效）', () {
      final detection = LanguageDetector.detectLines(<String>[
        'すみません',
        '我们的故事还远远没有结束呢',
        '街角的灯光依旧为你亮着',
        '你走的那个夜晚真的好安静',
        '我还在原地等你回来',
      ]);
      // 含假名行 1/5 = 20% >= 15%（行门槛通过），
      // 但 5 / (5 + 44 + 1) ≈ 0.10 < 0.12（字符门槛拦住）→ 仍判中文。
      expect(detection.language, SongLanguage.chinese);
      expect(detection.linesWithKana, 1);
      expect(detection.kanaLineRatio, closeTo(0.2, 1e-9));
      expect(detection.kanaRatio, lessThan(0.12));
    });

    test('英文原词 + 中文译文（只按每组首行判定）→ 英文', () {
      final detection = LanguageDetector.detectGroups(<List<String>>[
        <String>['I don\'t know what to do', '我不知道该怎么办'],
        <String>['Take me away', '带我走吧'],
        <String>['Every night I hear your voice', '每个夜晚我都听见你的声音'],
        <String>['Just hold on', '坚持下去'],
      ]);
      expect(detection.language, SongLanguage.english);
      expect(detection.sampleLineCount, 4);
      expect(detection.reason, contains('英文为主'));
    });

    test('中文原词 + 拼音 → 中文', () {
      final detection = LanguageDetector.detectGroups(<List<String>>[
        <String>['如果我下手太重', 'ru guo wo xia shou tai zhong'],
        <String>['我是不是该收敛一点', 'wo shi bu shi gai shou lian yi dian'],
      ]);
      expect(detection.language, SongLanguage.chinese);
    });

    test('粤语歌词判为中文', () {
      final detection = LanguageDetector.detectLines(<String>[
        '從前你與我嘅故事',
        '喺街角嗰間士多',
        '我哋曾经好开心',
      ]);
      expect(detection.language, SongLanguage.chinese);
    });

    test('纯符号行 → unknown', () {
      final detection = LanguageDetector.detectLines(<String>['♪♪♪', '——']);
      expect(detection.language, SongLanguage.unknown);
      expect(detection.reason, contains('没有可判定'));
    });

    test('空输入 → unknown', () {
      final detection = LanguageDetector.detectLines(const <String>[]);
      expect(detection.language, SongLanguage.unknown);
      expect(detection.sampleLineCount, 0);
    });

    test('人工指定语言时跳过自动判定', () {
      final detection = LanguageDetector.detectLines(
        <String>['如果我下手太重すみません'],
        forcedLanguage: SongLanguage.japanese,
      );
      expect(detection.language, SongLanguage.japanese);
      expect(detection.forced, isTrue);
    });

    test('指定 unknown 时仍走自动判定', () {
      final detection = LanguageDetector.detectLines(
        <String>['如果我下手太重'],
        forcedLanguage: SongLanguage.unknown,
      );
      expect(detection.language, SongLanguage.chinese);
      expect(detection.forced, isFalse);
    });
  });
}
