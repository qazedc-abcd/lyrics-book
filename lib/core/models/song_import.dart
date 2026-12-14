// Copyright (C) 2025 qazedc-abcd
// SPDX-License-Identifier: GPL-3.0-only

import 'dart:typed_data';

import '../lrc/lrc_decoder.dart';
import '../lrc/lrc_parser.dart';
import 'song_language.dart';
import 'song_lyrics.dart';

/// 导入结果状态。
enum SongImportStatus {
  /// 正常解析出歌词。
  parsed,

  /// 纯音乐占位，默认跳过（可在报告中取消跳过）。
  skippedInstrumental,

  /// 有文件但没有有效歌词行。
  skippedEmpty,

  /// 解析过程抛异常。
  failed,
}

/// 一个待导入的 LRC 源（文件名字 + 原始字节）。
class LrcSourceFile {
  const LrcSourceFile({required this.fileName, required this.bytes, this.path});

  final String fileName;
  final Uint8List bytes;
  final String? path;
}

/// 导入报告中的一条记录。
class SongImportEntry {
  const SongImportEntry({
    required this.fileName,
    required this.status,
    this.song,
    this.encoding,
    this.message,
    this.includeInstrumental = false,
  });

  final String fileName;
  final SongImportStatus status;
  final SongLyrics? song;
  final LrcTextEncoding? encoding;
  final String? message;

  /// 用户是否取消了「纯音乐跳过」。
  final bool includeInstrumental;

  String get displayTitle => song?.title ?? LrcParser.baseNameWithoutExtension(fileName);

  bool get isSkipped => status != SongImportStatus.parsed;

  /// 该条目最终是否进入排版。
  bool get isIncluded =>
      status == SongImportStatus.parsed ||
      (status == SongImportStatus.skippedInstrumental && includeInstrumental);

  SongLanguage get language => song?.language ?? SongLanguage.unknown;

  SongImportEntry copyWith({
    SongImportStatus? status,
    SongLyrics? song,
    LrcTextEncoding? encoding,
    String? message,
    bool? includeInstrumental,
  }) => SongImportEntry(
    fileName: fileName,
    status: status ?? this.status,
    song: song ?? this.song,
    encoding: encoding ?? this.encoding,
    message: message ?? this.message,
    includeInstrumental: includeInstrumental ?? this.includeInstrumental,
  );
}

/// 批量导入报告。
class SongImportReport {
  const SongImportReport({required this.entries});

  final List<SongImportEntry> entries;

  List<SongImportEntry> get included =>
      entries.where((entry) => entry.isIncluded).toList(growable: false);

  List<SongImportEntry> get skipped =>
      entries.where((entry) => !entry.isIncluded).toList(growable: false);

  List<SongImportEntry> get instrumental => entries
      .where((entry) => entry.status == SongImportStatus.skippedInstrumental)
      .toList(growable: false);

  int get parsedCount =>
      entries.where((entry) => entry.status == SongImportStatus.parsed).length;

  int get failedCount =>
      entries.where((entry) => entry.status == SongImportStatus.failed).length;

  /// 取消 / 恢复跳过某首纯音乐曲目。
  SongImportReport withInstrumentalIncluded(
    String fileName, {
    bool include = true,
  }) => SongImportReport(
    entries: entries
        .map(
          (entry) => entry.fileName == fileName &&
                  entry.status == SongImportStatus.skippedInstrumental
              ? entry.copyWith(includeInstrumental: include)
              : entry,
        )
        .toList(growable: false),
  );

  /// 语言统计（日 / 中 / 英），用于导入摘要。
  Map<SongLanguage, int> get languageHistogram {
    final histogram = <SongLanguage, int>{};
    for (final entry in included) {
      final language = entry.language;
      histogram[language] = (histogram[language] ?? 0) + 1;
    }
    return histogram;
  }
}

/// 批量导入器：解码 → 解析 → 分类 → 汇总报告。
class LrcImporter {
  LrcImporter({LrcParser? parser}) : parser = parser ?? LrcParser();

  final LrcParser parser;

  SongImportReport importAll(Iterable<LrcSourceFile> files) {
    final entries = <SongImportEntry>[];
    for (final file in files) {
      entries.add(importOne(file));
    }
    return SongImportReport(entries: List<SongImportEntry>.unmodifiable(entries));
  }

  SongImportEntry importOne(LrcSourceFile file) {
    try {
      final decoded = LrcDecoder.decode(file.bytes);
      final song = parser.parse(
        decoded.text,
        fileName: file.fileName,
        sourcePath: file.path,
      );
      if (song.isInstrumental) {
        return SongImportEntry(
          fileName: file.fileName,
          status: SongImportStatus.skippedInstrumental,
          song: song,
          encoding: decoded.encoding,
          message: song.warnings.isEmpty ? null : song.warnings.first,
        );
      }
      if (!song.hasLyrics) {
        return SongImportEntry(
          fileName: file.fileName,
          status: SongImportStatus.skippedEmpty,
          song: song,
          encoding: decoded.encoding,
          message: '没有可排版的歌词行',
        );
      }
      return SongImportEntry(
        fileName: file.fileName,
        status: SongImportStatus.parsed,
        song: song,
        encoding: decoded.encoding,
        message: decoded.isLossy
            ? '${decoded.encoding.label} 解码有 ${decoded.replacementCount} 个字节无法映射'
            : null,
      );
    } on Object catch (error) {
      return SongImportEntry(
        fileName: file.fileName,
        status: SongImportStatus.failed,
        message: '$error',
      );
    }
  }
}
