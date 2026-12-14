// Copyright (C) 2025 qazedc-abcd
// SPDX-License-Identifier: GPL-3.0-only

import '../lrc/language_detector.dart';
import 'lyric_group.dart';
import 'song_language.dart';

/// 单首歌的解析统计，用于导入报告与调试。
class LyricParseStats {
  const LyricParseStats({
    this.rawLineCount = 0,
    this.emptyLineCount = 0,
    this.tagLineCount = 0,
    this.creditLineCount = 0,
    this.contentLineCount = 0,
    this.timestampedLineCount = 0,
    this.untimedContentLineCount = 0,
    this.duplicateTimestampCount = 0,
    this.maxLinesInGroup = 0,
    this.usedHeuristicPairing = false,
  });

  final int rawLineCount;
  final int emptyLineCount;
  final int tagLineCount;

  /// 被「制作人员 / 元数据」规则丢弃的行数（含《下等马》的「调教：xxx」）。
  final int creditLineCount;

  /// 参与聚合的正文行数（已去时间戳与元数据）。
  final int contentLineCount;
  final int timestampedLineCount;

  /// 文件中没有时间戳的正文行数（正常 LRC 应为 0）。
  final int untimedContentLineCount;

  /// 同一时间戳（含 20ms 容差）出现多行的次数。
  final int duplicateTimestampCount;

  /// 单个歌词组内的最大行数。
  final int maxLinesInGroup;

  /// 是否启用了「全首时间戳均不重复」的相邻行启发式配对。
  final bool usedHeuristicPairing;

  LyricParseStats copyWith({
    int? rawLineCount,
    int? emptyLineCount,
    int? tagLineCount,
    int? creditLineCount,
    int? contentLineCount,
    int? timestampedLineCount,
    int? untimedContentLineCount,
    int? duplicateTimestampCount,
    int? maxLinesInGroup,
    bool? usedHeuristicPairing,
  }) => LyricParseStats(
    rawLineCount: rawLineCount ?? this.rawLineCount,
    emptyLineCount: emptyLineCount ?? this.emptyLineCount,
    tagLineCount: tagLineCount ?? this.tagLineCount,
    creditLineCount: creditLineCount ?? this.creditLineCount,
    contentLineCount: contentLineCount ?? this.contentLineCount,
    timestampedLineCount: timestampedLineCount ?? this.timestampedLineCount,
    untimedContentLineCount: untimedContentLineCount ?? this.untimedContentLineCount,
    duplicateTimestampCount: duplicateTimestampCount ?? this.duplicateTimestampCount,
    maxLinesInGroup: maxLinesInGroup ?? this.maxLinesInGroup,
    usedHeuristicPairing: usedHeuristicPairing ?? this.usedHeuristicPairing,
  );
}

/// 一首歌的完整解析结果。
class SongLyrics {
  const SongLyrics({
    required this.title,
    required this.language,
    required this.groups,
    this.artist,
    this.album,
    this.tagTitle,
    this.sourcePath,
    this.isInstrumental = false,
    this.detection,
    this.stats = const LyricParseStats(),
    this.warnings = const <String>[],
  });

  /// 显示标题：优先 `[ti:]` 标签，缺省时取去除扩展名的文件名。
  final String title;

  /// `[ar:]` 艺术家，可选。
  final String? artist;

  /// `[al:]` 专辑，可选。
  final String? album;

  /// `[ti:]` 原始标题标签（未回退到文件名）。
  final String? tagTitle;

  /// 来源文件路径（测试时可留空）。
  final String? sourcePath;

  /// 人工纠偏覆盖前的自动语言，便于在 UI 上展示「已手动切换」。
  final SongLanguage language;

  final List<LyricGroup> groups;

  /// 是否被判定为纯音乐（可在导入报告中取消跳过）。
  final bool isInstrumental;

  /// 语言检测细节；纯音乐 / 空文件时为 null。
  final LanguageDetection? detection;

  final LyricParseStats stats;

  /// 非致命告警（编码损失、无时间戳行等）。
  final List<String> warnings;

  bool get hasLyrics => groups.any((group) => !group.isEmpty);

  int get groupCount => groups.where((group) => !group.isEmpty).length;

  SongLyrics copyWith({
    String? title,
    String? artist,
    String? album,
    String? tagTitle,
    String? sourcePath,
    SongLanguage? language,
    List<LyricGroup>? groups,
    bool? isInstrumental,
    LanguageDetection? detection,
    LyricParseStats? stats,
    List<String>? warnings,
  }) => SongLyrics(
    title: title ?? this.title,
    artist: artist ?? this.artist,
    album: album ?? this.album,
    tagTitle: tagTitle ?? this.tagTitle,
    sourcePath: sourcePath ?? this.sourcePath,
    language: language ?? this.language,
    groups: groups ?? this.groups,
    isInstrumental: isInstrumental ?? this.isInstrumental,
    detection: detection ?? this.detection,
    stats: stats ?? this.stats,
    warnings: warnings ?? this.warnings,
  );
}
