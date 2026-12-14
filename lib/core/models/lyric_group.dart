// Copyright (C) 2025 qazedc-abcd
// SPDX-License-Identifier: GPL-3.0-only

import 'dart:core';

/// 单行歌词在组内的角色。
enum LyricLineRole {
  /// 原词（日文 / 中文 / 英文原文）。
  primary,

  /// 注音（罗马音 / 拼音 / 粤拼）。
  pronunciation,

  /// 译文（中文翻译为主）。
  translation,
}

/// 解析阶段的一条原始歌词行，保留时间戳与文件内顺序，便于诊断与人工纠偏。
class SourceLyricLine {
  const SourceLyricLine({
    required this.timestamp,
    required this.text,
    required this.order,
  });

  final Duration timestamp;
  final String text;

  /// 该行在文件中的出现顺序（0 起）。
  final int order;

  @override
  String toString() => 'SourceLyricLine($timestamp, "$text")';
}

/// 一个时间戳对应的歌词组：原词 + 可选注音 + 可选译文。
///
/// 旧版脚本固定「每 3 行一组」，导致《Avid》这类中日英混排歌曲整首错位。
/// 新版以时间戳聚合为唯一依据，组内角色由字符集特征推导。
class LyricGroup {
  const LyricGroup({
    required this.timestamp,
    required this.primary,
    this.primaryExtraLines = const <String>[],
    this.pronunciationLines = const <String>[],
    this.translationLines = const <String>[],
    this.sources = const <SourceLyricLine>[],
  });

  final Duration timestamp;

  /// 主歌词行（组内第一行原词）。
  final String primary;

  /// 同一时间戳下额外的原词行（例如日文长句被拆成两行）。
  final List<String> primaryExtraLines;

  /// 注音行（罗马音 / 拼音 / 粤拼）。
  final List<String> pronunciationLines;

  /// 译文行（通常是中文翻译）。
  final List<String> translationLines;

  /// 该组由哪些原始行聚合而来。
  final List<SourceLyricLine> sources;

  bool get isEmpty => primary.trim().isEmpty;

  bool get hasPronunciation => pronunciationLines.isNotEmpty;

  bool get hasTranslation => translationLines.isNotEmpty;

  /// 注音整段文本（多行用换行连接），无注音时为 null。
  String? get pronunciation =>
      pronunciationLines.isEmpty ? null : pronunciationLines.join('\n');

  /// 译文整段文本（多行用换行连接），无译文时为 null。
  String? get translation =>
      translationLines.isEmpty ? null : translationLines.join('\n');

  /// 原词整段文本（含附加行）。
  String get primaryText =>
      primaryExtraLines.isEmpty ? primary : <String>[primary, ...primaryExtraLines].join('\n');

  /// 该组所有非空文本行，按「原词 → 注音 → 译文」排版顺序。
  List<String> get allLines => <String>[
    if (primary.trim().isNotEmpty) primary,
    ...primaryExtraLines.where((line) => line.trim().isNotEmpty),
    ...pronunciationLines.where((line) => line.trim().isNotEmpty),
    ...translationLines.where((line) => line.trim().isNotEmpty),
  ];

  /// 该组在两种语言之间是否只靠首行就能判定（供报告使用）。
  int get sourceLineCount => sources.isEmpty ? allLines.length : sources.length;

  @override
  String toString() =>
      'LyricGroup(${timestamp.inMilliseconds}ms, "$primary", '
      'pron=$pronunciationLines, trans=$translationLines)';
}
