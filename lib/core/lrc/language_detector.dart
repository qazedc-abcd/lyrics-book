// Copyright (C) 2025 qazedc-abcd
// SPDX-License-Identifier: GPL-3.0-only

import '../models/song_language.dart';
import '../text/char_stats.dart';

/// 语言检测结果（含判定依据，方便在导入报告中向用户解释）。
class LanguageDetection {
  const LanguageDetection({
    required this.language,
    required this.stats,
    required this.sampleLineCount,
    required this.linesWithKana,
    required this.kanaRatio,
    required this.kanaLineRatio,
    required this.reason,
    this.forced = false,
  });

  final SongLanguage language;

  /// 参与判定的样本行字符统计。
  final CharStats stats;

  /// 样本行数（每组首行计一行）。
  final int sampleLineCount;

  /// 含假名的样本行数。
  final int linesWithKana;

  /// `kana / (kana + hanzi + 1)`。
  final double kanaRatio;

  /// `含假名行数 / 样本行数`。
  final double kanaLineRatio;

  /// 人类可读的判定理由。
  final String reason;

  /// 是否为用户手动指定（跳过自动判定）。
  final bool forced;

  LanguageDetection copyWith({SongLanguage? language, String? reason, bool? forced}) =>
      LanguageDetection(
        language: language ?? this.language,
        stats: stats,
        sampleLineCount: sampleLineCount,
        linesWithKana: linesWithKana,
        kanaRatio: kanaRatio,
        kanaLineRatio: kanaLineRatio,
        reason: reason ?? this.reason,
        forced: forced ?? this.forced,
      );
}

/// 精准语言检测，修复旧版「只要全文出现任意一个假名就整首判为日文」的缺陷。
///
/// 判定顺序与 SPEC 3.3 一致：
/// 1. 日文：含假名的行数 >= 3（或占样本行 >= 15%）**且** 假名字符占比 >= 12%。
/// 2. 中文：不满足日文条件且汉字不少于拉丁字母。
/// 3. 英文：不满足日文条件且拉丁字母多于汉字（含「英文原词 + 中文译文」情形，
///    因为样本只取每个时间戳组的首行）。
/// 4. 其余为 [SongLanguage.unknown]。
///
/// 《下等马》这类只在个别句子里夹一句「すみません」的中文歌，
/// 含假名行数为 1、假名字符占比远低于 12%，因此稳定判为中文。
class LanguageDetector {
  const LanguageDetector._();

  /// 含假名行数阈值。
  static const int minKanaLineCount = 3;

  /// 含假名行占比阈值（替代条件）。
  static const double minKanaLineRatio = 0.15;

  /// 假名字符占比阈值。
  static const double minKanaCharRatio = 0.12;

  /// 直接对「每组首行」做检测。
  ///
  /// [groups] 的每一项是一个时间戳组内的原始文本行，只有第一行参与判定，
  /// 这样「英文原词 + 中文翻译」不会被翻译行拉偏成中文。
  static LanguageDetection detectGroups(
    List<List<String>> groups, {
    SongLanguage? forcedLanguage,
  }) {
    final samples = <String>[];
    for (final group in groups) {
      for (final line in group) {
        if (line.trim().isNotEmpty) {
          samples.add(line);
          break;
        }
      }
    }
    return detectLines(samples, forcedLanguage: forcedLanguage);
  }

  /// 对给定样本行做检测。
  static LanguageDetection detectLines(
    List<String> sampleLines, {
    SongLanguage? forcedLanguage,
  }) {
    var stats = const CharStats();
    var linesWithKana = 0;
    var sampleLineCount = 0;
    for (final line in sampleLines) {
      final lineStats = CharStats.of(line);
      if (!lineStats.hasContent) continue;
      stats = stats + lineStats;
      sampleLineCount++;
      if (lineStats.hasKana) linesWithKana++;
    }

    final kanaRatio = stats.kanaRatio;
    final kanaLineRatio =
        sampleLineCount == 0 ? 0.0 : linesWithKana / sampleLineCount;

    if (forcedLanguage != null && forcedLanguage != SongLanguage.unknown) {
      return LanguageDetection(
        language: forcedLanguage,
        stats: stats,
        sampleLineCount: sampleLineCount,
        linesWithKana: linesWithKana,
        kanaRatio: kanaRatio,
        kanaLineRatio: kanaLineRatio,
        reason: '用户手动指定为 ${forcedLanguage.badge}',
        forced: true,
      );
    }

    if (sampleLineCount == 0) {
      return LanguageDetection(
        language: SongLanguage.unknown,
        stats: stats,
        sampleLineCount: 0,
        linesWithKana: 0,
        kanaRatio: 0,
        kanaLineRatio: 0,
        reason: '没有可判定的正文行',
      );
    }

    final enoughKanaLines = linesWithKana >= minKanaLineCount ||
        kanaLineRatio >= minKanaLineRatio;
    final enoughKanaRatio = kanaRatio >= minKanaCharRatio;

    if (stats.kana > 0 && enoughKanaLines && enoughKanaRatio) {
      return LanguageDetection(
        language: SongLanguage.japanese,
        stats: stats,
        sampleLineCount: sampleLineCount,
        linesWithKana: linesWithKana,
        kanaRatio: kanaRatio,
        kanaLineRatio: kanaLineRatio,
        reason: '含假名行 $linesWithKana/$sampleLineCount '
            '(${(kanaLineRatio * 100).toStringAsFixed(1)}%)，'
            '假名占比 ${kanaRatio.toStringAsFixed(3)}',
      );
    }

    if (stats.hanzi > 0 && stats.hanzi >= stats.latin) {
      return LanguageDetection(
        language: SongLanguage.chinese,
        stats: stats,
        sampleLineCount: sampleLineCount,
        linesWithKana: linesWithKana,
        kanaRatio: kanaRatio,
        kanaLineRatio: kanaLineRatio,
        reason: '汉字 ${stats.hanzi} / 拉丁 ${stats.latin} / 假名 ${stats.kana}，'
            '汉字为主'
            '${stats.kana > 0 ? "（夹带 ${stats.kana} 个假名但不足以判定日文）" : ""}',
      );
    }

    if (stats.latin > 0 && stats.latin > stats.hanzi) {
      return LanguageDetection(
        language: SongLanguage.english,
        stats: stats,
        sampleLineCount: sampleLineCount,
        linesWithKana: linesWithKana,
        kanaRatio: kanaRatio,
        kanaLineRatio: kanaLineRatio,
        reason: '拉丁字母 ${stats.latin} > 汉字 ${stats.hanzi}，原词以英文为主',
      );
    }

    return LanguageDetection(
      language: SongLanguage.unknown,
      stats: stats,
      sampleLineCount: sampleLineCount,
      linesWithKana: linesWithKana,
      kanaRatio: kanaRatio,
      kanaLineRatio: kanaLineRatio,
      reason: '字符分布不足以判定语言',
    );
  }
}
